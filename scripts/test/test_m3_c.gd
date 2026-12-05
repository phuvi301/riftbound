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
const COMBAT_ROOM_SCENE: PackedScene = preload("res://scenes/rooms/combat_room.tscn")
const ELITE_ROOM_SCENE: PackedScene = preload("res://scenes/rooms/elite_room.tscn")
const SHOP_ROOM_SCENE: PackedScene = preload("res://scenes/rooms/shop_room.tscn")
const BOSS_ROOM_SCENE: PackedScene = preload("res://scenes/rooms/boss_room.tscn")
const SHOP_STATION_SCENE: PackedScene = preload("res://scenes/items/shop_station.tscn")
const ELEVATOR_SCENE: PackedScene = preload("res://scenes/dungeon/elevator.tscn")
const DATA_LOG_SCENE: PackedScene = preload("res://scenes/lore/data_log_terminal.tscn")
const RIFT_DEVICE_SCENE: PackedScene = preload("res://scenes/objective/rift_device.tscn")
const WALL_PANEL_TEX: Texture2D = preload("res://assets/tilesets/wall_panel.png")

const MELEE_DRONE_SCENE: PackedScene = preload("res://scenes/enemies/melee_drone/melee_drone.tscn")
const RANGER_DRONE_SCENE: PackedScene = preload("res://scenes/enemies/ranger_drone/ranger_drone.tscn")
const BRUTE_GOLEM_SCENE: PackedScene = preload("res://scenes/enemies/brute_golem/brute_golem.tscn")
const ELITE_ENEMY_SCENE: PackedScene = preload("res://scenes/enemies/elite/elite_enemy.tscn")
const GUARDIAN_BOSS_SCENE: PackedScene = preload("res://scenes/enemies/guardian/guardian.tscn")

const ENEMY_SCENES: Dictionary = {
	"boss": GUARDIAN_BOSS_SCENE,
	"melee": MELEE_DRONE_SCENE,
	"ranger": RANGER_DRONE_SCENE,
	"brute": BRUTE_GOLEM_SCENE,
	"elite_brute": ELITE_ENEMY_SCENE,
	"elite": ELITE_ENEMY_SCENE,
	"elite_melee": ELITE_ENEMY_SCENE,
}

@onready var rooms_container: Node2D = $Rooms
@onready var players_container: Node2D = $Players
@onready var enemies_container: Node2D = $Enemies

# UI Components
@onready var control_panel: Panel = $CanvasLayer/ControlPanel
@onready var lbl_current_floor: Label = $CanvasLayer/LblCurrentFloor
@onready var lbl_objective: Label = $CanvasLayer/LblObjective
@onready var fade_overlay: ColorRect = $CanvasLayer/FadeOverlay
@onready var btn_toggle_ui: Button = $CanvasLayer/BtnToggleUI
@onready var btn_menu: Button = $CanvasLayer/BtnMenu
@onready var data_log_viewer: DataLogViewer = $CanvasLayer/DataLogViewer
@onready var victory_screen: VictoryScreen = $CanvasLayer/VictoryScreen
@onready var defeat_screen: DefeatScreen = $CanvasLayer/DefeatScreen
@onready var minimap: Minimap = $CanvasLayer/Minimap
@onready var pause_menu: PauseMenu = $CanvasLayer/PauseMenu
@onready var main_menu: MainMenu = $CanvasLayer/MainMenu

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
@onready var btn_full_loadout: Button = $CanvasLayer/ControlPanel/VBox/HBoxCheat/BtnFullLoadout
@onready var lbl_status: Label = $CanvasLayer/ControlPanel/VBox/LblStatus
@onready var lbl_peers: Label = $CanvasLayer/ControlPanel/VBox/LblPeers
@onready var log_console: RichTextLabel = $CanvasLayer/ControlPanel/VBox/LogConsole

