class_name TestM3C
extends Node2D
## Scene nghiệm thu Milestone 3 (M3) cho Người C.
## Tích hợp trọn vẹn:
## 1. Sinh Dungeon bán ngẫu nhiên 5-7 phòng/tầng (DungeonGenerator) + Fallback layout.
## 2. 3 Tầng Asterion với sắc thái môi trường riêng + Thang máy chuyển tầng đồng bộ.
## 3. 3 Data Logs cốt truyện + Lưu tiến trình (LoreManager).
## 4. Quái thường, Elite, Boss/Rift Device + Epilogue Victory Screen.
## 5. Luồng Thất bại (DefeatScreen) + Chơi lại (Retry) + Về Căn cứ.

const PLAYER_SCENE: PackedScene = preload("res://scenes/player/player.tscn")
const ROOM_BASE_SCENE: PackedScene = preload("res://scenes/rooms/room_base.tscn")
const ELEVATOR_SCENE: PackedScene = preload("res://scenes/dungeon/elevator.tscn")
const DATA_LOG_SCENE: PackedScene = preload("res://scenes/lore/data_log_terminal.tscn")
const RIFT_DEVICE_SCENE: PackedScene = preload("res://scenes/objective/rift_device.tscn")

const MELEE_DRONE_SCENE: PackedScene = preload("res://scenes/enemies/melee_drone/melee_drone.tscn")
const RANGER_DRONE_SCENE: PackedScene = preload("res://scenes/enemies/ranger_drone/ranger_drone.tscn")
const BRUTE_GOLEM_SCENE: PackedScene = preload("res://scenes/enemies/brute_golem/brute_golem.tscn")
const ELITE_BRUTE_SCENE: PackedScene = preload("res://scenes/enemies/elite/elite_brute_golem.tscn")
const ELITE_MELEE_SCENE: PackedScene = preload("res://scenes/enemies/elite/elite_melee_drone.tscn")

@onready var rooms_container: Node2D = $Rooms
@onready var players_container: Node2D = $Players
@onready var enemies_container: Node2D = $Enemies

# UI Components
@onready var control_panel: Panel = $CanvasLayer/ControlPanel
@onready var lbl_current_floor: Label = $CanvasLayer/LblCurrentFloor
@onready var btn_toggle_ui: Button = $CanvasLayer/BtnToggleUI
@onready var data_log_viewer: DataLogViewer = $CanvasLayer/DataLogViewer
@onready var victory_screen: VictoryScreen = $CanvasLayer/VictoryScreen
@onready var defeat_screen: DefeatScreen = $CanvasLayer/DefeatScreen
@onready var minimap: Minimap = $CanvasLayer/Minimap

# Network & Debug Controls
@onready var btn_host: Button = $CanvasLayer/ControlPanel/VBox/HBoxNet/BtnHost
@onready var line_edit_ip: LineEdit = $CanvasLayer/ControlPanel/VBox/HBoxNet/LineEditIP
@onready var btn_join: Button = $CanvasLayer/ControlPanel/VBox/HBoxNet/BtnJoin
@onready var btn_host_leave: Button = $CanvasLayer/ControlPanel/VBox/HBoxNet/BtnHostLeave
@onready var btn_disconnect: Button = $CanvasLayer/ControlPanel/VBox/HBoxNet/BtnDisconnect

@onready var btn_clear_combat: Button = $CanvasLayer/ControlPanel/VBox/HBoxCombat/BtnClearCombat
@onready var btn_next_floor: Button = $CanvasLayer/ControlPanel/VBox/HBoxCombat/BtnNextFloor
@onready var btn_unlock_rift: Button = $CanvasLayer/ControlPanel/VBox/HBoxCombat/BtnUnlockRift
@onready var btn_sim_defeat: Button = $CanvasLayer/ControlPanel/VBox/HBoxCombat/BtnSimDefeat
@onready var lbl_status: Label = $CanvasLayer/ControlPanel/VBox/LblStatus
@onready var lbl_peers: Label = $CanvasLayer/ControlPanel/VBox/LblPeers
@onready var log_console: RichTextLabel = $CanvasLayer/ControlPanel/VBox/LogConsole

var current_floor: int = 1
var dungeon_seed: int = 12345
var _room_grid: Dictionary = {} # { Vector2i: RoomBase }
var _active_combat_room: RoomBase = null
var _active_rift_device: RiftDevice = null
var _active_enemies_count: int = 0
var _total_kills: int = 0


