class_name RoomBase
extends Node2D
## Lớp nền tảng của một phòng trong Dungeon (Người C).
## Quản lý trạng thái, cửa, vùng vào phòng, và cơ chế dịch chuyển Combat.

enum RoomState {
	UNVISITED,
	ENTERED,
	COMBAT,
	CLEARED
}

enum RoomType {
	SPAWN,
	COMBAT,
	ELITE,
	REWARD,
	SHOP,
	BOSS
}

signal player_entered(player: Node2D, room: RoomBase)
signal room_state_changed(old_state: int, new_state: int)
signal door_traversed(direction: int, player: Node2D)
signal encounter_requested(room: RoomBase)

@export var room_id: StringName = &"room_1"
@export var room_type: RoomType = RoomType.COMBAT
@export var grid_pos: Vector2i = Vector2i.ZERO
@export var current_state: RoomState = RoomState.UNVISITED:
	set(val):
		if current_state != val:
			var old: RoomState = current_state
			current_state = val
			_on_state_changed(old, val)

const FLOOR_1_TEX: Texture2D = preload("res://assets/tilesets/floor_1.png")
const FLOOR_2_TEX: Texture2D = preload("res://assets/tilesets/floor_2.png")
const FLOOR_3_TEX: Texture2D = preload("res://assets/tilesets/floor_3.png")
const WALL_PANEL_TEX: Texture2D = preload("res://assets/tilesets/wall_panel.png")

@onready var doors_container: Node2D = $Doors
@onready var player_spawn: Marker2D = $SpawnPoints/PlayerSpawn
@onready var enemy_spawns: Node2D = $SpawnPoints/EnemySpawns
@onready var reward_spawns: Node2D = $SpawnPoints/RewardSpawns
@onready var room_area: Area2D = $RoomArea
@onready var state_label: Label = $DebugUI/StateLabel
@onready var floor_rect: ColorRect = $Floor
@onready var floor_texture: TextureRect = get_node_or_null("FloorTexture")
@onready var wall_visuals: Node2D = get_node_or_null("WallVisuals")
@onready var decorations: Node2D = get_node_or_null("Decorations")

var _outer_hull: Node2D = null
var _outer_hull_deck: TextureRect = null
var _corridors_container: Node2D = null
var _corridor_nodes: Dictionary = {}
var _corridor_colliders: Dictionary = {} # { int(Direction): Array[CollisionShape2D] }
var _corridor_floors: Array[TextureRect] = []
var _corridor_walls: Array[TextureRect] = []
var _corridor_strips: Array[ColorRect] = []
var _entry_teleport_pos: Vector2 = Vector2.ZERO
var _has_entry_teleport_pos: bool = false


func _ready() -> void:
	_build_outer_hull()
	_build_corridor_visuals()

	if room_area:
		room_area.body_entered.connect(_on_room_area_body_entered)

	# Kết nối signal từ toàn bộ cửa con trong phòng
	for child in doors_container.get_children():
		if child is Door:
			child.door_traversed.connect(_on_door_traversed)

	_update_ui()


func _make_tiled_rect(rect: Rect2, tex: Texture2D, tint: Color = Color.WHITE) -> TextureRect:
	var tr := TextureRect.new()
	tr.position = rect.position
	tr.size = rect.size
	tr.texture = tex
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tr.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	tr.stretch_mode = TextureRect.STRETCH_TILE
	tr.modulate = tint
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return tr


func _make_color_rect(rect: Rect2, color: Color) -> ColorRect:
	var cr := ColorRect.new()
	cr.position = rect.position
	cr.size = rect.size
	cr.color = color
	cr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return cr


func _build_outer_hull() -> void:
	_outer_hull = Node2D.new()
	_outer_hull.name = "OuterHull"
	_outer_hull.z_index = -5
	add_child(_outer_hull)

	_outer_hull_deck = _make_tiled_rect(Rect2(-704, -454, 1408, 908), WALL_PANEL_TEX, Color(0.24, 0.27, 0.34, 1.0))
	_outer_hull.add_child(_outer_hull_deck)

	var bevel := ReferenceRect.new()
	bevel.position = Vector2(-646, -366)
	bevel.size = Vector2(1292, 732)
	bevel.border_color = Color(0.02, 0.03, 0.05, 0.95)
	bevel.border_width = 6.0
	bevel.editor_only = false
	bevel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_outer_hull.add_child(bevel)