var current_floor: int = 1
var dungeon_seed: int = 12345
var _room_grid: Dictionary = {} # { Vector2i: RoomBase }
var _active_combat_room: RoomBase = null
var _is_boss_battle_active: bool = false
var _active_rift_device: RiftDevice = null
var _active_enemies_count: int = 0
var _total_kills: int = 0
var _local_player: CharacterBody2D = null
var _enemy_uid: int = 0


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
	btn_full_loadout.pressed.connect(_on_btn_full_loadout_pressed)
	btn_toggle_ui.pressed.connect(_on_btn_toggle_ui_pressed)
	btn_menu.pressed.connect(func(): pause_menu.toggle_menu())
	# Ẩn mặc định bảng debug và nút bật/tắt khỏi gameplay (dùng F1 để mở khi test)
	control_panel.visible = false
	btn_toggle_ui.visible = false
	btn_toggle_ui.text = "Hiện Bảng Điều Khiển (F1)"

	pause_menu.retry_requested.connect(_on_retry_run)
	pause_menu.return_to_menu_requested.connect(_on_return_to_menu)
	main_menu.start_embedded_game.connect(_on_start_from_menu)

	# Kết nối NetworkManager
	NetworkManager.connection_state_changed.connect(_on_connection_state_changed)
	NetworkManager.peer_list_updated.connect(_on_peer_list_updated)
	NetworkManager.peer_left.connect(_on_peer_left)
	NetworkManager.game_snapshot_received.connect(_on_game_snapshot_received)
	NetworkManager.host_migration_started.connect(_on_host_migration_started)
	NetworkManager.host_migrated.connect(_on_host_migrated)
	NetworkManager.combat_teleport_requested.connect(_on_combat_teleport_requested)
	NetworkManager.error_occurred.connect(_on_network_error)

	# Kết nối Victory & Defeat Screens
	victory_screen.return_to_menu_requested.connect(_on_return_to_menu)
	victory_screen.retry_requested.connect(_on_retry_run)
	defeat_screen.return_to_menu_requested.connect(_on_return_to_menu)
	defeat_screen.retry_requested.connect(_on_retry_run)

	# Đồng bộ Seed theo Host / Snapshot
	randomize()
	var initial_floor: int = 1
	if NetworkManager.is_host or NetworkManager.connection_state == NetworkManager.ConnectionState.DISCONNECTED:
		dungeon_seed = randi() % 100000
		NetworkManager.update_game_snapshot({
			"current_floor": 1,
			"dungeon_seed": dungeon_seed,
			"rooms_state": {},
			"rift_unlocked": false,
			"rift_sealed": false
		}, false)
	else:
		var snap: Dictionary = NetworkManager.cached_game_snapshot
		var snap_seed: int = int(snap.get("dungeon_seed", 0))
		if snap_seed != 0:
			dungeon_seed = snap_seed
			initial_floor = int(snap.get("current_floor", 1))
		else:
			dungeon_seed = randi() % 100000

	# Khởi tạo Tầng
	_build_floor(initial_floor, dungeon_seed)
	if not NetworkManager.is_host:
		_apply_snapshot_states(NetworkManager.cached_game_snapshot)
	if minimap:
		minimap.setup(rooms_container, players_container, enemies_container)

	if NetworkManager.is_game_in_progress:
		main_menu.visible = false
		_on_start_from_menu()
	else:
		players_container.process_mode = Node.PROCESS_MODE_DISABLED
		enemies_container.process_mode = Node.PROCESS_MODE_DISABLED
		main_menu.open_menu()
	_log("[M3 KHỞI CHẠY] Đã sinh Dungeon bán ngẫu nhiên (5-7 phòng/tầng). Seed: %d" % dungeon_seed)


func _on_start_from_menu() -> void:
	players_container.process_mode = Node.PROCESS_MODE_INHERIT
	enemies_container.process_mode = Node.PROCESS_MODE_INHERIT
	if NetworkManager.is_host:
		if not NetworkManager.is_solo_mode:
			var scene_path: String = get_tree().current_scene.scene_file_path if get_tree().current_scene else ""
			NetworkManager.mark_game_in_progress(scene_path)
		NetworkManager.update_game_snapshot({
			"current_floor": current_floor,
			"dungeon_seed": dungeon_seed
		}, false)
	_prune_stale_players(NetworkManager.peers)
	for id in NetworkManager.peers.keys():
		_spawn_player(id)
	_spawn_player(NetworkManager.local_peer_id)
	if NetworkManager.connection_state == NetworkManager.ConnectionState.CONNECTED_CLIENT and multiplayer.multiplayer_peer != null:
		rpc_id(1, "_rpc_request_late_join_sync")
	_update_all_player_cameras()
	_update_floor_bgm()
	_update_objective_text()


func _update_floor_bgm() -> void:
	if main_menu and main_menu.visible:
		AudioManager.play_bgm("menu")
	elif _is_boss_battle_active:
		AudioManager.play_bgm("boss_battle")
	else:
		match current_floor:
			1:
				AudioManager.play_bgm("floor_1")
			2:
				AudioManager.play_bgm("floor_2")
			3:
				AudioManager.play_bgm("floor_3")
			_:
				AudioManager.play_bgm("dungeon")


