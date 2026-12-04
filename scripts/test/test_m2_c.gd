class_name TestM2C
extends Node2D
## Scene kiểm thử độc lập Milestone 2 (M2) cho Người C.
## Tích hợp trọn vẹn:
## 1. Hệ thống 3 Tầng: Tầng 1 (Tiếp cận) -> Tầng 2 (Nghiên cứu & Data Log) -> Tầng 3 (Lõi & Rift Device).
## 2. Thang máy chuyển tầng (Elevator) đồng bộ 2 máy qua mạng.
## 3. Trạm đọc Data Log cốt truyện (DataLogTerminal) và Popup giao diện (DataLogViewer).
## 4. Thiết bị đóng Rift (RiftDevice) và màn hình Victory.
## 5. Tích hợp quái thật của Người B trong các phòng combat.

const PLAYER_SCENE: PackedScene = preload("res://scenes/player/player.tscn")
const MELEE_DRONE_SCENE: PackedScene = preload("res://scenes/enemies/melee_drone/melee_drone.tscn")
const RANGER_DRONE_SCENE: PackedScene = preload("res://scenes/enemies/ranger_drone/ranger_drone.tscn")

const ENEMY_SCENES: Dictionary = {
	"melee": MELEE_DRONE_SCENE,
	"ranger": RANGER_DRONE_SCENE,
}

# Cấu trúc Tầng
@onready var dungeon: Node2D = $Dungeon
@onready var floor_1_nodes: Node2D = $Dungeon/Floor1
@onready var floor_2_nodes: Node2D = $Dungeon/Floor2
@onready var floor_3_nodes: Node2D = $Dungeon/Floor3

# Thang máy & Thiết bị cốt truyện
@onready var elevator_floor_1: Elevator = $Dungeon/Floor1/Room3/Elevator
@onready var elevator_floor_2: Elevator = $Dungeon/Floor2/Room3/Elevator
@onready var data_log_terminal: DataLogTerminal = $Dungeon/Floor2/Room3/DataLogTerminal
@onready var rift_device: RiftDevice = $Dungeon/Floor3/Room2/RiftDevice

# Quản lý người chơi
@onready var players_container: Node2D = $Players
@onready var enemies_container: Node2D = $Enemies

# UI Components
@onready var canvas_layer: CanvasLayer = $CanvasLayer
@onready var control_panel: Panel = $CanvasLayer/ControlPanel
@onready var lbl_current_floor: Label = $CanvasLayer/LblCurrentFloor
@onready var btn_toggle_ui: Button = $CanvasLayer/BtnToggleUI
@onready var btn_menu: Button = $CanvasLayer/BtnMenu
@onready var data_log_viewer: DataLogViewer = $CanvasLayer/DataLogViewer
@onready var victory_screen: VictoryScreen = $CanvasLayer/VictoryScreen
@onready var pause_menu: PauseMenu = $CanvasLayer/PauseMenu
@onready var main_menu: MainMenu = $CanvasLayer/MainMenu

# Nút mạng trong Control Panel
@onready var btn_host: Button = $CanvasLayer/ControlPanel/VBox/HBoxNet/BtnHost
@onready var line_edit_ip: LineEdit = $CanvasLayer/ControlPanel/VBox/HBoxNet/LineEditIP
@onready var btn_join: Button = $CanvasLayer/ControlPanel/VBox/HBoxNet/BtnJoin
@onready var btn_host_leave: Button = $CanvasLayer/ControlPanel/VBox/HBoxNet/BtnHostLeave
@onready var btn_disconnect: Button = $CanvasLayer/ControlPanel/VBox/HBoxNet/BtnDisconnect

# Nút Cheat/Debug
@onready var btn_trigger_combat: Button = $CanvasLayer/ControlPanel/VBox/HBoxCombat/BtnTriggerCombat
@onready var btn_clear_combat: Button = $CanvasLayer/ControlPanel/VBox/HBoxCombat/BtnClearCombat
@onready var btn_next_floor: Button = $CanvasLayer/ControlPanel/VBox/HBoxCombat/BtnNextFloor
@onready var btn_unlock_rift: Button = $CanvasLayer/ControlPanel/VBox/HBoxCombat/BtnUnlockRift
@onready var lbl_status: Label = $CanvasLayer/ControlPanel/VBox/LblStatus
@onready var lbl_peers: Label = $CanvasLayer/ControlPanel/VBox/LblPeers
@onready var log_console: RichTextLabel = $CanvasLayer/ControlPanel/VBox/LogConsole