func _ready() -> void:
	# Kết nối UI Buttons
	btn_host.pressed.connect(_on_btn_host_pressed)
	btn_join.pressed.connect(_on_btn_join_pressed)
	btn_host_leave.pressed.connect(_on_btn_host_leave_pressed)
	btn_disconnect.pressed.connect(_on_btn_disconnect_pressed)
	btn_clear_combat.pressed.connect(_on_btn_clear_combat_pressed)
	btn_next_floor.pressed.connect(_on_btn_next_floor_pressed)
	btn_unlock_rift.pressed.connect(_on_btn_unlock_rift_pressed)
	btn_sim_defeat.pressed.connect(_on_btn_sim_defeat_pressed)
	btn_toggle_ui.pressed.connect(_on_btn_toggle_ui_pressed)

	# Kết nối NetworkManager
	NetworkManager.connection_state_changed.connect(_on_connection_state_changed)
	NetworkManager.peer_list_updated.connect(_on_peer_list_updated)
	NetworkManager.host_migration_started.connect(_on_host_migration_started)
	NetworkManager.host_migrated.connect(_on_host_migrated)
	NetworkManager.combat_teleport_requested.connect(_on_combat_teleport_requested)
	NetworkManager.error_occurred.connect(_on_network_error)

	# Kết nối Victory & Defeat Screens
	victory_screen.return_to_menu_requested.connect(_on_return_to_menu)
	victory_screen.retry_requested.connect(_on_retry_run)
	defeat_screen.return_to_menu_requested.connect(_on_return_to_menu)
	defeat_screen.retry_requested.connect(_on_retry_run)

	# Sinh seed mới nếu là Host hoặc chạy đơn
	randomize()
	dungeon_seed = randi() % 100000

	# Khởi tạo Tầng 1
	_build_floor(1, dungeon_seed)
	_spawn_player(NetworkManager.local_peer_id)
	if minimap:
		minimap.setup(rooms_container, players_container, enemies_container)
	_log("[M3 KHỞI CHẠY] Đã sinh Dungeon bán ngẫu nhiên (5-7 phòng/tầng). Seed: %d" % dungeon_seed)


# ==============================================================================
# 1. XÂY DỰNG DUNGEON BÁN NGẪU NHIÊN 5-7 PHÒNG & CHUYỂN TẦNG
# ==============================================================================

func transition_to_floor(target_floor_num: int) -> void:
	if not NetworkManager.is_host:
		return
	rpc("_rpc_sync_floor_layout", target_floor_num, dungeon_seed)


@rpc("authority", "call_local", "reliable")
func _rpc_sync_floor_layout(floor_num: int, seed_val: int) -> void:
	dungeon_seed = seed_val
	_build_floor(floor_num, seed_val)
	_log("Đã chuyển sang Tầng %d (Seed: %d)!" % [floor_num, seed_val])


func _build_floor(floor_num: int, seed_val: int) -> void:
	current_floor = clampi(floor_num, 1, 3)

	# Dọn dẹp tầng cũ
	_clear_all_enemies()
	for child in rooms_container.get_children():
		child.queue_free()
	_room_grid.clear()
	_active_combat_room = null
	_active_rift_device = null

	# Sinh layout bán ngẫu nhiên 5-7 phòng
	var descriptors: Array[Dictionary] = DungeonGenerator.generate_floor_layout(current_floor, seed_val)

	for desc in descriptors:
		var room: RoomBase = ROOM_BASE_SCENE.instantiate()
		room.grid_pos = desc["grid_pos"]
		room.position = desc["world_pos"]
		room.room_type = desc["room_type"]
		room.room_id = &"f%d_%d_%d" % [current_floor, room.grid_pos.x, room.grid_pos.y]
		rooms_container.add_child(room)

		room.configure_doors(desc["connections"])
		room.apply_floor_theme(current_floor)
		_room_grid[room.grid_pos] = room

		# Kết nối cửa liên phòng theo lưới
		room.door_traversed.connect(func(dir: int, player: Node2D):
			_on_room_door_traversed(room, dir, player)
		)

		# Kết nối kích hoạt quái khi vào phòng chiến đấu
		room.encounter_requested.connect(func(r: RoomBase):
			if NetworkManager.is_host:
				_spawn_room_enemies(current_floor, r)
		)

		# Gắn Data Log Terminal nếu có
		if desc["has_data_log"]:
			var terminal: DataLogTerminal = DATA_LOG_SCENE.instantiate()
			terminal.log_id = desc["log_id"]
			terminal.position = Vector2(-180, -80)
			room.add_child(terminal)
			terminal.log_triggered.connect(_on_data_log_triggered)

		# Gắn Thang máy nếu là phòng Exit Tầng 1/2
		if desc["has_elevator"]:
			var elev: Elevator = ELEVATOR_SCENE.instantiate()
			elev.target_floor = current_floor + 1
			elev.position = Vector2(0, 0)
			room.add_child(elev)
			elev.floor_transition_triggered.connect(transition_to_floor)

		# Gắn Thiết bị Rift nếu là phòng Boss Tầng 3
		if desc["has_rift"]:
			var rift: RiftDevice = RIFT_DEVICE_SCENE.instantiate()
			rift.position = Vector2(0, 0)
			room.add_child(rift)
			_active_rift_device = rift
			rift.rift_sealed.connect(_on_rift_sealed)

		# Đánh dấu vị trí Shop / Reward của A
		if desc["has_shop_spot"]:
			var shop_lbl := Label.new()
			shop_lbl.text = "[VỊ TRÍ SHOP / NÂNG CẤP (A)]"
			shop_lbl.position = Vector2(-100, -20)
			shop_lbl.modulate = Color("#FFD700")
			room.add_child(shop_lbl)

	_update_floor_header(descriptors.size())

	# Đưa tất cả người chơi về phòng Spawn (0, 0) của tầng mới
	var spawn_room: RoomBase = _room_grid.get(Vector2i.ZERO)
	if spawn_room:
		var spawn_pos: Vector2 = spawn_room.player_spawn.global_position
		var idx: int = 0
		for p in players_container.get_children():
			if p is CharacterBody2D:
				_move_player_to(p, spawn_pos + Vector2(idx * 32.0, 0))
				idx += 1

	_update_all_player_cameras()