func _update_objective_text() -> void:
	if not lbl_objective:
		return
	match current_floor:
		1:
			lbl_objective.text = "Mục tiêu: Dọn sạch phòng chiến đấu, tìm Data Log #01 & Thang máy xuống Tầng 2"
		2:
			lbl_objective.text = "Mục tiêu: Giải mã Data Log #02 & tìm Thang máy xuống Khu Lõi (Tầng 3)"
		3:
			if _active_rift_device and _active_rift_device.current_state == RiftDevice.State.SEALED:
				lbl_objective.text = "Mục tiêu: Đã phong ấn Rift thành công!"
			elif _active_rift_device and _active_rift_device.current_state == RiftDevice.State.UNLOCKED:
				lbl_objective.text = "Mục tiêu: Tiến vào thiết bị Rift và nhấn [E] để phong ấn!"
			else:
				lbl_objective.text = "Mục tiêu: Hạ gục Guardian Khu Lõi để mở khóa Thiết bị Rift"


func _play_floor_fade() -> void:
	if not fade_overlay:
		return
	fade_overlay.color = Color(0, 0, 0, 0.9)
	var tw := create_tween()
	tw.tween_property(fade_overlay, "color:a", 0.0, 0.4)


# ==============================================================================
# 1. XÂY DỰNG DUNGEON BÁN NGẪU NHIÊN 5-7 PHÒNG & CHUYỂN TẦNG
# ==============================================================================

func transition_to_floor(target_floor_num: int) -> void:
	if not NetworkManager.is_host:
		return
	NetworkManager.update_game_snapshot({
		"current_floor": target_floor_num,
		"dungeon_seed": dungeon_seed,
		"rooms_state": {},
		"rift_unlocked": false,
		"rift_sealed": false
	}, false)
	if NetworkManager.connection_state != NetworkManager.ConnectionState.DISCONNECTED and multiplayer.multiplayer_peer != null:
		rpc("_rpc_sync_floor_layout", target_floor_num, dungeon_seed)
	else:
		_rpc_sync_floor_layout(target_floor_num, dungeon_seed)


@rpc("authority", "call_local", "reliable")
func _rpc_sync_floor_layout(floor_num: int, seed_val: int) -> void:
	dungeon_seed = seed_val
	_build_floor(floor_num, seed_val)
	_play_floor_fade()
	_update_floor_bgm()
	_update_objective_text()
	_log("Đã chuyển sang Tầng %d (Seed: %d)!" % [floor_num, seed_val])


func _build_floor(floor_num: int, seed_val: int) -> void:
	current_floor = clampi(floor_num, 1, 3)

	# Dọn dẹp tầng cũ
	_clear_all_enemies()
	for child in rooms_container.get_children():
		child.queue_free()
	_room_grid.clear()
	_active_combat_room = null
	_is_boss_battle_active = false
	_active_rift_device = null

	# Sinh layout bán ngẫu nhiên 5-7 phòng
	var descriptors: Array[Dictionary] = DungeonGenerator.generate_floor_layout(current_floor, seed_val)
	_build_station_backdrop(descriptors, current_floor)

	for desc in descriptors:
		var r_type: int = int(desc["room_type"])
		var room: RoomBase = _instantiate_room_for_type(r_type)
		room.grid_pos = desc["grid_pos"]
		room.position = desc["world_pos"]
		room.room_type = r_type
		room.room_id = &"f%d_%d_%d" % [current_floor, room.grid_pos.x, room.grid_pos.y]
		room.name = String(room.room_id)
		rooms_container.add_child(room)

		room.configure_doors(desc["connections"])
		room.apply_floor_theme(current_floor)
		_room_grid[room.grid_pos] = room

		# Kết nối cửa liên phòng theo lưới
		room.door_traversed.connect(func(dir: int, player: Node2D):
			_on_room_door_traversed(room, dir, player)
		)

		# Kết nối Encounter: CombatRoom tự điều phối Encounter (tránh spawn trùng),
		# còn phòng RoomBase thường vẫn giữ luồng dự phòng.
		if room is CombatRoom:
			var combat_room: CombatRoom = room as CombatRoom
			combat_room.room_state_changed.connect(func(_old_s: int, new_s: int):
				if new_s == RoomBase.RoomState.COMBAT:
					_active_combat_room = combat_room
					if combat_room.room_type == RoomBase.RoomType.BOSS:
						_is_boss_battle_active = true
						_update_floor_bgm()
					if NetworkManager.is_host or NetworkManager.connection_state == NetworkManager.ConnectionState.DISCONNECTED:
						_sync_room_state_to_all(combat_room.room_id, RoomBase.RoomState.COMBAT)
					_log("Bắt đầu giao tranh (%s) trong phòng %s!" % [RoomBase.RoomType.keys()[combat_room.room_type], combat_room.room_id])
				elif new_s == RoomBase.RoomState.CLEARED and combat_room.room_type == RoomBase.RoomType.BOSS:
					_is_boss_battle_active = false
					_update_floor_bgm()
			)
			combat_room.combat_cleared.connect(func(result: Dictionary):
				_on_combat_room_cleared(combat_room, result)
			)
			combat_room.boss_defeated.connect(func():
				_on_boss_defeated_in_room(combat_room)
			)
		else:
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

		# Khởi tạo Trạm Shop (ShopStation) tại tâm phòng theo tầng và seed tất định
		if desc["has_shop_spot"]:
			var shop_node: Node = room.get_node_or_null("ShopStation")
			if shop_node == null:
				shop_node = SHOP_STATION_SCENE.instantiate()
				shop_node.name = "ShopStation"
				if shop_node is Node2D:
					(shop_node as Node2D).position = Vector2.ZERO
				room.add_child(shop_node)
			if shop_node != null and shop_node.has_method("setup"):
				var shop_seed: int = hash("%d|%s|shop" % [dungeon_seed, String(room.room_id)])
				shop_node.setup(current_floor, shop_seed)

	_update_floor_header(descriptors.size())
	_update_objective_text()
	if main_menu and not main_menu.visible:
		_update_floor_bgm()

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