var current_floor: int = 1
var _active_enemies_count: int = 0
var _logs_read_count: int = 0
var _active_combat_room: RoomBase = null
var _enemy_uid: int = 0
var _local_player: CharacterBody2D = null


func _ready() -> void:
	# Kết nối UI Buttons
	btn_host.pressed.connect(_on_btn_host_pressed)
	btn_join.pressed.connect(_on_btn_join_pressed)
	btn_host_leave.pressed.connect(_on_btn_host_leave_pressed)
	btn_disconnect.pressed.connect(_on_btn_disconnect_pressed)
	btn_trigger_combat.pressed.connect(_on_btn_trigger_combat_pressed)
	btn_clear_combat.pressed.connect(_on_btn_clear_combat_pressed)
	btn_next_floor.pressed.connect(_on_btn_next_floor_pressed)
	btn_unlock_rift.pressed.connect(_on_btn_unlock_rift_pressed)
	btn_toggle_ui.pressed.connect(_on_btn_toggle_ui_pressed)
	btn_menu.pressed.connect(func(): pause_menu.toggle_menu())

	pause_menu.retry_requested.connect(_on_retry_run)
	pause_menu.return_to_menu_requested.connect(_on_return_to_menu)
	main_menu.start_embedded_game.connect(_on_start_from_menu)

	# Kết nối NetworkManager
	NetworkManager.connection_state_changed.connect(_on_connection_state_changed)
	NetworkManager.peer_list_updated.connect(_on_peer_list_updated)
	NetworkManager.host_migration_started.connect(_on_host_migration_started)
	NetworkManager.host_migrated.connect(_on_host_migrated)
	NetworkManager.combat_teleport_requested.connect(_on_combat_teleport_requested)
	NetworkManager.error_occurred.connect(_on_network_error)

	# Kết nối Thang máy
	if elevator_floor_1:
		elevator_floor_1.floor_transition_triggered.connect(transition_to_floor)
	if elevator_floor_2:
		elevator_floor_2.floor_transition_triggered.connect(transition_to_floor)

	# Kết nối Data Log & Rift Device
	if data_log_terminal:
		data_log_terminal.log_triggered.connect(_on_data_log_triggered)
	if rift_device:
		rift_device.rift_sealed.connect(_on_rift_sealed)

	# Kết nối Victory Screen
	victory_screen.return_to_menu_requested.connect(_on_return_to_menu)
	victory_screen.retry_requested.connect(_on_retry_run)

	# Kết nối các cửa trong từng tầng
	_connect_doors_for_all_floors()

	# Khởi tạo Tầng 1
	_set_floor(1)

	if NetworkManager.is_game_in_progress:
		main_menu.visible = false
		_on_start_from_menu()
	else:
		players_container.process_mode = Node.PROCESS_MODE_DISABLED
		enemies_container.process_mode = Node.PROCESS_MODE_DISABLED
		main_menu.open_menu()
	_log("[TEST M2 SẴN SÀNG] Tầng 1: Khu Tiếp Cận Asterion.")


func _on_start_from_menu() -> void:
	players_container.process_mode = Node.PROCESS_MODE_INHERIT
	enemies_container.process_mode = Node.PROCESS_MODE_INHERIT
	if NetworkManager.is_host:
		if not NetworkManager.is_solo_mode:
			var scene_path: String = get_tree().current_scene.scene_file_path if get_tree().current_scene else ""
			NetworkManager.mark_game_in_progress(scene_path)
		NetworkManager.update_game_snapshot({"current_floor": current_floor}, false)
	_prune_stale_players(NetworkManager.peers)
	for id in NetworkManager.peers.keys():
		_spawn_player(id)
	_spawn_player(NetworkManager.local_peer_id)
	if NetworkManager.connection_state == NetworkManager.ConnectionState.CONNECTED_CLIENT and multiplayer.multiplayer_peer != null:
		rpc_id(1, "_rpc_request_late_join_sync")
	_update_all_player_cameras()


# ==============================================================================
# 1. QUẢN LÝ 3 TẦNG & THANG MÁY CHUYỂN TẦNG (FLOOR TRANSITIONS)
# ==============================================================================