func _update_floor_header(room_count: int) -> void:
	var floor_names: Dictionary = {
		1: "TẦNG 1: KHU TIẾP CẬN",
		2: "TẦNG 2: KHU NGHIÊN CỨU",
		3: "TẦNG 3: KHU LÕI PHẢN ỨNG"
	}
	var unlocked_logs: int = LoreManager.get_unlocked_count()
	lbl_current_floor.text = "%s (%d Phòng) | Data Logs: %d/3" % [
		floor_names.get(current_floor, ""),
		room_count,
		unlocked_logs
	]


func _on_room_door_traversed(from_room: RoomBase, dir: int, player: Node2D) -> void:
	var offset_grid := Vector2i.ZERO
	var target_door_name := ""
	var enter_offset := Vector2.ZERO

	match dir:
		Door.Direction.NORTH:
			offset_grid = Vector2i.UP
			target_door_name = "DoorSouth"
			enter_offset = Vector2(0, -80)
		Door.Direction.SOUTH:
			offset_grid = Vector2i.DOWN
			target_door_name = "DoorNorth"
			enter_offset = Vector2(0, 80)
		Door.Direction.EAST:
			offset_grid = Vector2i.RIGHT
			target_door_name = "DoorWest"
			enter_offset = Vector2(80, 0)
		Door.Direction.WEST:
			offset_grid = Vector2i.LEFT
			target_door_name = "DoorEast"
			enter_offset = Vector2(-80, 0)

	var next_grid: Vector2i = from_room.grid_pos + offset_grid
	if _room_grid.has(next_grid):
		var next_room: RoomBase = _room_grid[next_grid]
		var target_door: Node2D = next_room.doors_container.get_node_or_null(target_door_name)
		if target_door:
			_move_player_to(player, target_door.global_position + enter_offset)


# ==============================================================================
# 2. ENCOUNTER QUÁI THƯỜNG, ELITE & GUARDIAN/BOSS
# ==============================================================================