func _build_station_backdrop(descriptors: Array[Dictionary], floor_num: int) -> void:
	if descriptors.is_empty():
		return
	var min_pos := Vector2(INF, INF)
	var max_pos := Vector2(-INF, -INF)
	for desc in descriptors:
		var wp: Vector2 = desc.get("world_pos", Vector2.ZERO)
		min_pos.x = minf(min_pos.x, wp.x)
		min_pos.y = minf(min_pos.y, wp.y)
		max_pos.x = maxf(max_pos.x, wp.x)
		max_pos.y = maxf(max_pos.y, wp.y)

	var pad_x: float = 1200.0
	var pad_y: float = 900.0
	var backdrop := Node2D.new()
	backdrop.name = "StationBackdrop"
	backdrop.z_index = -10
	rooms_container.add_child(backdrop)

	var deck := TextureRect.new()
	deck.position = Vector2(min_pos.x - pad_x, min_pos.y - pad_y)
	deck.size = Vector2((max_pos.x - min_pos.x) + pad_x * 2.0, (max_pos.y - min_pos.y) + pad_y * 2.0)
	deck.texture = WALL_PANEL_TEX
	deck.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	deck.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	deck.stretch_mode = TextureRect.STRETCH_TILE
	deck.mouse_filter = Control.MOUSE_FILTER_IGNORE
	match floor_num:
		1:
			deck.modulate = Color(0.12, 0.15, 0.20, 1.0)
		2:
			deck.modulate = Color(0.10, 0.16, 0.15, 1.0)
		_:
			deck.modulate = Color(0.16, 0.10, 0.15, 1.0)
	backdrop.add_child(deck)


func _instantiate_room_for_type(r_type: int) -> RoomBase:
	match r_type:
		RoomBase.RoomType.COMBAT:
			return COMBAT_ROOM_SCENE.instantiate() as RoomBase
		RoomBase.RoomType.ELITE:
			return ELITE_ROOM_SCENE.instantiate() as RoomBase
		RoomBase.RoomType.SHOP:
			return SHOP_ROOM_SCENE.instantiate() as RoomBase
		RoomBase.RoomType.BOSS:
			return BOSS_ROOM_SCENE.instantiate() as RoomBase
		_:
			return ROOM_BASE_SCENE.instantiate() as RoomBase


func _on_combat_room_cleared(room: CombatRoom, result: Dictionary) -> void:
	_total_kills += int(result.get("enemies_killed", 0))
	if _active_combat_room == room:
		_active_combat_room = null
	if NetworkManager.is_host or NetworkManager.connection_state == NetworkManager.ConnectionState.DISCONNECTED:
		_sync_room_state_to_all(room.room_id, RoomBase.RoomState.CLEARED)
	_log("Phòng %s đã được dọn sạch! (%d quái bị hạ)" % [room.room_id, int(result.get("enemies_killed", 0))])
	if room.room_type == RoomBase.RoomType.BOSS:
		_is_boss_battle_active = false
		_update_floor_bgm()
		_unlock_active_rift_device()


func _on_boss_defeated_in_room(_room: CombatRoom) -> void:
	_is_boss_battle_active = false
	_update_floor_bgm()
	_unlock_active_rift_device()


func _unlock_active_rift_device() -> void:
	if _active_rift_device == null:
		return
	if _active_rift_device.current_state != RiftDevice.State.LOCKED:
		return
	if NetworkManager.is_host or NetworkManager.connection_state == NetworkManager.ConnectionState.DISCONNECTED:
		_active_rift_device.unlock_device()
		NetworkManager.update_game_snapshot({"rift_unlocked": true})
	_update_objective_text()
	_log("BOSS ĐÃ BỊ HẠ! Thiết bị phong ấn Rift đã mở khóa!")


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


func _on_room_door_traversed(_from_room: RoomBase, _dir: int, _player: Node2D) -> void:
	# Cho phép người chơi đi bộ trực tiếp qua cổng và hành lang nối giữa các phòng (không dịch chuyển tức thời).
	pass


