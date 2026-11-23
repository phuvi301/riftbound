class_name TestM1C
extends Node2D
## Scene kiểm thử độc lập cho Người C (Milestone M1).
## Kiểm tra: Kết nối ENet 2 máy, Chuyển phòng qua cửa,
## Dịch chuyển tức thời vào Combat, và Chuyển quyền Host (Host Migration).

const DUMMY_PLAYER_SCENE: PackedScene = preload("res://scenes/test/dummy_player_c.tscn")

@onready var room_1: RoomBase = $Rooms/Room1
@onready var room_2: RoomBase = $Rooms/Room2
@onready var players_container: Node2D = $Players
@onready var camera: Camera2D = $Camera2D

# UI Nodes
@onready var btn_host: Button = $CanvasLayer/Panel/VBox/HBoxNet/BtnHost
@onready var btn_join: Button = $CanvasLayer/Panel/VBox/HBoxNet/BtnJoin
@onready var btn_host_leave: Button = $CanvasLayer/Panel/VBox/HBoxNet/BtnHostLeave
@onready var btn_disconnect: Button = $CanvasLayer/Panel/VBox/HBoxNet/BtnDisconnect
@onready var btn_trigger_combat: Button = $CanvasLayer/Panel/VBox/HBoxCombat/BtnTriggerCombat
@onready var btn_clear_combat: Button = $CanvasLayer/Panel/VBox/HBoxCombat/BtnClearCombat
@onready var lbl_status: Label = $CanvasLayer/Panel/VBox/LblStatus
@onready var lbl_peers: Label = $CanvasLayer/Panel/VBox/LblPeers
@onready var log_console: RichTextLabel = $CanvasLayer/Panel/VBox/LogConsole


func _ready() -> void:
	# Kết nối UI
	btn_host.pressed.connect(_on_btn_host_pressed)
	btn_join.pressed.connect(_on_btn_join_pressed)
	btn_host_leave.pressed.connect(_on_btn_host_leave_pressed)
	btn_disconnect.pressed.connect(_on_btn_disconnect_pressed)
	btn_trigger_combat.pressed.connect(_on_btn_trigger_combat_pressed)
	btn_clear_combat.pressed.connect(_on_btn_clear_combat_pressed)

	# Kết nối NetworkManager
	NetworkManager.connection_state_changed.connect(_on_connection_state_changed)
	NetworkManager.peer_list_updated.connect(_on_peer_list_updated)
	NetworkManager.host_migration_started.connect(_on_host_migration_started)
	NetworkManager.host_migrated.connect(_on_host_migrated)
	NetworkManager.combat_teleport_requested.connect(_on_combat_teleport_requested)
	NetworkManager.error_occurred.connect(_on_network_error)

	# Kết nối Phòng
	room_1.door_traversed.connect(_on_room_1_door_traversed)
	room_2.door_traversed.connect(_on_room_2_door_traversed)

	# Tự động spawn người chơi mặc định cục bộ
	_spawn_player(1)
	_log("[M1 Sẵn sàng] Nhấn 'Tạo Host' trên máy 1, sau đó mở cửa sổ 2 và nhấn 'Tham gia'.")


func _process(_delta: float) -> void:
	# Camera bám theo nhân vật cục bộ
	var local_player: Node2D = _get_player(NetworkManager.local_peer_id)
	if local_player:
		camera.global_position = local_player.global_position


# ==============================================================================
# QUẢN LÝ NGƯỜI CHƠI & CHUYỂN PHÒNG
# ==============================================================================

func _spawn_player(peer_id: int) -> Node2D:
	if _get_player(peer_id) != null:
		return _get_player(peer_id)

	var p: DummyPlayerC = DUMMY_PLAYER_SCENE.instantiate()
	p.name = "Player_%d" % peer_id
	p.peer_id = peer_id
	players_container.add_child(p)

	# Đặt tại điểm spawn của Phòng 1
	var spawn_pos: Vector2 = room_1.player_spawn.global_position
	if peer_id != 1:
		spawn_pos += Vector2(40, 0) # Offset nhẹ cho client
	p.teleport_to(spawn_pos)
	return p


func _get_player(peer_id: int) -> DummyPlayerC:
	for child in players_container.get_children():
		if child is DummyPlayerC and child.peer_id == peer_id:
			return child
	return null


func _on_room_1_door_traversed(dir: int, player: Node2D) -> void:
	if dir == Door.Direction.EAST:
		_log("Người chơi bước qua Cửa Đông của Phòng 1 -> Chuyển sang Phòng 2.")
		# Đưa sang cửa Tây của Phòng 2
		var dest: Vector2 = room_2.doors_container.get_node("DoorWest").global_position + Vector2(60, 0)
		player.global_position = dest