func _build_corridor_visuals() -> void:
	_corridors_container = Node2D.new()
	_corridors_container.name = "Corridors"
	_corridors_container.z_index = -1
	add_child(_corridors_container)

	var specs := {
		Door.Direction.EAST: {
			"name": "CorridorEast",
			"floor": Rect2(632, -64, 72, 128),
			"walls": [Rect2(632, -112, 72, 48), Rect2(632, 64, 72, 48)],
			"strips": [Rect2(636, -58, 66, 3), Rect2(636, 55, 66, 3)],
			"seam": Rect2(698, -56, 4, 112),
		},
		Door.Direction.WEST: {
			"name": "CorridorWest",
			"floor": Rect2(-704, -64, 72, 128),
			"walls": [Rect2(-704, -112, 72, 48), Rect2(-704, 64, 72, 48)],
			"strips": [Rect2(-702, -58, 66, 3), Rect2(-702, 55, 66, 3)],
			"seam": Rect2(-702, -56, 4, 112),
		},
		Door.Direction.SOUTH: {
			"name": "CorridorSouth",
			"floor": Rect2(-64, 352, 128, 102),
			"walls": [Rect2(-112, 352, 48, 102), Rect2(64, 352, 48, 102)],
			"strips": [Rect2(-58, 356, 3, 96), Rect2(55, 356, 3, 96)],
			"seam": Rect2(-56, 448, 112, 4),
		},
		Door.Direction.NORTH: {
			"name": "CorridorNorth",
			"floor": Rect2(-64, -454, 128, 102),
			"walls": [Rect2(-112, -454, 48, 102), Rect2(64, -454, 48, 102)],
			"strips": [Rect2(-58, -452, 3, 96), Rect2(55, -452, 3, 96)],
			"seam": Rect2(-56, -452, 112, 4),
		},
	}

	for dir in specs.keys():
		var cfg: Dictionary = specs[dir]
		var stub := Node2D.new()
		stub.name = cfg["name"]
		stub.visible = false
		_corridors_container.add_child(stub)

		var fl: TextureRect = _make_tiled_rect(cfg["floor"], FLOOR_1_TEX, Color(0.84, 0.87, 0.92, 1.0))
		stub.add_child(fl)
		_corridor_floors.append(fl)

		var wall_body := StaticBody2D.new()
		wall_body.name = "CorridorWalls"
		wall_body.collision_layer = 1
		wall_body.collision_mask = 0
		stub.add_child(wall_body)
		var shapes: Array[CollisionShape2D] = []

		for w_rect in cfg["walls"]:
			var wl: TextureRect = _make_tiled_rect(w_rect, WALL_PANEL_TEX)
			stub.add_child(wl)
			_corridor_walls.append(wl)

			var col := CollisionShape2D.new()
			var rect_shape := RectangleShape2D.new()
			rect_shape.size = w_rect.size
			col.shape = rect_shape
			col.position = w_rect.position + w_rect.size * 0.5
			col.disabled = true
			wall_body.add_child(col)
			shapes.append(col)
		_corridor_colliders[dir] = shapes

		for s_rect in cfg["strips"]:
			var st: ColorRect = _make_color_rect(s_rect, Color(0.0, 0.72, 0.95, 0.7))
			stub.add_child(st)
			_corridor_strips.append(st)

		var seam: ColorRect = _make_color_rect(cfg["seam"], Color(0.08, 0.11, 0.16, 0.75))
		stub.add_child(seam)
		_corridor_nodes[dir] = stub


func configure_doors(connected_dirs: Array) -> void:
	for child in doors_container.get_children():
		if child is Door:
			child.set_connected(child.direction in connected_dirs)
	for dir in _corridor_nodes.keys():
		var is_conn: bool = (dir in connected_dirs)
		var stub: Node2D = _corridor_nodes[dir]
		if stub:
			stub.visible = is_conn
		for col in _corridor_colliders.get(dir, []):
			if col is CollisionShape2D:
				col.set_deferred("disabled", not is_conn)


func get_door(dir: int) -> Door:
	for child in doors_container.get_children():
		if child is Door and child.direction == dir:
			return child
	return null


func get_entry_spawn_position(entering_body: Node2D = null) -> Vector2:
	if doors_container:
		var candidate_doors: Array[Door] = []
		for child in doors_container.get_children():
			if child is Door and child.is_connected_door:
				candidate_doors.append(child)
		if candidate_doors.is_empty():
			for child in doors_container.get_children():
				if child is Door:
					candidate_doors.append(child)

		var chosen_door: Door = null
		if entering_body != null and not candidate_doors.is_empty():
			var best_dist: float = INF
			for door in candidate_doors:
				var d: float = door.global_position.distance_squared_to(entering_body.global_position)
				if d < best_dist:
					best_dist = d
					chosen_door = door
		elif not candidate_doors.is_empty():
			chosen_door = candidate_doors[0]

		if chosen_door != null:
			var inward_offset := Vector2.ZERO
			match chosen_door.direction:
				Door.Direction.NORTH:
					inward_offset = Vector2(0, 96)
				Door.Direction.SOUTH:
					inward_offset = Vector2(0, -96)
				Door.Direction.WEST:
					inward_offset = Vector2(96, 0)
				Door.Direction.EAST:
					inward_offset = Vector2(-96, 0)
			return chosen_door.global_position + inward_offset

	return player_spawn.global_position if player_spawn else global_position