func _spawn_room_enemies(floor_idx: int, room: RoomBase) -> void:
	if not NetworkManager.is_host:
		return

	_active_combat_room = room
	room.on_encounter_started()
	_clear_all_enemies()

	var markers: Array = room.enemy_spawns.get_children()
	var spawn_list: Array = []

	if room.room_type == RoomBase.RoomType.BOSS:
		# Phòng Boss Tầng 3: Elite Brute + Guard Drones
		spawn_list.append({"scene": ELITE_BRUTE_SCENE, "pos": markers[0].global_position})
		spawn_list.append({"scene": RANGER_DRONE_SCENE, "pos": markers[1].global_position})
		spawn_list.append({"scene": ELITE_MELEE_SCENE, "pos": markers[2].global_position})
	elif room.room_type == RoomBase.RoomType.ELITE:
		# Phòng Elite
		spawn_list.append({"scene": BRUTE_GOLEM_SCENE, "pos": markers[0].global_position})
		spawn_list.append({"scene": ELITE_MELEE_SCENE, "pos": markers[1].global_position})
	else:
		# Phòng Combat thường theo tầng
		spawn_list.append({"scene": MELEE_DRONE_SCENE, "pos": markers[0].global_position})
		if floor_idx >= 2:
			spawn_list.append({"scene": RANGER_DRONE_SCENE, "pos": markers[1].global_position})
		else:
			spawn_list.append({"scene": MELEE_DRONE_SCENE, "pos": markers[1].global_position})

	_active_enemies_count = spawn_list.size()
	for item in spawn_list:
		var enemy = item["scene"].instantiate()
		enemy.global_position = item["pos"]
		enemies_container.add_child(enemy)
		var dmg: Damageable = enemy.get_node_or_null("Damageable")
		if dmg:
			dmg.died.connect(func(_info): _on_enemy_killed(room))

	_log("Bắt đầu giao tranh (%s): %d kẻ địch xuất hiện!" % [RoomBase.RoomType.keys()[room.room_type], _active_enemies_count])


func _on_enemy_killed(room: RoomBase) -> void:
	_total_kills += 1
	_active_enemies_count -= 1
	if _active_enemies_count <= 0:
		_log("Phòng %s đã được dọn sạch!" % room.room_id)
		room.on_encounter_cleared()
		_active_combat_room = null

		if room.room_type == RoomBase.RoomType.BOSS and _active_rift_device:
			_active_rift_device.unlock_device()
			_log("BOSS ĐÃ BỊ HẠ! Thiết bị phong ấn Rift đã mở khóa!")


func _clear_all_enemies() -> void:
	for child in enemies_container.get_children():
		child.queue_free()
	_active_enemies_count = 0


# ==============================================================================
# 3. DATA LOGS, ĐÓNG RIFT, VICTORY & DEFEAT / RETRY
# ==============================================================================

func _on_data_log_triggered(log_id: String, title: String, content: String) -> void:
	_update_floor_header(_room_grid.size())
	_log("[DATA LOG ĐÃ MỞ] %s (Đã lưu vào Lore Codex)" % title)
	data_log_viewer.open_log(title, content)


func _on_rift_sealed() -> void:
	_log("[VICTORY] Vết nứt Rift đã được phong ấn hoàn toàn!")
	victory_screen.show_victory({
		"floors": 3,
		"kills": _total_kills
	})


func _on_player_died(_hit_info: Dictionary) -> void:
	# Kiểm tra xem toàn bộ người chơi đã chết chưa
	var any_alive: bool = false
	for p in players_container.get_children():
		if p is CharacterBody2D:
			var dmg: Damageable = p.get_node_or_null("Damageable")
			if dmg and not dmg.is_dead:
				any_alive = true
				break

	if not any_alive:
		_trigger_defeat()


func _trigger_defeat() -> void:
	_log("[DEFEAT] Toàn bộ đội thám hiểm đã tử trận!")
	defeat_screen.show_defeat({
		"floor": current_floor,
		"logs": LoreManager.get_unlocked_count()
	})


func _on_retry_run() -> void:
	if NetworkManager.is_host:
		var new_seed: int = randi() % 100000
		rpc("_rpc_retry_run", new_seed)
	else:
		_log("Chờ Host khởi động lại lượt chơi...")


@rpc("authority", "call_local", "reliable")
func _rpc_retry_run(new_seed: int) -> void:
	victory_screen.visible = false
	defeat_screen.visible = false
	_total_kills = 0
	for p in players_container.get_children():
		if p.has_method("revive"):
			p.revive()
	dungeon_seed = new_seed
	_build_floor(1, new_seed)
	_log("[RETRY] Bắt đầu lượt thám hiểm mới! Seed: %d" % new_seed)


func _on_return_to_menu() -> void:
	NetworkManager.disconnect_game()
	get_tree().change_scene_to_file("res://scenes/ui/main_menu.tscn")


# ==============================================================================
# 4. QUẢN LÝ NGƯỜI CHƠI & MẠNG
# ==============================================================================

func _spawn_player(peer_id: int) -> Node2D:
	var existing: Node2D = _get_player(peer_id)
	if existing != null:
		return existing

	var player_instance: CharacterBody2D = PLAYER_SCENE.instantiate()
	player_instance.name = "Player_%d" % peer_id
	player_instance.set("peer_id", peer_id)
	players_container.add_child(player_instance)

	var dmg: Damageable = player_instance.get_node_or_null("Damageable")
	if dmg:
		dmg.died.connect(_on_player_died)

	var spawn_room: RoomBase = _room_grid.get(Vector2i.ZERO)
	var spawn_pos: Vector2 = spawn_room.player_spawn.global_position if spawn_room else Vector2.ZERO
	if peer_id != 1:
		spawn_pos += Vector2(32, 0)
	player_instance.global_position = spawn_pos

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


