class_name TestM1C
extends Node2D
## Scene kiểm thử độc lập Milestone 1 (M1) cho Người C.
## Tích hợp:
## 1. 3 phòng liên thông (Spawn, Combat, Reward).
## 2. Nhân vật Nova (Player) hỗ trợ Co-op 2 người, camera riêng từng máy, phân biệt màu P1/P2.
## 3. Mạng ENet, Host Migration tự động chọn client ổn định nhất khi host thoát.
## 4. Cơ chế Combat Teleport: khi Host kích hoạt combat, toàn bộ người chơi được kéo về phòng combat.

const PLAYER_SCENE: PackedScene = preload("res://scenes/player/player.tscn")

@onready var room_1: RoomBase = $Rooms/Room1
@onready var room_2: RoomBase = $Rooms/Room2
@onready var room_3: RoomBase = $Rooms/Room3
@onready var players_container: Node2D = $Players

# UI Nodes
@onready var ui_panel: Panel = $CanvasLayer/ControlPanel
@onready var btn_host: Button = $CanvasLayer/ControlPanel/VBox/HBoxNet/BtnHost
@onready var btn_join: Button = $CanvasLayer/ControlPanel/VBox/HBoxNet/BtnJoin
@onready var line_edit_ip: LineEdit = $CanvasLayer/ControlPanel/VBox/HBoxNet/LineEditIP
@onready var btn_host_leave: Button = $CanvasLayer/ControlPanel/VBox/HBoxNet/BtnHostLeave
@onready var btn_disconnect: Button = $CanvasLayer/ControlPanel/VBox/HBoxNet/BtnDisconnect
@onready var btn_trigger_combat: Button = $CanvasLayer/ControlPanel/VBox/HBoxCombat/BtnTriggerCombat
@onready var btn_clear_combat: Button = $CanvasLayer/ControlPanel/VBox/HBoxCombat/BtnClearCombat
@onready var lbl_status: Label = $CanvasLayer/ControlPanel/VBox/LblStatus
@onready var lbl_peers: Label = $CanvasLayer/ControlPanel/VBox/LblPeers
@onready var log_console: RichTextLabel = $CanvasLayer/ControlPanel/VBox/LogConsole
@onready var btn_toggle_ui: Button = $CanvasLayer/BtnToggleUI


func _ready() -> void:
	# Kết nối UI Buttons
	btn_host.pressed.connect(_on_btn_host_pressed)
	btn_join.pressed.connect(_on_btn_join_pressed)
	btn_host_leave.pressed.connect(_on_btn_host_leave_pressed)
	btn_disconnect.pressed.connect(_on_btn_disconnect_pressed)
	btn_trigger_combat.pressed.connect(_on_btn_trigger_combat_pressed)
	btn_clear_combat.pressed.connect(_on_btn_clear_combat_pressed)
	btn_toggle_ui.pressed.connect(_on_btn_toggle_ui_pressed)

	# Kết nối NetworkManager
	NetworkManager.connection_state_changed.connect(_on_connection_state_changed)
	NetworkManager.peer_list_updated.connect(_on_peer_list_updated)
	NetworkManager.host_migration_started.connect(_on_host_migration_started)
	NetworkManager.host_migrated.connect(_on_host_migrated)
	NetworkManager.combat_teleport_requested.connect(_on_combat_teleport_requested)
	NetworkManager.error_occurred.connect(_on_network_error)

	# Kết nối sự kiện cửa liên phòng
	room_1.door_traversed.connect(_on_room_1_door_traversed)
	room_2.door_traversed.connect(_on_room_2_door_traversed)
	room_3.door_traversed.connect(_on_room_3_door_traversed)

	# Spawn người chơi mặc định ban đầu
	_spawn_player(1)
	_log("[M1 TEST SCENE SẴN SÀNG] Sử dụng WASD để di chuyển, chuột để ngắm/bắn, Space để Dash.")
	_log("Nhấn 'Tạo Host' hoặc mở game thứ 2 nhấn 'Tham gia' để thử nghiệm co-op.")


# ==============================================================================
# QUẢN LÝ NGƯỜI CHƠI (PLAYER SPAWNING & POSITIONING)
# ==============================================================================

func _spawn_player(peer_id: int) -> Node2D:
	var existing: Node2D = _get_player(peer_id)
	if existing != null:
		return existing

	var player_instance: CharacterBody2D = PLAYER_SCENE.instantiate()
	player_instance.name = "Player_%d" % peer_id
	player_instance.set("peer_id", peer_id)
	players_container.add_child(player_instance)

	# Định vị trí xuất phát tại phòng 1
	var spawn_pos: Vector2 = room_1.player_spawn.global_position
	if peer_id != 1:
		spawn_pos += Vector2(32, 0) # Offset nhẹ để 2 người không đứng đè lên nhau
	player_instance.global_position = spawn_pos

	_log("Đã khởi tạo người chơi P%d (ID: %d)." % [1 if peer_id == 1 else 2, peer_id])
	_update_all_player_cameras()
	return player_instance


func _get_player(peer_id: int) -> CharacterBody2D:
	for child in players_container.get_children():
		if child is CharacterBody2D and child.get("peer_id") == peer_id:
			return child
	return null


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


# ==============================================================================
# CHUYỂN PHÒNG QUA CỬA (ROOM TRANSITIONS)
# ==============================================================================