func apply_floor_theme(floor_num: int) -> void:
	if not floor_rect:
		return
	var floor_tex: Texture2D = FLOOR_1_TEX
	var accent := Color(0.0, 0.72, 0.95, 0.7)
	var wall_tint := Color(0.90, 0.95, 1.0, 1.0)
	var hull_tint := Color(0.22, 0.26, 0.34, 1.0)
	match floor_num:
		1:
			# Tầng 1: Xanh thép công nghiệp (Access Zone)
			floor_rect.color = Color(0.08, 0.10, 0.14, 1.0)
			floor_tex = FLOOR_1_TEX
			accent = Color(0.0, 0.72, 0.95, 0.7)
			wall_tint = Color(0.90, 0.95, 1.0, 1.0)
			hull_tint = Color(0.22, 0.26, 0.34, 1.0)
		2:
			# Tầng 2: Xanh lục phòng thí nghiệm (Research Sector)
			floor_rect.color = Color(0.06, 0.12, 0.11, 1.0)
			floor_tex = FLOOR_2_TEX
			accent = Color(1.0, 0.65, 0.1, 0.75)
			wall_tint = Color(0.86, 0.96, 0.92, 1.0)
			hull_tint = Color(0.18, 0.27, 0.25, 1.0)
		3:
			# Tầng 3: Tím đỏ khu lõi (Core Reactor)
			floor_rect.color = Color(0.13, 0.06, 0.12, 1.0)
			floor_tex = FLOOR_3_TEX
			accent = Color(0.95, 0.2, 0.45, 0.85)
			wall_tint = Color(1.0, 0.82, 0.90, 1.0)
			hull_tint = Color(0.28, 0.20, 0.26, 1.0)
	if floor_texture:
		floor_texture.texture = floor_tex
	if wall_visuals:
		wall_visuals.modulate = wall_tint
	if _outer_hull_deck:
		_outer_hull_deck.modulate = hull_tint
	for fl in _corridor_floors:
		fl.texture = floor_tex
	for wl in _corridor_walls:
		wl.modulate = wall_tint
	for st in _corridor_strips:
		st.color = accent
	if decorations:
		for child in decorations.get_children():
			if child is ColorRect:
				child.color = accent
			elif child is ReferenceRect:
				child.border_color = Color(accent.r, accent.g, accent.b, 0.45)


# ==============================================================================
# QUẢN LÝ TRẠNG THÁI & TÍN HIỆU
# ==============================================================================

func _on_state_changed(old_state: RoomState, new_state: RoomState) -> void:
	_update_ui()
	room_state_changed.emit(old_state, new_state)

	match new_state:
		RoomState.COMBAT:
			lock_all_doors()
		RoomState.CLEARED:
			unlock_all_doors()


func _update_ui() -> void:
	if state_label:
		state_label.text = "Phòng: %s | Loại: %s | Trạng thái: %s" % [
			room_id,
			RoomType.keys()[room_type],
			RoomState.keys()[current_state]
		]


# ==============================================================================
# ĐẦU NỐI VỚI B (ENCOUNTER) & A (REWARD)
# ==============================================================================

## B gọi hàm này khi đợt quái bắt đầu
func on_encounter_started() -> void:
	current_state = RoomState.COMBAT

	# KHI HOST KÍCH HOẠT COMBAT: Dịch chuyển toàn bộ người chơi vào ngay sau cửa phòng này
	if NetworkManager.is_host:
		var target_pos: Vector2 = _entry_teleport_pos if _has_entry_teleport_pos else get_entry_spawn_position(null)
		NetworkManager.trigger_combat_teleport(room_id, target_pos)


## B gọi hàm này khi toàn bộ quái hoặc Boss chết
func on_encounter_cleared() -> void:
	current_state = RoomState.CLEARED


## Áp dụng trạng thái đồng bộ từ Host (chỉ cập nhật hiển thị & cửa, không phát combat teleport lại)
func apply_synced_state(new_state: int) -> void:
	current_state = new_state as RoomState


func lock_all_doors() -> void:
	for child in doors_container.get_children():
		if child is Door:
			child.lock()


func unlock_all_doors() -> void:
	for child in doors_container.get_children():
		if child is Door:
			child.unlock()


# ==============================================================================
# SỰ KIỆN NỘI BỘ
# ==============================================================================

func _on_room_area_body_entered(body: Node2D) -> void:
	if not NetworkManager.is_host:
		return
	if body.is_in_group("player") or body is CharacterBody2D:
		if current_state == RoomState.UNVISITED:
			_entry_teleport_pos = get_entry_spawn_position(body)
			_has_entry_teleport_pos = true
			current_state = RoomState.ENTERED
			player_entered.emit(body, self)

			# Tự động kích hoạt combat nếu là phòng Combat/Boss
			if room_type in [RoomType.COMBAT, RoomType.ELITE, RoomType.BOSS]:
				encounter_requested.emit(self)


func _on_door_traversed(dir: int, player: Node2D) -> void:
	if current_state == RoomState.COMBAT:
		return # Không cho qua cửa khi đang đánh nhau
	door_traversed.emit(dir, player)


# ==============================================================================
# NÚT DEBUG GIẢ LẬP ĐỂ TEST ĐỘC LẬP M1
# ==============================================================================

func simulate_start_combat() -> void:
	on_encounter_started()


func simulate_clear_combat() -> void:
	on_encounter_cleared()