# ==============================================================================
# 2. ENCOUNTER QUÁI THƯỜNG, ELITE & GUARDIAN/BOSS
# ==============================================================================

func _spawn_room_enemies(floor_idx: int, room: RoomBase) -> void:
	if not NetworkManager.is_host:
		return

	_active_combat_room = room
	if room.room_type == RoomBase.RoomType.BOSS:
		_is_boss_battle_active = true
		_update_floor_bgm()
	room.on_encounter_started()
	_clear_all_enemies()

	var markers: Array = room.enemy_spawns.get_children()
	var spawn_payload: Array = []

	if room.room_type == RoomBase.RoomType.BOSS:
		# Phòng Boss Tầng 3: Rift Guardian (mặc định tại RiftDevice / tâm phòng) + Guard Drones
		var boss_pos: Vector2 = _active_rift_device.global_position if (_active_rift_device != null and is_instance_valid(_active_rift_device)) else room.global_position
		spawn_payload.append({"id": _next_enemy_id(), "type": "boss", "pos": boss_pos})
		spawn_payload.append({"id": _next_enemy_id(), "type": "ranger", "pos": markers[1].global_position})
		spawn_payload.append({"id": _next_enemy_id(), "type": "elite_melee", "pos": markers[2].global_position})
	elif room.room_type == RoomBase.RoomType.ELITE:
		# Phòng Elite
		spawn_payload.append({"id": _next_enemy_id(), "type": "elite", "pos": markers[0].global_position})
		spawn_payload.append({"id": _next_enemy_id(), "type": "elite_melee", "pos": markers[1].global_position})
	else:
		# Phòng Combat thường theo tầng
		spawn_payload.append({"id": _next_enemy_id(), "type": "melee", "pos": markers[0].global_position})
		if floor_idx >= 2:
			spawn_payload.append({"id": _next_enemy_id(), "type": "ranger", "pos": markers[1].global_position})
		else:
			spawn_payload.append({"id": _next_enemy_id(), "type": "melee", "pos": markers[1].global_position})

	_active_enemies_count = spawn_payload.size()
	if NetworkManager.connection_state != NetworkManager.ConnectionState.DISCONNECTED and multiplayer.multiplayer_peer != null:
		rpc("_rpc_spawn_enemies", spawn_payload)
	else:
		_rpc_spawn_enemies(spawn_payload)

	_sync_room_state_to_all(room.room_id, RoomBase.RoomState.COMBAT)
	_log("Bắt đầu giao tranh (%s): %d kẻ địch xuất hiện!" % [RoomBase.RoomType.keys()[room.room_type], _active_enemies_count])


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
		if item.has("guard_owner"):
			enemy.set_meta("guard_owner", item["guard_owner"])
			enemy.set_meta("boss_guard", true)
		enemy.global_position = item.get("pos", Vector2.ZERO)
		enemies_container.add_child(enemy)
		if NetworkManager.is_host or NetworkManager.connection_state == NetworkManager.ConnectionState.DISCONNECTED:
			var dmg: Damageable = enemy.get_node_or_null("Damageable")
			if dmg and _active_combat_room:
				var combat_room: RoomBase = _active_combat_room
				dmg.died.connect(func(_info): _on_enemy_killed(combat_room))
	for item in spawn_payload:
		if item.has("guard_owner"):
			var owner := enemies_container.get_node_or_null(NodePath(item["guard_owner"])) as GuardianBoss
			var guard := enemies_container.get_node_or_null(NodePath(item["id"]))
			if owner and guard:
				owner.register_restored_guard(guard)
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
	_total_kills += 1
	_active_enemies_count -= 1
	if _active_enemies_count <= 0:
		_log("Phòng %s đã được dọn sạch!" % room.room_id)
		room.on_encounter_cleared()
		_sync_room_state_to_all(room.room_id, RoomBase.RoomState.CLEARED)
		_active_combat_room = null

		if room.room_type == RoomBase.RoomType.BOSS:
			_is_boss_battle_active = false
			_update_floor_bgm()
		if room.room_type == RoomBase.RoomType.BOSS and _active_rift_device:
			_active_rift_device.unlock_device()
			NetworkManager.update_game_snapshot({"rift_unlocked": true})
			_update_objective_text()
			_log("BOSS ĐÃ BỊ HẠ! Thiết bị phong ấn Rift đã mở khóa!")