func transition_to_floor(target_floor_num: int) -> void:
	if not NetworkManager.is_host:
		return
	if NetworkManager.connection_state != NetworkManager.ConnectionState.DISCONNECTED and multiplayer.multiplayer_peer != null:
		rpc("_rpc_sync_floor_transition", target_floor_num)
	else:
		_rpc_sync_floor_transition(target_floor_num)


@rpc("authority", "call_local", "reliable")
func _rpc_sync_floor_transition(floor_num: int) -> void:
	_set_floor(floor_num)
	_log("Đã chuyển sang Tầng %d!" % floor_num)


func _set_floor(floor_num: int) -> void:
	current_floor = clampi(floor_num, 1, 3)

	floor_1_nodes.visible = (current_floor == 1)
	floor_2_nodes.visible = (current_floor == 2)
	floor_3_nodes.visible = (current_floor == 3)

	var floor_names: Dictionary = {
		1: "TẦNG 1: KHU TIẾP CẬN (ACCESS ZONE)",
		2: "TẦNG 2: KHU NGHIÊN CỨU & DATA LOGS (RESEARCH SECTOR)",
		3: "TẦNG 3: KHU LÕI & PHONG ẤN RIFT (CORE REACTOR)"
	}
	lbl_current_floor.text = floor_names.get(current_floor, "")

	# Đưa tất cả người chơi về Spawn Room của tầng mới
	var spawn_pos: Vector2 = _get_current_floor_spawn_position()
	var offset_idx: int = 0
	for child in players_container.get_children():
		if child is CharacterBody2D:
			var target: Vector2 = spawn_pos + Vector2(offset_idx * 32.0, 0)
			_move_player_to(child, target)
			offset_idx += 1

	# Dọn sạch quái cũ và chuẩn bị quái tầng mới
	_clear_all_enemies()
	_update_all_player_cameras()


func _get_current_floor_spawn_position() -> Vector2:
	match current_floor:
		1: return $Dungeon/Floor1/Room1/SpawnPoints/PlayerSpawn.global_position
		2: return $Dungeon/Floor2/Room1/SpawnPoints/PlayerSpawn.global_position
		3: return $Dungeon/Floor3/Room1/SpawnPoints/PlayerSpawn.global_position
	return Vector2.ZERO


# ==============================================================================
# 2. KẾT NỐI CỬA LIÊN PHÒNG CHO CẢ 3 TẦNG
# ==============================================================================