func _on_room_1_door_traversed(dir: int, player: Node2D) -> void:
	if dir == Door.Direction.EAST:
		_log("Người chơi đi qua Cửa Đông Phòng 1 -> Đến Phòng 2 (Combat).")
		var target_pos: Vector2 = room_2.doors_container.get_node("DoorWest").global_position + Vector2(80, 0)
		_move_player_to(player, target_pos)


func _on_room_2_door_traversed(dir: int, player: Node2D) -> void:
	if dir == Door.Direction.WEST:
		_log("Người chơi đi qua Cửa Tây Phòng 2 -> Trở về Phòng 1 (Spawn).")
		var target_pos: Vector2 = room_1.doors_container.get_node("DoorEast").global_position - Vector2(80, 0)
		_move_player_to(player, target_pos)
	elif dir == Door.Direction.EAST:
		_log("Người chơi đi qua Cửa Đông Phòng 2 -> Đến Phòng 3 (Reward/Shop).")
		var target_pos: Vector2 = room_3.doors_container.get_node("DoorWest").global_position + Vector2(80, 0)
		_move_player_to(player, target_pos)


func _on_room_3_door_traversed(dir: int, player: Node2D) -> void:
	if dir == Door.Direction.WEST:
		_log("Người chơi đi qua Cửa Tây Phòng 3 -> Trở về Phòng 2 (Combat).")
		var target_pos: Vector2 = room_2.doors_container.get_node("DoorEast").global_position - Vector2(80, 0)
		_move_player_to(player, target_pos)


func _move_player_to(player: Node2D, pos: Vector2) -> void:
	if player.has_method("teleport_to"):
		player.teleport_to(pos)
	else:
		player.global_position = pos


# ==============================================================================
# COMBAT TELEPORTATION
# ==============================================================================

func _on_combat_teleport_requested(target_room_id: StringName, spawn_pos: Vector2) -> void:
	_log("[COMBAT TELEPORT] Host kích hoạt Combat tại %s! Dịch chuyển toàn bộ người chơi về phòng này!" % target_room_id)
	var offset_idx: int = 0
	for child in players_container.get_children():
		if child is CharacterBody2D:
			var target: Vector2 = spawn_pos + Vector2(offset_idx * 30.0, 0)
			_move_player_to(child, target)
			offset_idx += 1


func _on_btn_trigger_combat_pressed() -> void:
	if not NetworkManager.is_host:
		_log("[CẢNH BÁO] Chỉ Host mới có quyền kích hoạt Combat.")
		return
	_log("Host kích hoạt Combat tại Phòng 2...")
	room_2.on_encounter_started()


func _on_btn_clear_combat_pressed() -> void:
	_log("Dọn sạch phòng: Cửa Phòng 2 đã mở khóa!")
	room_2.on_encounter_cleared()


# ==============================================================================
# MẠNG & HOST MIGRATION
# ==============================================================================

func _on_btn_host_pressed() -> void:
	_log("Đang khởi tạo Host...")
	if NetworkManager.create_host():
		_log("Đã mở phòng Host thành công trên cổng %d." % NetworkManager.DEFAULT_PORT)


func _on_btn_join_pressed() -> void:
	var target_ip: String = line_edit_ip.text.strip_edges()
	if target_ip.is_empty():
		target_ip = "127.0.0.1"
	_log("Đang kết nối tới %s..." % target_ip)
	NetworkManager.join_game(target_ip)


func _on_btn_host_leave_pressed() -> void:
	_log("Host rời phòng: Tự động chọn Client có mạng ổn định nhất để thăng cấp làm Host mới...")
	NetworkManager.graceful_host_exit()


func _on_btn_disconnect_pressed() -> void:
	_log("Đã ngắt kết nối.")
	NetworkManager.disconnect_game()


func _on_connection_state_changed(state: int) -> void:
	var state_name: String = NetworkManager.ConnectionState.keys()[state]
	lbl_status.text = "Trạng thái: %s | ID: %d | Host: %s" % [
		state_name,
		NetworkManager.local_peer_id,
		"CÓ" if NetworkManager.is_host else "KHÔNG"
	]
	_log("[Mạng] Trạng thái: %s" % state_name)
	if state == NetworkManager.ConnectionState.CONNECTED_CLIENT:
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
		_spawn_player(id)

	lbl_peers.text = info
	_update_all_player_cameras()


func _on_host_migration_started() -> void:
	_log("[HOST MIGRATION] Host cũ đã rời! Hệ thống đang chọn Client có mạng ổn định nhất làm Host mới...")


func _on_host_migrated(new_host_id: int, is_self_host: bool) -> void:
	if is_self_host:
		_log("[HOST MIGRATION THÀNH CÔNG] Máy này có kết nối ổn định nhất! Đã thăng cấp thành HOST mới!")
	else:
		_log("[HOST MIGRATION] Đã kết nối lại thành công tới Host mới (ID: %d)!" % new_host_id)
	_update_all_player_cameras()


func _on_network_error(msg: String) -> void:
	_log("[LỖI] %s" % msg)


func _on_btn_toggle_ui_pressed() -> void:
	ui_panel.visible = not ui_panel.visible
	btn_toggle_ui.text = "Hiện Bảng Điều Khiển (F1)" if not ui_panel.visible else "Ẩn Bảng Điều Khiển (F1)"


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_F1:
		_on_btn_toggle_ui_pressed()


func _log(msg: String) -> void:
	var time_str: String = Time.get_time_string_from_system()
	if log_console:
		log_console.append_text("[%s] %s\n" % [time_str, msg])