func _sync_room_state_to_all(target_room_id: StringName, new_state: int) -> void:
	if not NetworkManager.is_host and NetworkManager.connection_state != NetworkManager.ConnectionState.DISCONNECTED:
		return
	var rooms_state: Dictionary = NetworkManager.cached_game_snapshot.get("rooms_state", {}).duplicate()
	rooms_state[String(target_room_id)] = new_state
	NetworkManager.update_game_snapshot({"rooms_state": rooms_state}, false)
	if NetworkManager.connection_state != NetworkManager.ConnectionState.DISCONNECTED and multiplayer.multiplayer_peer != null:
		rpc("_rpc_sync_room_state", target_room_id, new_state)
	else:
		_rpc_sync_room_state(target_room_id, new_state)


@rpc("authority", "call_local", "reliable")
func _rpc_sync_room_state(target_room_id: StringName, new_state: int) -> void:
	for room in _room_grid.values():
		if room is RoomBase and room.room_id == target_room_id:
			room.apply_synced_state(new_state)
			break


func _clear_all_enemies() -> void:
	for child in enemies_container.get_children():
		child.queue_free()
	for room in _room_grid.values():
		if room is CombatRoom:
			(room as CombatRoom).clear_room_enemies()
	_active_enemies_count = 0


# ==============================================================================
# 3. DATA LOGS, ĐÓNG RIFT, VICTORY & DEFEAT / RETRY
# ==============================================================================

func _on_data_log_triggered(log_id: String, title: String, content: String) -> void:
	_update_floor_header(_room_grid.size())
	_log("[DATA LOG ĐÃ MỞ] %s (Đã lưu vào Lore Codex)" % title)
	data_log_viewer.open_log(title, content)


func _on_rift_sealed() -> void:
	if NetworkManager.is_host:
		NetworkManager.update_game_snapshot({"rift_sealed": true})
	_update_objective_text()
	_log("[VICTORY] Vết nứt Rift đã được phong ấn hoàn toàn!")
	victory_screen.show_victory({
		"floors": 3,
		"kills": _total_kills
	})


func _on_player_died(_hit_info: Dictionary) -> void:
	_check_all_players_dead()


func _check_all_players_dead() -> void:
	if not NetworkManager.is_host and NetworkManager.connection_state != NetworkManager.ConnectionState.DISCONNECTED:
		return
	var any_alive: bool = false
	var active_count: int = 0
	for p in players_container.get_children():
		if p is CharacterBody2D and is_instance_valid(p) and not p.is_queued_for_deletion():
			active_count += 1
			var dmg: Damageable = p.get_node_or_null("Damageable")
			if dmg and not dmg.is_dead:
				any_alive = true
				break

	if not any_alive and active_count > 0:
		_trigger_defeat()


func _trigger_defeat() -> void:
	if not NetworkManager.is_host and NetworkManager.connection_state != NetworkManager.ConnectionState.DISCONNECTED:
		return
	var logs_count: int = LoreManager.get_unlocked_count()
	if NetworkManager.connection_state != NetworkManager.ConnectionState.DISCONNECTED and multiplayer.multiplayer_peer != null:
		rpc("_rpc_sync_defeat", current_floor, logs_count)
	else:
		_rpc_sync_defeat(current_floor, logs_count)


@rpc("authority", "call_local", "reliable")
func _rpc_sync_defeat(floor_reached: int, logs_count: int) -> void:
	_log("[DEFEAT] Toàn bộ đội thám hiểm đã tử trận!")
	defeat_screen.show_defeat({
		"floor": floor_reached,
		"logs": logs_count
	})


func _on_retry_run() -> void:
	if NetworkManager.is_host or NetworkManager.connection_state == NetworkManager.ConnectionState.DISCONNECTED:
		var new_seed: int = randi() % 100000
		if NetworkManager.connection_state != NetworkManager.ConnectionState.DISCONNECTED and multiplayer.multiplayer_peer != null:
			rpc("_rpc_retry_run", new_seed)
		else:
			_rpc_retry_run(new_seed)
	else:
		_log("Chờ Host khởi động lại lượt chơi...")


@rpc("authority", "call_local", "reliable")
func _rpc_retry_run(new_seed: int) -> void:
	victory_screen.visible = false
	defeat_screen.visible = false
	_total_kills = 0
	for p in players_container.get_children():
		if p.has_method("reset_run_state"):
			p.reset_run_state()
		if p.has_method("revive"):
			p.revive()
	dungeon_seed = new_seed
	if NetworkManager.is_host:
		NetworkManager.update_game_snapshot({
			"current_floor": 1,
			"dungeon_seed": new_seed,
			"rooms_state": {},
			"rift_unlocked": false,
			"rift_sealed": false
		}, false)
	_build_floor(1, new_seed)
	_log("[RETRY] Bắt đầu lượt thám hiểm mới! Seed: %d" % new_seed)