func _connect_doors_for_all_floors() -> void:
	# Cửa Tầng 1: Room1 <-> Room2 <-> Room3
	var f1_r1: RoomBase = $Dungeon/Floor1/Room1
	var f1_r2: RoomBase = $Dungeon/Floor1/Room2
	var f1_r3: RoomBase = $Dungeon/Floor1/Room3
	f1_r1.configure_doors([Door.Direction.EAST])
	f1_r2.configure_doors([Door.Direction.WEST, Door.Direction.EAST])
	f1_r3.configure_doors([Door.Direction.WEST])
	f1_r1.apply_floor_theme(1)
	f1_r2.apply_floor_theme(1)
	f1_r3.apply_floor_theme(1)

	f1_r1.door_traversed.connect(func(dir, p):
		if dir == Door.Direction.EAST:
			_move_player_to(p, f1_r2.doors_container.get_node("DoorWest").global_position + Vector2(80, 0))
	)
	f1_r2.door_traversed.connect(func(dir, p):
		if dir == Door.Direction.WEST:
			_move_player_to(p, f1_r1.doors_container.get_node("DoorEast").global_position - Vector2(80, 0))
		elif dir == Door.Direction.EAST:
			_move_player_to(p, f1_r3.doors_container.get_node("DoorWest").global_position + Vector2(80, 0))
	)
	f1_r3.door_traversed.connect(func(dir, p):
		if dir == Door.Direction.WEST:
			_move_player_to(p, f1_r2.doors_container.get_node("DoorEast").global_position - Vector2(80, 0))
	)

	f1_r2.encounter_requested.connect(func(_room):
		if NetworkManager.is_host:
			_spawn_floor_enemies(1, f1_r2)
	)

	# Cửa Tầng 2: Room1 <-> Room2 <-> Room3
	var f2_r1: RoomBase = $Dungeon/Floor2/Room1
	var f2_r2: RoomBase = $Dungeon/Floor2/Room2
	var f2_r3: RoomBase = $Dungeon/Floor2/Room3
	f2_r1.configure_doors([Door.Direction.EAST])
	f2_r2.configure_doors([Door.Direction.WEST, Door.Direction.EAST])
	f2_r3.configure_doors([Door.Direction.WEST])
	f2_r1.apply_floor_theme(2)
	f2_r2.apply_floor_theme(2)
	f2_r3.apply_floor_theme(2)

	f2_r1.door_traversed.connect(func(dir, p):
		if dir == Door.Direction.EAST:
			_move_player_to(p, f2_r2.doors_container.get_node("DoorWest").global_position + Vector2(80, 0))
	)
	f2_r2.door_traversed.connect(func(dir, p):
		if dir == Door.Direction.WEST:
			_move_player_to(p, f2_r1.doors_container.get_node("DoorEast").global_position - Vector2(80, 0))
		elif dir == Door.Direction.EAST:
			_move_player_to(p, f2_r3.doors_container.get_node("DoorWest").global_position + Vector2(80, 0))
	)
	f2_r3.door_traversed.connect(func(dir, p):
		if dir == Door.Direction.WEST:
			_move_player_to(p, f2_r2.doors_container.get_node("DoorEast").global_position - Vector2(80, 0))
	)

	f2_r2.encounter_requested.connect(func(_room):
		if NetworkManager.is_host:
			_spawn_floor_enemies(2, f2_r2)
	)

	# Cửa Tầng 3: Room1 <-> Room2 (Phòng Lõi / Boss)
	var f3_r1: RoomBase = $Dungeon/Floor3/Room1
	var f3_r2: RoomBase = $Dungeon/Floor3/Room2
	f3_r1.configure_doors([Door.Direction.EAST])
	f3_r2.configure_doors([Door.Direction.WEST])
	f3_r1.apply_floor_theme(3)
	f3_r2.apply_floor_theme(3)

	f3_r1.door_traversed.connect(func(dir, p):
		if dir == Door.Direction.EAST:
			_move_player_to(p, f3_r2.doors_container.get_node("DoorWest").global_position + Vector2(80, 0))
	)
	f3_r2.door_traversed.connect(func(dir, p):
		if dir == Door.Direction.WEST:
			_move_player_to(p, f3_r1.doors_container.get_node("DoorEast").global_position - Vector2(80, 0))
	)

	f3_r2.encounter_requested.connect(func(_room):
		if NetworkManager.is_host:
			_spawn_floor_enemies(3, f3_r2)
	)


# ==============================================================================
# 3. TÍCH HỢP QUÁI THẬT CỦA B (LIVE COMBAT ENCOUNTER)
# ==============================================================================

func _spawn_floor_enemies(floor_idx: int, target_room: RoomBase) -> void:
	if not NetworkManager.is_host:
		return

	_active_combat_room = target_room
	target_room.on_encounter_started()
	_clear_all_enemies()

	var spawn_markers = target_room.enemy_spawns.get_children()
	var spawn_payload: Array = []

	match floor_idx:
		1:
			spawn_payload.append({"id": _next_enemy_id(), "type": "melee", "pos": spawn_markers[0].global_position})
			spawn_payload.append({"id": _next_enemy_id(), "type": "melee", "pos": spawn_markers[1].global_position})
		2:
			spawn_payload.append({"id": _next_enemy_id(), "type": "melee", "pos": spawn_markers[0].global_position})
			spawn_payload.append({"id": _next_enemy_id(), "type": "ranger", "pos": spawn_markers[1].global_position})
		3:
			spawn_payload.append({"id": _next_enemy_id(), "type": "melee", "pos": spawn_markers[0].global_position})
			spawn_payload.append({"id": _next_enemy_id(), "type": "ranger", "pos": spawn_markers[1].global_position})
			if spawn_markers.size() > 2:
				spawn_payload.append({"id": _next_enemy_id(), "type": "ranger", "pos": spawn_markers[2].global_position})

	_active_enemies_count = spawn_payload.size()
	if NetworkManager.connection_state != NetworkManager.ConnectionState.DISCONNECTED and multiplayer.multiplayer_peer != null:
		rpc("_rpc_spawn_enemies", spawn_payload)
	else:
		_rpc_spawn_enemies(spawn_payload)

	_log("Đã spawn %d quái tại phòng chiến đấu Tầng %d!" % [_active_enemies_count, floor_idx])


