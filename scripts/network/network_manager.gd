extends Node
## Trình quản lý mạng phiên chơi (ENet) cho Người C.
## Đảm nhiệm: Host/Join, Ping/Độ ổn định, Host Authority, và Host Migration.

enum ConnectionState {
	DISCONNECTED,
	CONNECTING,
	CONNECTED_CLIENT,
	HOSTING
}

signal connection_state_changed(new_state: int)
signal peer_list_updated(peers: Dictionary)
signal host_migration_started()
signal host_migrated(new_host_peer_id: int, is_self_host: bool)
signal combat_teleport_requested(target_room_id: StringName, spawn_position: Vector2)
signal error_occurred(message: String)
signal player_ready_changed(peer_id: int, is_ready: bool)
signal game_start_requested()
signal peer_left(peer_id: int)
signal game_snapshot_received(snapshot: Dictionary)
signal join_in_progress_requested(scene_path: String)

const DEFAULT_PORT: int = 7777
const MAX_PLAYERS: int = 4
const PING_INTERVAL: float = 1.0

var connection_state: ConnectionState = ConnectionState.DISCONNECTED:
	set(val):
		connection_state = val
		connection_state_changed.emit(val)

# peers format: { peer_id: { "ping": float, "jitter": float, "stability_score": float, "ip": String, "color": Color } }
var peers: Dictionary = {}
var local_peer_id: int = 1
var is_solo_mode: bool = false
var is_game_in_progress: bool = false
var active_game_scene: String = ""
var is_host: bool:
	get:
		return is_solo_mode or connection_state == ConnectionState.HOSTING or (multiplayer != null and multiplayer.multiplayer_peer != null and multiplayer.is_server())

# Dữ liệu snapshot để phục hồi khi chuyển quyền Host
var cached_game_snapshot: Dictionary = {
	"current_floor": 1,
	"dungeon_seed": 0,
	"rooms_state": {},
	"rift_unlocked": false,
	"rift_sealed": false
}

var _peer: ENetMultiplayerPeer
var _ping_timer: float = 0.0
var _last_ping_send_time: Dictionary = {} # { peer_id: send_ticks_msec }
var _is_migrating: bool = false


func _ready() -> void:
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)


func _process(delta: float) -> void:
	if connection_state == ConnectionState.DISCONNECTED:
		return

	_ping_timer += delta
	if _ping_timer >= PING_INTERVAL:
		_ping_timer = 0.0
		_send_heartbeat_ping()


# ==============================================================================
# 1. KHỞI TẠO VÀ KẾT NỐI MẠNG
# ==============================================================================

func start_solo() -> void:
	disconnect_game(false)
	is_solo_mode = true
	is_game_in_progress = true
	local_peer_id = 1
	peers.clear()
	_register_peer(1, "127.0.0.1", Color("#00D2FF"))
	peers[1]["ready"] = true
	peer_list_updated.emit(peers)


func mark_game_in_progress(scene_path: String) -> void:
	is_game_in_progress = true
	active_game_scene = scene_path
	cached_game_snapshot["in_progress"] = true
	cached_game_snapshot["scene_path"] = scene_path


func create_host(port: int = DEFAULT_PORT, keep_snapshot: bool = false) -> bool:
	disconnect_game(keep_snapshot)
	is_solo_mode = false
	_peer = ENetMultiplayerPeer.new()
	var error: Error = _peer.create_server(port, MAX_PLAYERS)
	if error != OK:
		error_occurred.emit("Không thể tạo host trên cổng %d: %s" % [port, error_string(error)])
		return false

	multiplayer.multiplayer_peer = _peer
	local_peer_id = 1
	connection_state = ConnectionState.HOSTING

	peers.clear()
	_register_peer(1, "127.0.0.1", Color("#00D2FF")) # Host luôn mang màu Cyan
	peer_list_updated.emit(peers)
	return true


func join_game(ip: String = "127.0.0.1", port: int = DEFAULT_PORT, keep_snapshot: bool = false) -> bool:
	disconnect_game(keep_snapshot)
	is_solo_mode = false
	connection_state = ConnectionState.CONNECTING

	_peer = ENetMultiplayerPeer.new()
	var error: Error = _peer.create_client(ip, port)
	if error != OK:
		connection_state = ConnectionState.DISCONNECTED
		error_occurred.emit("Không thể kết nối đến %s:%d: %s" % [ip, port, error_string(error)])
		return false

	multiplayer.multiplayer_peer = _peer
	return true


func disconnect_game(keep_snapshot: bool = false) -> void:
	if _peer:
		_peer.close()
		_peer = null
	multiplayer.multiplayer_peer = null
	peers.clear()
	local_peer_id = 1
	is_solo_mode = false
	connection_state = ConnectionState.DISCONNECTED
	_is_migrating = false
	if not keep_snapshot:
		is_game_in_progress = false
		active_game_scene = ""
		cached_game_snapshot = {
			"current_floor": 1,
			"dungeon_seed": 0,
			"rooms_state": {},
			"rift_unlocked": false,
			"rift_sealed": false
		}