func _on_return_to_menu() -> void:
	NetworkManager.disconnect_game()
	victory_screen.visible = false
	defeat_screen.visible = false
	pause_menu.close_menu()
	_clear_all_enemies()
	for child in players_container.get_children():
		players_container.remove_child(child)
		child.queue_free()
	_local_player = null
	_bind_run_hud()
	players_container.process_mode = Node.PROCESS_MODE_DISABLED
	enemies_container.process_mode = Node.PROCESS_MODE_DISABLED
	_total_kills = 0
	dungeon_seed = randi() % 100000
	_build_floor(1, dungeon_seed)
	main_menu.open_menu()


# ==============================================================================
# 4. QUẢN LÝ NGƯỜI CHƠI & MẠNG
# ==============================================================================

func _bind_run_hud() -> void:
	var hud := get_node_or_null("RunHUD") as HUDMinimal
	if hud == null:
		hud = preload("res://scenes/ui/hud_minimal.tscn").instantiate() as HUDMinimal
		hud.name = "RunHUD"
		add_child(hud)
	hud.visible = (_local_player != null)
	hud.bind_player(_local_player as Player)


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

	if peer_id == NetworkManager.local_peer_id:
		_local_player = player_instance
		_bind_run_hud.call_deferred()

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
					_bind_run_hud()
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
	_log("[COMBAT TELEPORT] Kéo toàn bộ đội vào phòng %s!" % target_room_id)
	var spread: Array[Vector2] = [Vector2.ZERO, Vector2(0, -24), Vector2(0, 24), Vector2(-24, 0)]
	var offset_idx: int = 0
	for child in players_container.get_children():
		if child is CharacterBody2D:
			var off: Vector2 = spread[offset_idx % spread.size()]
			_move_player_to(child, spawn_pos + off)
			offset_idx += 1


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
	rpc_id(sender_id, "_rpc_apply_late_join_snapshot", NetworkManager.cached_game_snapshot)

	var live_payload: Array = []
	for child in enemies_container.get_children():
		if child is Node2D and is_instance_valid(child) and not child.is_queued_for_deletion():
			var dmg: Damageable = child.get_node_or_null("Damageable")
			if dmg and dmg.is_dead:
				continue
			if dmg == null:
				continue
			var item := {
				"id": String(child.name),
				"type": child.get_meta("enemy_type", "melee"),
				"pos": child.global_position
			}
			if child.has_meta("guard_owner"):
				item["guard_owner"] = child.get_meta("guard_owner")
			live_payload.append(item)
	if not live_payload.is_empty():
		rpc_id(sender_id, "_rpc_spawn_enemies", live_payload)

	var host_player: CharacterBody2D = _get_player(1)
	if host_player:
		rpc_id(sender_id, "_rpc_teleport_late_joiner", host_player.global_position + Vector2(32, 0))


@rpc("authority", "call_remote", "reliable")
func _rpc_apply_late_join_snapshot(snapshot: Dictionary) -> void:
	_on_game_snapshot_received(snapshot)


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


func _on_btn_clear_combat_pressed() -> void:
	if not NetworkManager.is_host:
		_log("Chỉ Host mới có quyền thực hiện thao tác này!")
		return
	if _active_combat_room:
		if _active_combat_room is CombatRoom:
			(_active_combat_room as CombatRoom).clear_room_enemies()
		_active_combat_room.on_encounter_cleared()
		_sync_room_state_to_all(_active_combat_room.room_id, RoomBase.RoomState.CLEARED)
		if _active_combat_room.room_type == RoomBase.RoomType.BOSS:
			_is_boss_battle_active = false
			_update_floor_bgm()
			_unlock_active_rift_device()
		_active_combat_room = null
	_sync_clear_enemies()
	_log("Đã dọn sạch quái trong phòng (Cheat)!")


func _on_btn_next_floor_pressed() -> void:
	if NetworkManager.is_host:
		var nxt = 1 if current_floor >= 3 else current_floor + 1
		transition_to_floor(nxt)
	else:
		_log("Chỉ Host mới có quyền thực hiện thao tác này!")


func _on_btn_unlock_rift_pressed() -> void:
	if not NetworkManager.is_host:
		_log("Chỉ Host mới có quyền thực hiện thao tác này!")
		return
	if _active_rift_device:
		_active_rift_device.unlock_device()
		NetworkManager.update_game_snapshot({"rift_unlocked": true})
		_update_objective_text()
		_log("Đã mở khóa thiết bị Rift (Cheat)!")


func _on_btn_sim_defeat_pressed() -> void:
	if not NetworkManager.is_host:
		_log("Chỉ Host mới có quyền thực hiện thao tác này!")
		return
	_trigger_defeat()