func _move_player_to(player: Node2D, pos: Vector2) -> void:
	if player.has_method("teleport_to"):
		player.teleport_to(pos)
	else:
		player.global_position = pos


func _on_combat_teleport_requested(target_room_id: StringName, spawn_pos: Vector2) -> void:
	_log("[COMBAT TELEPORT] Kéo toàn bộ đội vào phòng %s!" % target_room_id)
	var offset_idx: int = 0
	for child in players_container.get_children():
		if child is CharacterBody2D:
			_move_player_to(child, spawn_pos + Vector2(offset_idx * 30.0, 0))
			offset_idx += 1


func _on_btn_host_pressed() -> void:
	if NetworkManager.create_host():
		_log("Đã tạo Host trên cổng %d." % NetworkManager.DEFAULT_PORT)


func _on_btn_join_pressed() -> void:
	var target_ip: String = line_edit_ip.text.strip_edges()
	if target_ip.is_empty():
		target_ip = "127.0.0.1"
	NetworkManager.join_game(target_ip)


func _on_btn_host_leave_pressed() -> void:
	NetworkManager.graceful_host_exit()


func _on_btn_disconnect_pressed() -> void:
	NetworkManager.disconnect_game()


func _on_btn_clear_combat_pressed() -> void:
	if _active_combat_room:
		_active_combat_room.on_encounter_cleared()
		if _active_combat_room.room_type == RoomBase.RoomType.BOSS and _active_rift_device:
			_active_rift_device.unlock_device()
	_clear_all_enemies()
	_log("Đã dọn sạch quái trong phòng (Cheat)!")


func _on_btn_next_floor_pressed() -> void:
	if NetworkManager.is_host:
		var nxt = 1 if current_floor >= 3 else current_floor + 1
		transition_to_floor(nxt)


func _on_btn_unlock_rift_pressed() -> void:
	if _active_rift_device:
		_active_rift_device.unlock_device()
		_log("Đã mở khóa thiết bị Rift (Cheat)!")


func _on_btn_sim_defeat_pressed() -> void:
	_trigger_defeat()


func _on_connection_state_changed(state: int) -> void:
	var state_name: String = NetworkManager.ConnectionState.keys()[state]
	lbl_status.text = "Trạng thái: %s | ID: %d | Host: %s" % [
		state_name,
		NetworkManager.local_peer_id,
		"CÓ" if NetworkManager.is_host else "KHÔNG"
	]
	if state == NetworkManager.ConnectionState.CONNECTED_CLIENT:
		_spawn_player(NetworkManager.local_peer_id)
	_update_all_player_cameras()


func _on_peer_list_updated(peers: Dictionary) -> void:
	var info: String = "Danh sách Peers:\n"
	for id in peers.keys():
		var p_data: Dictionary = peers[id]
		info += "• P%s [ID %d]: Ping %.1fms | Ổn định: %.1f\n" % [
			"1 (Host)" if id == 1 else "2 (Client)",
			id,
			p_data.get("ping", 0.0),
			p_data.get("stability_score", 0.0)
		]
		_spawn_player(id)

	lbl_peers.text = info
	_update_all_player_cameras()


func _on_host_migration_started() -> void:
	_log("[HOST MIGRATION] Đang chuyển quyền Host...")


func _on_host_migrated(new_host_id: int, is_self_host: bool) -> void:
	_log("[HOST MIGRATION] %s" % ("Máy này đã thành Host mới!" if is_self_host else "Đã kết nối Host mới %d" % new_host_id))
	_update_all_player_cameras()


func _on_network_error(msg: String) -> void:
	_log("[LỖI] %s" % msg)


func _on_btn_toggle_ui_pressed() -> void:
	control_panel.visible = not control_panel.visible
	btn_toggle_ui.text = "Hiện Bảng Điều Khiển (F1)" if not control_panel.visible else "Ẩn Bảng Điều Khiển (F1)"


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_F1:
		_on_btn_toggle_ui_pressed()


func _log(msg: String) -> void:
	var time_str: String = Time.get_time_string_from_system()
	if log_console:
		log_console.append_text("[%s] %s\n" % [time_str, msg])