func update_game_snapshot(partial_data: Dictionary, sync_now: bool = true) -> void:
	if not is_host and connection_state != ConnectionState.DISCONNECTED:
		return
	for key in partial_data.keys():
		cached_game_snapshot[key] = partial_data[key]
	if sync_now and connection_state != ConnectionState.DISCONNECTED and multiplayer.multiplayer_peer != null:
		_sync_peer_table_to_all()


# ==============================================================================
# 2. THEO DÕI PING VÀ ĐỘ ỔN ĐỊNH MẠNG (STABILITY TRACKING)
# ==============================================================================

func _send_heartbeat_ping() -> void:
	if multiplayer.multiplayer_peer == null:
		return
	var now: int = Time.get_ticks_msec()
	if is_host:
		for peer_id in peers.keys():
			if peer_id != 1:
				_last_ping_send_time[peer_id] = now
				rpc_id(peer_id, "_rpc_ping_request", now)
	else:
		_last_ping_send_time[1] = now
		rpc_id(1, "_rpc_ping_request", now)


@rpc("any_peer", "call_remote", "unreliable")
func _rpc_ping_request(timestamp: int) -> void:
	var sender_id: int = multiplayer.get_remote_sender_id()
	rpc_id(sender_id, "_rpc_ping_response", timestamp)


@rpc("any_peer", "call_remote", "unreliable")
func _rpc_ping_response(timestamp: int) -> void:
	var sender_id: int = multiplayer.get_remote_sender_id()
	var rtt: float = float(Time.get_ticks_msec() - timestamp)
	_update_peer_latency(sender_id, rtt)


func _update_peer_latency(peer_id: int, rtt: float) -> void:
	if not peers.has(peer_id):
		return

	var current_data: Dictionary = peers[peer_id]
	var old_ping: float = current_data.get("ping", rtt)
	var jitter: float = absf(rtt - old_ping)
	var new_ping: float = lerpf(old_ping, rtt, 0.3)

	# Điểm ổn định: càng thấp mạng càng tốt
	var stability_score: float = new_ping + (jitter * 2.0)

	current_data["ping"] = new_ping
	current_data["jitter"] = jitter
	current_data["stability_score"] = stability_score
	peers[peer_id] = current_data

	if is_host:
		_sync_peer_table_to_all()


func _sync_peer_table_to_all() -> void:
	peer_list_updated.emit(peers)
	rpc("_rpc_receive_peer_table", peers, cached_game_snapshot)


@rpc("authority", "call_remote", "reliable")
func _rpc_receive_peer_table(synced_peers: Dictionary, snapshot: Dictionary) -> void:
	peers = synced_peers
	cached_game_snapshot = snapshot
	peer_list_updated.emit(peers)
	game_snapshot_received.emit(cached_game_snapshot)


# ==============================================================================
# 3. COMBAT TELEPORT (DỊCH CHUYỂN TOÀN BỘ CLIENT VÀO PHÒNG COMBAT)
# ==============================================================================

func trigger_combat_teleport(target_room_id: StringName, spawn_position: Vector2) -> void:
	if not is_host:
		return
	# Host phát lệnh dịch chuyển toàn thể tin cậy
	if connection_state != ConnectionState.DISCONNECTED and multiplayer.multiplayer_peer != null:
		rpc("_rpc_execute_combat_teleport", target_room_id, spawn_position)
	else:
		_rpc_execute_combat_teleport(target_room_id, spawn_position)


@rpc("authority", "call_local", "reliable")
func _rpc_execute_combat_teleport(target_room_id: StringName, spawn_position: Vector2) -> void:
	combat_teleport_requested.emit(target_room_id, spawn_position)


# ==============================================================================
# 4. CHUYỂN QUYỀN HOST KHI HOST THOÁT HOẶC MẤT MẠNG (HOST MIGRATION)
# ==============================================================================

## Tìm client có mạng ổn định nhất
func get_most_stable_client_id() -> int:
	var best_peer_id: int = -1
	var best_score: float = 999999.0

	for peer_id in peers.keys():
		if peer_id == 1:
			continue # Bỏ qua host hiện tại
		var score: float = peers[peer_id].get("stability_score", 100.0)
		if score < best_score:
			best_score = score
			best_peer_id = peer_id

	# Nếu không có điểm số, lấy peer_id nhỏ nhất
	if best_peer_id == -1:
		for peer_id in peers.keys():
			if peer_id != 1:
				if best_peer_id == -1 or peer_id < best_peer_id:
					best_peer_id = peer_id

	return best_peer_id