func _on_btn_full_loadout_pressed() -> void:
	if _local_player == null or not is_instance_valid(_local_player):
		_log("[CHEAT] Chưa có người chơi cục bộ (hãy vào game trước)!")
		return
	var wc: Variant = _local_player.get("weapon_controller")
	if wc == null or not wc.has_method("grant_all_weapons_and_modules"):
		_log("[CHEAT] Không tìm thấy WeaponController trên người chơi cục bộ!")
		return
	var res: Dictionary = wc.grant_all_weapons_and_modules()
	var w_added: int = int(res.get("weapons_added", 0))
	var m_added: int = int(res.get("modules_added", 0))
	var total_w: int = int(res.get("total_weapons", 0))
	var total_m: int = int(res.get("total_modules", 0))
	if w_added > 0 or m_added > 0:
		_log("[CHEAT] Đã mở khóa Full Súng (+%d, %d/4) & Full Module (+%d, %d/8). Nhấn 1-4 đổi súng, Tab gắn module!" % [w_added, total_w, m_added, total_m])
	else:
		_log("[CHEAT] Đã sở hữu đủ Full Súng (%d/4) & Full Module (%d/8)." % [total_w, total_m])


func _on_connection_state_changed(state: int) -> void:
	var state_name: String = NetworkManager.ConnectionState.keys()[state]
	lbl_status.text = "Trạng thái: %s | ID: %d | Host: %s" % [
		state_name,
		NetworkManager.local_peer_id,
		"CÓ" if NetworkManager.is_host else "KHÔNG"
	]
	if state == NetworkManager.ConnectionState.DISCONNECTED and not NetworkManager.is_solo_mode and main_menu and main_menu.visible:
		for child in players_container.get_children():
			players_container.remove_child(child)
			child.queue_free()
		_local_player = null
	_bind_run_hud()
	if state == NetworkManager.ConnectionState.CONNECTED_CLIENT and not (main_menu and main_menu.visible):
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

	lbl_peers.text = info
	if main_menu and main_menu.visible:
		return

	_prune_stale_players(peers)
	for id in peers.keys():
		_spawn_player(id)
	_update_all_player_cameras()


func _on_host_migration_started() -> void:
	_log("[HOST MIGRATION] Đang chuyển quyền Host...")


func _on_peer_left(peer_id: int) -> void:
	var leaving_player: CharacterBody2D = _get_player(peer_id)
	if leaving_player:
		leaving_player.queue_free()
		_log("[Mạng] Người chơi ID %d đã rời trận." % peer_id)
	call_deferred("_check_all_players_dead")


func _on_game_snapshot_received(snapshot: Dictionary) -> void:
	if NetworkManager.is_host:
		return
	var snap_seed: int = int(snapshot.get("dungeon_seed", 0))
	var snap_floor: int = int(snapshot.get("current_floor", 1))
	if snap_seed != 0 and (snap_seed != dungeon_seed or snap_floor != current_floor):
		dungeon_seed = snap_seed
		_build_floor(snap_floor, snap_seed)
		_log("[Đồng bộ] Đã cập nhật Dungeon Tầng %d (Seed: %d) từ Host." % [snap_floor, snap_seed])
	_apply_snapshot_states(snapshot)


func _apply_snapshot_states(snapshot: Dictionary) -> void:
	var rooms_state: Dictionary = snapshot.get("rooms_state", {})
	for room in _room_grid.values():
		if room is RoomBase:
			var r_key := String(room.room_id)
			if rooms_state.has(r_key):
				room.apply_synced_state(int(rooms_state[r_key]))
	if _active_rift_device:
		_active_rift_device.apply_synced_state(
			bool(snapshot.get("rift_unlocked", false)),
			bool(snapshot.get("rift_sealed", false))
		)


func _on_host_migrated(new_host_id: int, is_self_host: bool) -> void:
	_log("[HOST MIGRATION] %s" % ("Máy này đã thành Host mới!" if is_self_host else "Đã kết nối Host mới %d" % new_host_id))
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
		_apply_snapshot_states(NetworkManager.cached_game_snapshot)
	_update_all_player_cameras()


func _on_network_error(msg: String) -> void:
	_log("[LỖI] %s" % msg)


func _on_btn_toggle_ui_pressed() -> void:
	control_panel.visible = not control_panel.visible
	if btn_toggle_ui:
		btn_toggle_ui.text = "Hiện Bảng Điều Khiển (F1)" if not control_panel.visible else "Ẩn Bảng Điều Khiển (F1)"


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_F1:
			_on_btn_toggle_ui_pressed()
		elif event.keycode == KEY_ESCAPE:
			if _local_player != null and bool(_local_player.get("is_ui_open")):
				return
			if not main_menu.visible and not data_log_viewer.visible and not victory_screen.visible and not defeat_screen.visible:
				pause_menu.toggle_menu()
				get_viewport().set_input_as_handled()


func _log(msg: String) -> void:
	var time_str: String = Time.get_time_string_from_system()
	if log_console:
		log_console.append_text("[%s] %s\n" % [time_str, msg])