func _next_enemy_id() -> String:
	_enemy_uid += 1
	return "Enemy_%d" % _enemy_uid


@rpc("authority", "call_local", "reliable")
func _rpc_spawn_enemies(spawn_payload: Array) -> void:
	for child in enemies_container.get_children():
		child.queue_free()
	var count_before: int = spawn_payload.size()
	for item in spawn_payload:
		var enemy_scene: PackedScene = ENEMY_SCENES.get(item.get("type", "melee"), MELEE_DRONE_SCENE)
		var enemy = enemy_scene.instantiate()
		enemy.name = String(item.get("id", "Enemy"))
		enemy.set_meta("enemy_type", item.get("type", "melee"))
		enemy.global_position = item.get("pos", Vector2.ZERO)
		enemies_container.add_child(enemy)
		if NetworkManager.is_host or NetworkManager.connection_state == NetworkManager.ConnectionState.DISCONNECTED:
			var dmg: Damageable = enemy.get_node_or_null("Damageable")
			if dmg and _active_combat_room:
				var combat_room: RoomBase = _active_combat_room
				dmg.died.connect(func(_info): _on_enemy_killed(combat_room))
	if NetworkManager.is_host or NetworkManager.connection_state == NetworkManager.ConnectionState.DISCONNECTED:
		_active_enemies_count = count_before


func _sync_clear_enemies() -> void:
	if NetworkManager.connection_state != NetworkManager.ConnectionState.DISCONNECTED and multiplayer.multiplayer_peer != null:
		rpc("_rpc_clear_enemies")
	else:
		_clear_all_enemies()


@rpc("authority", "call_local", "reliable")
func _rpc_clear_enemies() -> void:
	_clear_all_enemies()


func _on_enemy_killed(room: RoomBase) -> void:
	_active_enemies_count -= 1
	if _active_enemies_count <= 0:
		_log("Toàn bộ kẻ địch đã bị tiêu diệt! Phòng được dọn sạch!")
		room.on_encounter_cleared()

		if current_floor == 3 and rift_device:
			rift_device.unlock_device()
			_log("THIẾT BỊ RIFT ĐÃ SẴN SÀNG! Hãy tiến lại và nhấn [E] để phong ấn!")


func _clear_all_enemies() -> void:
	for child in enemies_container.get_children():
		child.queue_free()
	_active_enemies_count = 0


# ==============================================================================
# 4. LORE DATA LOGS & PHONG ẤN RIFT (OBJECTIVE)
# ==============================================================================

func _on_data_log_triggered(log_id: String, title: String, content: String) -> void:
	_logs_read_count += 1
	_log("[DATA LOG] Người chơi đã mở đọc: %s" % title)
	data_log_viewer.open_log(title, content)


func _on_rift_sealed() -> void:
	_log("[CHIẾN THẮNG] Vết nứt Rift đã được phong ấn thành công!")
	var stats: Dictionary = {
		"floors": 3,
		"logs": _logs_read_count
	}
	victory_screen.show_victory(stats)


func _on_return_to_menu() -> void:
	NetworkManager.disconnect_game()
	victory_screen.visible = false
	pause_menu.close_menu()
	_clear_all_enemies()
	for child in players_container.get_children():
		players_container.remove_child(child)
		child.queue_free()
	_local_player = null
	players_container.process_mode = Node.PROCESS_MODE_DISABLED
	enemies_container.process_mode = Node.PROCESS_MODE_DISABLED
	_set_floor(1)
	main_menu.open_menu()


func _on_retry_run() -> void:
	victory_screen.visible = false
	_set_floor(1)


# ==============================================================================
# 5. QUẢN LÝ NGƯỜI CHƠI & COMBAT TELEPORT
# ==============================================================================

func _spawn_player(peer_id: int) -> Node2D:
	var existing: Node2D = _get_player(peer_id)
	if existing != null:
		return existing

	var player_instance: CharacterBody2D = PLAYER_SCENE.instantiate()
	player_instance.name = "Player_%d" % peer_id
	player_instance.set("peer_id", peer_id)
	players_container.add_child(player_instance)

	var spawn_pos: Vector2 = _get_current_floor_spawn_position()
	if peer_id != 1:
		spawn_pos += Vector2(32, 0)
	player_instance.global_position = spawn_pos

	if peer_id == NetworkManager.local_peer_id:
		_local_player = player_instance

	_update_all_player_cameras()
	return player_instance