## Chủ động rời phòng có báo trước (Graceful host departure)
func graceful_host_exit() -> void:
	if not is_host:
		disconnect_game()
		return

	var new_host_id: int = get_most_stable_client_id()
	if new_host_id != -1 and multiplayer.multiplayer_peer != null:
		rpc("_rpc_order_host_migration", new_host_id, cached_game_snapshot)
		await get_tree().create_timer(0.15).timeout
	disconnect_game()


@rpc("authority", "call_remote", "reliable")
func _rpc_order_host_migration(new_host_id: int, snapshot: Dictionary) -> void:
	_is_migrating = true
	cached_game_snapshot = snapshot
	host_migration_started.emit()

	var my_id: int = local_peer_id if local_peer_id != 1 else multiplayer.get_unique_id()
	if my_id == new_host_id:
		# Mình được chọn làm Host mới
		_promote_to_host()
	else:
		# Đợi host mới mở server rồi tự động join
		_wait_and_reconnect_to_new_host()


## Đột ngột mất kết nối tới server (Ungraceful disconnect)
func _on_server_disconnected() -> void:
	if _is_migrating:
		return

	_is_migrating = true
	host_migration_started.emit()
	var new_host_id: int = get_most_stable_client_id()
	var my_id: int = local_peer_id

	# Nếu chỉ còn 1 mình hoặc mình là người ổn định nhất
	if new_host_id == -1 or new_host_id == my_id:
		_promote_to_host()
	else:
		_wait_and_reconnect_to_new_host()


func _promote_to_host() -> void:
	disconnect_game(true)
	await get_tree().create_timer(0.35).timeout
	var ok: bool = create_host(DEFAULT_PORT, true)
	if not ok:
		await get_tree().create_timer(0.35).timeout
		create_host(DEFAULT_PORT, true)
	host_migrated.emit(1, true)


func _wait_and_reconnect_to_new_host() -> void:
	disconnect_game(true)
	# Chờ 0.8s để host mới kịp bind socket port
	await get_tree().create_timer(0.8).timeout
	join_game("127.0.0.1", DEFAULT_PORT, true)
	host_migrated.emit(1, false)


# ==============================================================================
# 5. PEER CALLBACKS NỘI BỘ
# ==============================================================================

func _on_peer_connected(id: int) -> void:
	if is_host and not is_solo_mode:
		var client_color: Color = Color("#FF9F00") if id != 1 else Color("#00D2FF")
		_register_peer(id, "127.0.0.1", client_color)
		_sync_peer_table_to_all()
		if is_game_in_progress:
			rpc_id(id, "_rpc_join_in_progress", active_game_scene, cached_game_snapshot)


@rpc("authority", "call_remote", "reliable")
func _rpc_join_in_progress(scene_path: String, snapshot: Dictionary) -> void:
	cached_game_snapshot = snapshot
	is_game_in_progress = true
	active_game_scene = scene_path
	join_in_progress_requested.emit(scene_path)


func _on_peer_disconnected(id: int) -> void:
	peers.erase(id)
	_last_ping_send_time.erase(id)
	peer_left.emit(id)
	peer_list_updated.emit(peers)
	if is_host:
		_sync_peer_table_to_all()


func _on_connected_to_server() -> void:
	local_peer_id = multiplayer.get_unique_id()
	connection_state = ConnectionState.CONNECTED_CLIENT


func _on_connection_failed() -> void:
	connection_state = ConnectionState.DISCONNECTED
	error_occurred.emit("Kết nối tới máy chủ thất bại.")


func _register_peer(id: int, ip: String, color: Color) -> void:
	peers[id] = {
		"ping": 10.0,
		"jitter": 1.0,
		"stability_score": 12.0,
		"ip": ip,
		"color": color,
		"ready": false
	}


# ==============================================================================
# 6. READY CHECK & START GAME (M2)
# ==============================================================================

func set_local_ready(is_ready: bool) -> void:
	rpc("_rpc_update_ready", local_peer_id, is_ready)


@rpc("any_peer", "call_local", "reliable")
func _rpc_update_ready(peer_id: int, is_ready: bool) -> void:
	if peers.has(peer_id):
		peers[peer_id]["ready"] = is_ready
	player_ready_changed.emit(peer_id, is_ready)
	peer_list_updated.emit(peers)


func are_all_players_ready() -> bool:
	if peers.is_empty():
		return false
	for id in peers.keys():
		if not peers[id].get("ready", false):
			return false
	return true


func request_start_game() -> void:
	if is_host and are_all_players_ready():
		is_game_in_progress = true
		rpc("_rpc_start_game")


@rpc("authority", "call_local", "reliable")
func _rpc_start_game() -> void:
	is_game_in_progress = true
	game_start_requested.emit()