func _on_room_2_door_traversed(dir: int, player: Node2D) -> void:
	if dir == Door.Direction.WEST:
		_log("Người chơi bước qua Cửa Tây của Phòng 2 -> Chuyển về Phòng 1.")
		# Đưa về cửa Đông của Phòng 1
		var dest: Vector2 = room_1.doors_container.get_node("DoorEast").global_position - Vector2(60, 0)
		player.global_position = dest


# ==============================================================================
# XỬ LÝ COMBAT TELEPORT (YÊU CẦU ĐẶC BIỆT)
# ==============================================================================

func _on_combat_teleport_requested(target_room_id: StringName, spawn_pos: Vector2) -> void:
	_log("[COMBAT TELEPORT] Host kích hoạt Combat tại %s! Dịch chuyển toàn bộ người chơi!" % target_room_id)
	for child in players_container.get_children():
		if child is DummyPlayerC:
			child.teleport_to(spawn_pos)


func _on_btn_trigger_combat_pressed() -> void:
	if not NetworkManager.is_host:
		_log("Chỉ Host mới có quyền kích hoạt Combat!")
		return
	_log("Host nhấn Kích hoạt Combat tại Phòng 2...")
	room_2.on_encounter_started()


func _on_btn_clear_combat_pressed() -> void:
	_log("Giả lập dọn sạch phòng: Cửa Phòng 2 đã được mở khóa!")
	room_2.on_encounter_cleared()


# ==============================================================================
# MẠNG & HOST MIGRATION (YÊU CẦU ĐẶC BIỆT)
# ==============================================================================

func _on_btn_host_pressed() -> void:
	_log("Đang khởi tạo Host...")
	if NetworkManager.create_host():
		_log("Đã tạo Host thành công trên cổng %d." % NetworkManager.DEFAULT_PORT)


func _on_btn_join_pressed() -> void:
	_log("Đang kết nối tới 127.0.0.1...")
	if NetworkManager.join_game("127.0.0.1"):
		_log("Đang gửi yêu cầu kết nối...")


func _on_btn_host_leave_pressed() -> void:
	_log("Host chuẩn bị thoát: Tiến hành chọn Client mạng ổn định nhất để chuyển quyền...")
	NetworkManager.graceful_host_exit()


func _on_btn_disconnect_pressed() -> void:
	_log("Đã ngắt kết nối mạng.")
	NetworkManager.disconnect_game()


func _on_connection_state_changed(state: int) -> void:
	var state_name: String = NetworkManager.ConnectionState.keys()[state]
	lbl_status.text = "Trạng thái: %s | ID của tôi: %d | Quyền Host: %s" % [
		state_name,
		NetworkManager.local_peer_id,
		"CÓ" if NetworkManager.is_host else "KHÔNG"
	]
	_log("[Mạng] Trạng thái đổi thành: %s" % state_name)
	if state == NetworkManager.ConnectionState.CONNECTED_CLIENT:
		_spawn_player(NetworkManager.local_peer_id)


func _on_peer_list_updated(peers: Dictionary) -> void:
	var info: String = "Danh sách Peers: "
	for id in peers.keys():
		var p_data: Dictionary = peers[id]
		var ping: float = p_data.get("ping", 0.0)
		var score: float = p_data.get("stability_score", 0.0)
		info += "[ID %d: Ping %.1fms (Ổn định: %.1f)]  " % [id, ping, score]
		_spawn_player(id)

	lbl_peers.text = info


func _on_host_migration_started() -> void:
	_log("[HOST MIGRATION] Host cũ đã ngắt kết nối! Đang tìm Client mạng ổn định nhất để kế nhiệm...")


func _on_host_migrated(new_host_id: int, is_self_host: bool) -> void:
	if is_self_host:
		_log("[HOST MIGRATION THÀNH CÔNG] Máy này có độ ổn định tốt nhất! Đã được thăng cấp làm HOST mới!")
	else:
		_log("[HOST MIGRATION] Đã kết nối lại thành công tới Host mới (ID: %d)!" % new_host_id)


func _on_network_error(msg: String) -> void:
	_log("[LỖI MẠNG] %s" % msg)


func _log(msg: String) -> void:
	var time_str: String = Time.get_time_string_from_system()
	if log_console:
		log_console.append_text("[%s] %s\n" % [time_str, msg])