func _get_player(peer_id: int) -> CharacterBody2D:
	for child in players_container.get_children():
		if child is CharacterBody2D and child.get("peer_id") == peer_id:
			return child
	return null


func _prune_stale_players(valid_peers: Dictionary) -> void:
	if valid_peers.is_empty():
		return
	for child in players_container.get_children():
		if child is CharacterBody2D:
			var p_id: int = int(child.get("peer_id"))
			if not valid_peers.has(p_id):
				if child == _local_player:
					_local_player = null
				players_container.remove_child(child)
				child.queue_free()


func _update_all_player_cameras() -> void:
	for child in players_container.get_children():
		if child is CharacterBody2D:
			if child.has_method("update_camera"):
				child.update_camera()
			else:
				var cam: Camera2D = child.get_node_or_null("Camera2D")
				if cam:
					var is_local: bool = (child.get("peer_id") == NetworkManager.local_peer_id)
					cam.enabled = is_local
					if is_local:
						cam.make_current()


func _move_player_to(player: Node2D, pos: Vector2) -> void:
	if player.has_method("teleport_to"):
		player.teleport_to(pos)
	else:
		player.global_position = pos


func _on_combat_teleport_requested(target_room_id: StringName, spawn_pos: Vector2) -> void:
	_log("[COMBAT TELEPORT] Dịch chuyển toàn bộ người chơi về phòng combat %s!" % target_room_id)
	var spread: Array[Vector2] = [Vector2.ZERO, Vector2(0, -24), Vector2(0, 24), Vector2(-24, 0)]
	var offset_idx: int = 0
	for child in players_container.get_children():
		if child is CharacterBody2D:
			var off: Vector2 = spread[offset_idx % spread.size()]
			_move_player_to(child, spawn_pos + off)
			offset_idx += 1


# ==============================================================================
# 6. MẠNG & CHEAT BUTTONS (DEBUG)
# ==============================================================================

func _on_btn_host_pressed() -> void:
	if NetworkManager.create_host(NetworkManager.DEFAULT_PORT, true):
		var scene_path: String = get_tree().current_scene.scene_file_path if get_tree().current_scene else ""
		NetworkManager.mark_game_in_progress(scene_path)
		_log("Đã tạo Host trên cổng %d." % NetworkManager.DEFAULT_PORT)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_request_late_join_sync() -> void:
	if not NetworkManager.is_host:
		return
	var sender_id: int = multiplayer.get_remote_sender_id()
	_spawn_player(sender_id)
	rpc_id(sender_id, "_rpc_apply_late_join_state", current_floor)

	var live_payload: Array = []
	for child in enemies_container.get_children():
		if child is Node2D and is_instance_valid(child) and not child.is_queued_for_deletion():
			var dmg: Damageable = child.get_node_or_null("Damageable")
			if dmg == null or dmg.is_dead:
				continue
			live_payload.append({
				"id": String(child.name),
				"type": child.get_meta("enemy_type", "melee"),
				"pos": child.global_position
			})
	if not live_payload.is_empty():
		rpc_id(sender_id, "_rpc_spawn_enemies", live_payload)

	var host_player: CharacterBody2D = _get_player(1)
	if host_player:
		rpc_id(sender_id, "_rpc_teleport_late_joiner", host_player.global_position + Vector2(32, 0))


@rpc("authority", "call_remote", "reliable")
func _rpc_apply_late_join_state(target_floor: int) -> void:
	if target_floor != current_floor:
		_set_floor(target_floor)


@rpc("authority", "call_remote", "reliable")
func _rpc_teleport_late_joiner(pos: Vector2) -> void:
	if _local_player and is_instance_valid(_local_player):
		_move_player_to(_local_player, pos)


func _on_btn_join_pressed() -> void:
	var target_ip: String = line_edit_ip.text.strip_edges()
	if target_ip.is_empty():
		target_ip = "127.0.0.1"
	NetworkManager.join_game(target_ip)


func _on_btn_host_leave_pressed() -> void:
	NetworkManager.graceful_host_exit()


func _on_btn_disconnect_pressed() -> void:
	NetworkManager.disconnect_game()


func _on_btn_trigger_combat_pressed() -> void:
	if not NetworkManager.is_host:
		return
	var combat_room: RoomBase = null
	match current_floor:
		1: combat_room = $Dungeon/Floor1/Room2
		2: combat_room = $Dungeon/Floor2/Room2
		3: combat_room = $Dungeon/Floor3/Room2
	if combat_room:
		_spawn_floor_enemies(current_floor, combat_room)


func _on_btn_clear_combat_pressed() -> void:
	var combat_room: RoomBase = null
	match current_floor:
		1: combat_room = $Dungeon/Floor1/Room2
		2: combat_room = $Dungeon/Floor2/Room2
		3: combat_room = $Dungeon/Floor3/Room2
	if combat_room:
		combat_room.on_encounter_cleared()
	_sync_clear_enemies()
	if current_floor == 3 and rift_device:
		rift_device.unlock_device()
	_log("Đã giả lập dọn sạch phòng chiến đấu!")


func _on_btn_next_floor_pressed() -> void:
	if NetworkManager.is_host:
		var nxt = 1 if current_floor >= 3 else current_floor + 1
		transition_to_floor(nxt)


func _on_btn_unlock_rift_pressed() -> void:
	if rift_device:
		rift_device.unlock_device()
		_log("Đã mở khóa thiết bị Rift (Cheat Button)!")


func _on_connection_state_changed(state: int) -> void:
	var state_name: String = NetworkManager.ConnectionState.keys()[state]
	lbl_status.text = "Trạng thái: %s | ID: %d | Host: %s" % [
		state_name,
		NetworkManager.local_peer_id,
		"CÓ" if NetworkManager.is_host else "KHÔNG"
	]
	_log("[Mạng] Trạng thái: %s" % state_name)
	if state == NetworkManager.ConnectionState.DISCONNECTED and not NetworkManager.is_solo_mode and main_menu and main_menu.visible:
		for child in players_container.get_children():
			players_container.remove_child(child)
			child.queue_free()
		_local_player = null
	if state == NetworkManager.ConnectionState.CONNECTED_CLIENT and not (main_menu and main_menu.visible):
		_spawn_player(NetworkManager.local_peer_id)
	_update_all_player_cameras()


func _on_peer_list_updated(peers: Dictionary) -> void:
	var info: String = "Danh sách Peers:\n"
	for id in peers.keys():
		var p_data: Dictionary = peers[id]
		var ping: float = p_data.get("ping", 0.0)
		var score: float = p_data.get("stability_score", 0.0)
		info += "• P%s [ID %d]: Ping %.1fms | Ổn định: %.1f\n" % [
			"1 (Host)" if id == 1 else "2 (Client)",
			id,
			ping,
			score
		]

	lbl_peers.text = info
	if main_menu and main_menu.visible:
		return

	_prune_stale_players(peers)
	for id in peers.keys():
		_spawn_player(id)
	_update_all_player_cameras()


func _on_host_migration_started() -> void:
	_log("[HOST MIGRATION] Host cũ đã rời! Đang chọn Client ổn định nhất...")


func _on_host_migrated(new_host_id: int, is_self_host: bool) -> void:
	if is_self_host:
		for child in players_container.get_children():
			if child != _local_player:
				players_container.remove_child(child)
				child.queue_free()
		if _local_player and is_instance_valid(_local_player):
			_local_player.name = "Player_1"
			_local_player.set("peer_id", 1)
		else:
			_spawn_player(1)
		_log("[HOST MIGRATION THÀNH CÔNG] Đã thăng cấp thành HOST mới!")
	else:
		_log("[HOST MIGRATION] Đã kết nối lại tới Host mới (ID: %d)!" % new_host_id)
	_update_all_player_cameras()


func _on_network_error(msg: String) -> void:
	_log("[LỖI] %s" % msg)


func _on_btn_toggle_ui_pressed() -> void:
	control_panel.visible = not control_panel.visible
	btn_toggle_ui.text = "Hiện Bảng Điều Khiển (F1)" if not control_panel.visible else "Ẩn Bảng Điều Khiển (F1)"


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_F1:
			_on_btn_toggle_ui_pressed()
		elif event.keycode == KEY_ESCAPE:
			if not main_menu.visible and not data_log_viewer.visible and not victory_screen.visible:
				pause_menu.toggle_menu()
				get_viewport().set_input_as_handled()


func _log(msg: String) -> void:
	var time_str: String = Time.get_time_string_from_system()
	if log_console:
		log_console.append_text("[%s] %s\n" % [time_str, msg])
