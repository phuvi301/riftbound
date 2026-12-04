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

enum SpatialZone {
	DOORWAY,
	PERIMETER,
	CORNER,
	COVER_RING,
	COMBAT_CORE,
	FOCAL_POI
}

enum CoverArchetype {
	NONE,
	FOUR_PILLAR,
	TWIN_BARRICADE,
	CENTER_SPLIT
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

# Hằng số bản đồ ô 32x32 cho bộ tileset trạm Asterion
# Source 0: Floors/Decals (32x32), Source 1: Walls (32x32 - giữ nguyên cửa sổ 2x2), Source 2: DiagonalWalls cũ (96x96)
# Source 3: ImprovedWalls (32x32, 10x5), Source 4: ImprovedCorners (96x96, 8x2), Source 5: ImprovedTransitions (64x32, 4x1)
const SRC_FLOORS: int = 0
const SRC_WALLS: int = 1
const SRC_DIAGONAL_WALLS: int = 2
const SRC_IMPROVED_WALLS: int = 3
const SRC_IMPROVED_CORNERS: int = 4
const SRC_IMPROVED_TRANSITIONS: int = 5
const TILE_FORBIDDEN := Vector2i(7, 7)

const GRID_MIN_X: int = -14
const GRID_MAX_X: int = 13
const GRID_MIN_Y: int = -9
const GRID_MAX_Y: int = 8
const TOP_WALL_UPPER_Y: int = -9
const TOP_WALL_FACE_Y: int = -8
const BOTTOM_WALL_Y: int = 8
const FLOOR_MIN_X: int = -13
const FLOOR_MAX_X: int = 12
const FLOOR_MIN_Y: int = -7
const FLOOR_MAX_Y: int = 7
const DOOR_SPAN_CELLS: Array[int] = [-2, -1, 0, 1]

const FLOOR_BASE_TILES: Array[Vector2i] = [
	Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(0, 4)
]
const FLOOR_WORN_TILES: Array[Vector2i] = [
	Vector2i(2, 0), Vector2i(2, 1), Vector2i(0, 2), Vector2i(1, 2),
	Vector2i(0, 3), Vector2i(1, 3), Vector2i(1, 4), Vector2i(0, 5), Vector2i(0, 6)
]
const FLOOR_GRATE_TILES: Array[Vector2i] = [
	Vector2i(5, 0), Vector2i(6, 0), Vector2i(5, 2), Vector2i(4, 3), Vector2i(5, 3), Vector2i(1, 5)
]
const FLOOR_CONDUIT_PIPE_V_TILES: Array[Vector2i] = [Vector2i(3, 0), Vector2i(3, 1)]
const FLOOR_CONDUIT_PIPE_H_TILES: Array[Vector2i] = [Vector2i(4, 0), Vector2i(4, 1), Vector2i(4, 2)]
const FLOOR_RIFT_TILES: Array[Vector2i] = [
	Vector2i(7, 0), Vector2i(4, 4), Vector2i(5, 4), Vector2i(4, 5), Vector2i(5, 5)
]
const WALL_STEEL_RIFT_TILES: Array[Vector2i] = [
	Vector2i(0, 6), Vector2i(1, 6), Vector2i(2, 6), Vector2i(3, 6),
	Vector2i(4, 6), Vector2i(5, 6), Vector2i(3, 7), Vector2i(4, 7)
]
const DECAL_DEBRIS_TILES: Array[Vector2i] = [
	Vector2i(5, 6), Vector2i(6, 6), Vector2i(7, 6),
	Vector2i(3, 7), Vector2i(4, 7), Vector2i(5, 7), Vector2i(6, 7)
]
const HAZARD_TOP_TILES: Array[Vector2i] = [Vector2i(6, 5), Vector2i(7, 5)]
const HAZARD_BOTTOM_TILES: Array[Vector2i] = [
	Vector2i(5, 1), Vector2i(6, 1), Vector2i(6, 2), Vector2i(7, 2), Vector2i(6, 3)
]
const HAZARD_VERT_TILES: Array[Vector2i] = [Vector2i(7, 3), Vector2i(7, 4)]
const HAZARD_RIFT_TILES: Array[Vector2i] = [Vector2i(2, 6), Vector2i(3, 6)]

const WALL_TOP_BASE_TILES: Array[Vector2i] = [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0)]
const WALL_TOP_UPPER_TILES: Array[Vector2i] = [Vector2i(0, 0), Vector2i(1, 0)]
const WALL_TOP_LIGHT_TILE := Vector2i(3, 0)
const WALL_TOP_VENT_TILE := Vector2i(4, 0)
const WALL_TOP_SPARK_TILES: Array[Vector2i] = [Vector2i(5, 0), Vector2i(6, 0)]
const WALL_TOP_DAMAGED_TILES: Array[Vector2i] = [
	Vector2i(4, 3), Vector2i(5, 3), Vector2i(6, 3), Vector2i(7, 3)
]
const WALL_BROKEN_CONSOLE_TILE := Vector2i(7, 5)
const WALL_SIDE_WEST_TILE := Vector2i(0, 1)
const WALL_SIDE_EAST_TILE := Vector2i(1, 1)
const WALL_BOTTOM_FACE_TILES: Array[Vector2i] = [Vector2i(0, 0), Vector2i(1, 0)]

# Bộ tường & góc vát cải tiến (Source 3: 32x32, Source 4: 96x96, Source 5: 64x32)
# Row 0 (Source 3): Tường ngang Bọc Trên có viền đỉnh sáng (y = -9)
const IMP_WALL_TOP_CLEAN := Vector2i(0, 0)
const IMP_WALL_TOP_SCRATCHED := Vector2i(1, 0)
const IMP_WALL_TOP_VENT := Vector2i(2, 0)
const IMP_WALL_TOP_CYAN := Vector2i(3, 0)
const IMP_WALL_TOP_CRACKED := Vector2i(4, 0)
const IMP_WALL_TOP_DENTED := Vector2i(5, 0)
const IMP_WALL_TOP_RIFT := Vector2i(6, 0)
const IMP_WALL_TOP_BURNT := Vector2i(7, 0)

# Row 1 (Source 3): Tường ngang Bọc Dưới không viền đỉnh (North hạ y = -8 & South y = 8)
const IMP_WALL_BOT_DARK := Vector2i(0, 1)
const IMP_WALL_BOT_BOLTED := Vector2i(1, 1)
const IMP_WALL_BOT_HAZARD := Vector2i(2, 1)
const IMP_WALL_BOT_PIPES := Vector2i(3, 1)
const IMP_WALL_BOT_RUST := Vector2i(4, 1)
const IMP_WALL_BOT_FRACTURE := Vector2i(5, 1)
const IMP_WALL_BOT_RIFT := Vector2i(6, 1)
const IMP_WALL_BOT_GRATE := Vector2i(7, 1)

# Row 2 (Source 3): Tường dọc Dẹp 12px sát mép trái (West nguyên, East lật FLIP_H)
const IMP_WALL_SIDE_CLEAN := Vector2i(0, 2)
const IMP_WALL_SIDE_RIVET := Vector2i(1, 2)
const IMP_WALL_SIDE_CABLES := Vector2i(2, 2)
const IMP_WALL_SIDE_VENT := Vector2i(3, 2)
const IMP_WALL_SIDE_RUST := Vector2i(4, 2)
const IMP_WALL_SIDE_FRACTURE := Vector2i(5, 2)
const IMP_WALL_SIDE_RIFT := Vector2i(6, 2)
const IMP_WALL_SIDE_DOORFRAME := Vector2i(7, 2)

# Row 3 & Row 4 (Source 3): Tấm sàn góc 1x1 và tam giác chêm vát 45°
const IMP_CORNER_PLATE_BSLASH: Array[Vector2i] = [Vector2i(0, 3), Vector2i(1, 3)]
const IMP_CORNER_PLATE_FSLASH: Array[Vector2i] = [Vector2i(2, 3), Vector2i(3, 3), Vector2i(4, 3)]
const IMP_CORNER_PLATE_HAZARD_CLEAN := Vector2i(6, 3)
const IMP_CORNER_PLATE_HAZARD_DEBRIS := Vector2i(7, 3)
const IMP_CORNER_PLATE_HAZARD_RIFT := Vector2i(8, 3)
const IMP_WEDGE_BL_RIFT := Vector2i(5, 3)
const IMP_WEDGE_BR_RIFT := Vector2i(9, 3)
const IMP_WEDGE_BL_CLEAN: Array[Vector2i] = [Vector2i(0, 4), Vector2i(1, 4)]
const IMP_WEDGE_BL_DAMAGED: Array[Vector2i] = [Vector2i(1, 4), Vector2i(2, 4), Vector2i(5, 4)]
const IMP_WEDGE_BR_CLEAN: Array[Vector2i] = [Vector2i(3, 4)]
const IMP_WEDGE_BR_DAMAGED: Array[Vector2i] = [Vector2i(3, 4), Vector2i(6, 4)]
const IMP_WEDGE_BR_RIFT_POOL: Array[Vector2i] = [
	Vector2i(9, 3), Vector2i(4, 4), Vector2i(7, 4), Vector2i(8, 4), Vector2i(9, 4)
]

# Source 4: Góc vát 45° cải tiến (96x96, 8x2) - Hàng 0: TL 0..3 / TR 4..7, Hàng 1: BL 0..3 / BR 4..7
const IMP_CORNER_ROW_TOP: int = 0
const IMP_CORNER_ROW_BOTTOM: int = 1
const DIAG_CELL_TOP_LEFT := Vector2i(-13, -8)
const DIAG_CELL_TOP_RIGHT := Vector2i(12, -8)
const DIAG_CELL_BOTTOM_LEFT := Vector2i(-13, 7)
const DIAG_CELL_BOTTOM_RIGHT := Vector2i(12, 7)

# Source 5: Tấm chuyển tiếp góc/ngưỡng 64x32 (texture_origin = (-16, 0) phủ 2x1 ô)
const IMP_TRANS_STEEL := Vector2i(0, 0)
const IMP_TRANS_RIFT := Vector2i(1, 0)
const IMP_TRANS_HAZARD := Vector2i(2, 0)
const IMP_TRANS_RIBBED := Vector2i(3, 0)

# Danh mục vật thể rắn (tĩnh + hoạt ảnh 4 frame) và clutter sàn không va chạm (solid = false)
const PROP_CATALOG: Dictionary = {
	&"crate_steel": {"path": "res://assets/sprites/props/crate_steel.png", "hframes": 1, "fps": 1.0, "radius": 20.0, "solid": true},
	&"crate_hazard": {"path": "res://assets/sprites/props/crate_hazard.png", "hframes": 1, "fps": 1.0, "radius": 20.0, "solid": true},
	&"crate_damaged": {"path": "res://assets/sprites/props/crate_damaged.png", "hframes": 1, "fps": 1.0, "radius": 20.0, "solid": true},
	&"crate_open": {"path": "res://assets/sprites/props/crate_open.png", "hframes": 1, "fps": 1.0, "radius": 20.0, "solid": true},
	&"barricade": {"path": "res://assets/sprites/props/barricade.png", "hframes": 1, "fps": 1.0, "radius": 34.0, "solid": true},
	&"pillar_bollard": {"path": "res://assets/sprites/props/pillar_bollard.png", "hframes": 1, "fps": 1.0, "radius": 16.0, "solid": true},
	&"barrel_cyan": {"path": "res://assets/sprites/props/barrel_cyan.png", "hframes": 1, "fps": 1.0, "radius": 16.0, "solid": true},
	&"barrel_orange": {"path": "res://assets/sprites/props/barrel_orange.png", "hframes": 1, "fps": 1.0, "radius": 16.0, "solid": true},
	&"barrel_rift": {"path": "res://assets/sprites/props/barrel_rift.png", "hframes": 1, "fps": 1.0, "radius": 16.0, "solid": true},
	&"vending_machine": {"path": "res://assets/sprites/props/vending_machine.png", "hframes": 1, "fps": 1.0, "radius": 24.0, "solid": true},
	&"desk_broken": {"path": "res://assets/sprites/props/desk_broken.png", "hframes": 1, "fps": 1.0, "radius": 30.0, "solid": true},
	&"crystal_rift": {"path": "res://assets/sprites/props/crystal_rift.png", "hframes": 1, "fps": 1.0, "radius": 22.0, "solid": true},
	&"lab_tube": {"path": "res://assets/sprites/props/lab_tube_sheet.png", "hframes": 4, "fps": 6.0, "radius": 24.0, "solid": true},
	&"server_rack": {"path": "res://assets/sprites/props/server_rack_sheet.png", "hframes": 4, "fps": 5.0, "radius": 22.0, "solid": true},
	&"computer_desk": {"path": "res://assets/sprites/props/computer_desk_sheet.png", "hframes": 4, "fps": 6.0, "radius": 32.0, "solid": true},
	&"spark_generator": {"path": "res://assets/sprites/props/spark_generator_sheet.png", "hframes": 4, "fps": 8.0, "radius": 24.0, "solid": true},
	&"alarm_beacon": {"path": "res://assets/sprites/props/alarm_beacon_sheet.png", "hframes": 4, "fps": 6.0, "radius": 14.0, "solid": false, "combat_alarm": true},
	&"cable_coil": {"path": "res://assets/sprites/props/cable_coil.png", "hframes": 1, "fps": 1.0, "radius": 14.0, "solid": false},
	&"wire_spark_floor": {"path": "res://assets/sprites/props/wire_spark_floor.png", "hframes": 1, "fps": 1.0, "radius": 15.0, "solid": false},
	&"steel_plate_debris": {"path": "res://assets/sprites/props/steel_plate_debris.png", "hframes": 1, "fps": 1.0, "radius": 15.0, "solid": false},
	&"pipe_leak_cyan": {"path": "res://assets/sprites/props/pipe_leak_cyan.png", "hframes": 1, "fps": 1.0, "radius": 16.0, "solid": false},
	&"circuit_scrap": {"path": "res://assets/sprites/props/circuit_scrap.png", "hframes": 1, "fps": 1.0, "radius": 14.0, "solid": false},
	&"drone_wreck": {"path": "res://assets/sprites/props/drone_wreck.png", "hframes": 1, "fps": 1.0, "radius": 16.0, "solid": false},
	&"crystal_rift_small": {"path": "res://assets/sprites/props/crystal_rift_small.png", "hframes": 1, "fps": 1.0, "radius": 14.0, "solid": false},
	&"blast_crater": {"path": "res://assets/sprites/props/blast_crater.png", "hframes": 1, "fps": 1.0, "radius": 16.0, "solid": false},
	&"lab_debris": {"path": "res://assets/sprites/props/lab_debris.png", "hframes": 1, "fps": 1.0, "radius": 15.0, "solid": false},
	&"vent_leak_cyan": {"path": "res://assets/sprites/props/vent_leak_cyan.png", "hframes": 1, "fps": 1.0, "radius": 16.0, "solid": false},
}

const PROP_DOORWAY_CLEARANCE: float = 112.0
const PROP_POINT_CLEARANCE: float = 84.0
const PROP_OBSTACLE_CLEARANCE: float = 64.0
const COVER_CLUSTER_MIN_SPACING: float = 96.0 # >= 3 ô 32px

static var _prop_texture_cache: Dictionary = {}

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
@onready var floor_tile_layer: TileMapLayer = get_node_or_null("FloorTileLayer") as TileMapLayer
@onready var decal_tile_layer: TileMapLayer = get_node_or_null("DecalTileLayer") as TileMapLayer
@onready var wall_shadows: Node2D = get_node_or_null("WallShadows") as Node2D
@onready var wall_tile_layer: TileMapLayer = get_node_or_null("WallTileLayer") as TileMapLayer
@onready var top_corner_wall_layer: TileMapLayer = get_node_or_null("TopCornerWallLayer") as TileMapLayer
@onready var props_container: Node2D = get_node_or_null("Props") as Node2D
@onready var bottom_wall_layer: TileMapLayer = get_node_or_null("BottomWallLayer") as TileMapLayer
@onready var bottom_corner_wall_layer: TileMapLayer = get_node_or_null("BottomCornerWallLayer") as TileMapLayer

var _outer_hull: Node2D = null
var _outer_hull_deck: TextureRect = null
var _corridors_container: Node2D = null
var _corridor_nodes: Dictionary = {}
var _corridor_colliders: Dictionary = {} # { int(Direction): Array[CollisionShape2D] }
var _corridor_vwall_left_layer: TileMapLayer = null
var _corridor_vwall_right_layer: TileMapLayer = null
var _current_accent_color: Color = Color(0.0, 0.72, 0.95, 0.7)
var _entry_teleport_pos: Vector2 = Vector2.ZERO
var _has_entry_teleport_pos: bool = false
var _current_floor_num: int = 1
var _connected_dirs: Array[int] = []
var _doors_configured: bool = false
var _alarm_beacons: Array[StationProp] = []
var _active_cover_archetype: CoverArchetype = CoverArchetype.NONE
var last_layout_validation: Dictionary = {}


func _ready() -> void:
	_build_outer_hull()
	_build_corridor_visuals()
	_build_room_tiles()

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


func _make_shadow_polygon(points: PackedVector2Array, color: Color) -> Polygon2D:
	var poly := Polygon2D.new()
	poly.polygon = points
	poly.color = color
	return poly


func _build_outer_hull() -> void:
	_outer_hull = Node2D.new()
	_outer_hull.name = "OuterHull"
	_outer_hull.z_index = -5
	add_child(_outer_hull)

	# Khớp khít ROOM_SPACING (1024x704) để vỏ tàu hai phòng kề nhau nối phẳng tại ±512 / ±352 không đè nhau
	_outer_hull_deck = _make_tiled_rect(Rect2(-512, -352, 1024, 704), WALL_PANEL_TEX, Color(0.24, 0.27, 0.34, 1.0))
	_outer_hull.add_child(_outer_hull_deck)

	var bevel := ReferenceRect.new()
	bevel.position = Vector2(-454, -294)
	bevel.size = Vector2(908, 588)
	bevel.border_color = Color(0.02, 0.03, 0.05, 0.95)
	bevel.border_width = 6.0
	bevel.editor_only = false
	bevel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_outer_hull.add_child(bevel)


func _build_corridor_visuals() -> void:
	# Tạo 2 TileMapLayer dịch ngang ±20px cho tường dọc mỏng 12px hành lang Bắc/Nam (căn mép trong khít x = ±64)
	if wall_tile_layer != null:
		_corridor_vwall_left_layer = TileMapLayer.new()
		_corridor_vwall_left_layer.name = "CorridorVWallLeftLayer"
		_corridor_vwall_left_layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_corridor_vwall_left_layer.tile_set = wall_tile_layer.tile_set
		_corridor_vwall_left_layer.position = Vector2(20.0, 0.0)
		wall_tile_layer.add_sibling(_corridor_vwall_left_layer)

		_corridor_vwall_right_layer = TileMapLayer.new()
		_corridor_vwall_right_layer.name = "CorridorVWallRightLayer"
		_corridor_vwall_right_layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_corridor_vwall_right_layer.tile_set = wall_tile_layer.tile_set
		_corridor_vwall_right_layer.position = Vector2(-20.0, 0.0)
		wall_tile_layer.add_sibling(_corridor_vwall_right_layer)

	_corridors_container = Node2D.new()
	_corridors_container.name = "Corridors"
	add_child(_corridors_container)

	# Collider tường hành lang khớp pixel-to-pixel với gạch tileset mới và trung điểm ROOM_SPACING (x=±512, y=±352)
	var specs := {
		Door.Direction.EAST: {
			"name": "CorridorEast",
			"walls": [Rect2(448, -128, 64, 64), Rect2(448, 64, 64, 32)],
		},
		Door.Direction.WEST: {
			"name": "CorridorWest",
			"walls": [Rect2(-512, -128, 64, 64), Rect2(-512, 64, 64, 32)],
		},
		Door.Direction.SOUTH: {
			"name": "CorridorSouth",
			"walls": [Rect2(-76, 288, 12, 64), Rect2(64, 288, 12, 64)],
		},
		Door.Direction.NORTH: {
			"name": "CorridorNorth",
			"walls": [Rect2(-76, -352, 12, 64), Rect2(64, -352, 12, 64)],
		},
	}

	for dir in specs.keys():
		var cfg: Dictionary = specs[dir]
		var stub := Node2D.new()
		stub.name = cfg["name"]
		stub.visible = false
		_corridors_container.add_child(stub)

		var wall_body := StaticBody2D.new()
		wall_body.name = "CorridorWalls"
		wall_body.collision_layer = 1
		wall_body.collision_mask = 0
		stub.add_child(wall_body)
		var shapes: Array[CollisionShape2D] = []

		for w_rect in cfg["walls"]:
			var col := CollisionShape2D.new()
			var rect_shape := RectangleShape2D.new()
			rect_shape.size = w_rect.size
			col.shape = rect_shape
			col.position = w_rect.position + w_rect.size * 0.5
			col.disabled = true
			wall_body.add_child(col)
			shapes.append(col)
		_corridor_colliders[dir] = shapes
		_corridor_nodes[dir] = stub


func configure_doors(connected_dirs: Array) -> void:
	_doors_configured = true
	_connected_dirs.clear()
	for d in connected_dirs:
		_connected_dirs.append(int(d))
	for child in doors_container.get_children():
		if child is Door:
			var door := child as Door
			var is_conn: bool = (door.direction in connected_dirs)
			door.set_connected(is_conn)
			_sync_door_wall_alignment(door, is_conn)
	for dir in _corridor_nodes.keys():
		var is_conn: bool = (dir in connected_dirs)
		var stub: Node2D = _corridor_nodes[dir]
		if stub:
			stub.visible = is_conn
		for col in _corridor_colliders.get(dir, []):
			if col is CollisionShape2D:
				col.set_deferred("disabled", not is_conn)
	_build_room_tiles()


func _sync_door_wall_alignment(door: Door, is_connected: bool) -> void:
	# Cửa không kết nối: ẩn sprite cửa kín (để lộ tường gạch liền mạch) và đẩy barrier 48px phẳng sau mặt trong tường
	if door.door_sprite != null:
		door.door_sprite.visible = is_connected
	match door.direction:
		Door.Direction.NORTH:
			door.position = Vector2(0.0, -256.0) if is_connected else Vector2(0.0, -248.0)
		Door.Direction.SOUTH:
			door.position = Vector2(0.0, 272.0) if is_connected else Vector2(0.0, 280.0)
		Door.Direction.WEST:
			door.position = Vector2(-442.0, 0.0) if is_connected else Vector2(-460.0, 0.0)
		Door.Direction.EAST:
			door.position = Vector2(442.0, 0.0) if is_connected else Vector2(460.0, 0.0)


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
	_current_floor_num = clampi(floor_num, 1, 3)
	if not floor_rect:
		return
	var floor_tex: Texture2D = FLOOR_1_TEX
	var accent := Color(0.0, 0.72, 0.95, 0.7)
	var wall_tint := Color(0.90, 0.95, 1.0, 1.0)
	var hull_tint := Color(0.22, 0.26, 0.34, 1.0)
	var tile_tint := Color.WHITE
	match _current_floor_num:
		1:
			# Tầng 1: Xanh thép công nghiệp (Access Zone)
			floor_rect.color = Color(0.08, 0.10, 0.14, 1.0)
			floor_tex = FLOOR_1_TEX
			accent = Color(0.0, 0.72, 0.95, 0.7)
			wall_tint = Color(0.90, 0.95, 1.0, 1.0)
			hull_tint = Color(0.22, 0.26, 0.34, 1.0)
			tile_tint = Color.WHITE
		2:
			# Tầng 2: Xanh lục phòng thí nghiệm (Research Sector)
			floor_rect.color = Color(0.06, 0.12, 0.11, 1.0)
			floor_tex = FLOOR_2_TEX
			accent = Color(1.0, 0.65, 0.1, 0.75)
			wall_tint = Color(0.86, 0.96, 0.92, 1.0)
			hull_tint = Color(0.18, 0.27, 0.25, 1.0)
			tile_tint = Color(0.93, 0.98, 0.95, 1.0)
		3:
			# Tầng 3: Tím đỏ khu lõi (Core Reactor)
			floor_rect.color = Color(0.13, 0.06, 0.12, 1.0)
			floor_tex = FLOOR_3_TEX
			accent = Color(0.95, 0.2, 0.45, 0.85)
			wall_tint = Color(1.0, 0.82, 0.90, 1.0)
			hull_tint = Color(0.28, 0.20, 0.26, 1.0)
			tile_tint = Color(1.0, 0.91, 0.95, 1.0)
	_current_accent_color = accent
	if floor_texture:
		floor_texture.texture = floor_tex
	if wall_visuals:
		wall_visuals.modulate = wall_tint
	if _outer_hull_deck:
		_outer_hull_deck.modulate = hull_tint
	if decorations:
		for child in decorations.get_children():
			if child is ColorRect:
				child.color = accent
			elif child is ReferenceRect:
				child.border_color = Color(accent.r, accent.g, accent.b, 0.45)
	for layer in [
		floor_tile_layer, decal_tile_layer, wall_tile_layer,
		_corridor_vwall_left_layer, _corridor_vwall_right_layer,
		top_corner_wall_layer, bottom_wall_layer, bottom_corner_wall_layer
	]:
		if layer != null:
			layer.modulate = tile_tint
	_build_room_tiles()


# ==============================================================================
# DỰNG LỚP TILESET TRẠM ASTERION (TẤT ĐỊNH THEO SEED PHÒNG)
# ==============================================================================

func _set_tile_safe(layer: TileMapLayer, cell: Vector2i, source_id: int, atlas_coords: Vector2i, alternative_tile: int = 0) -> void:
	if layer == null or atlas_coords == TILE_FORBIDDEN:
		return
	layer.set_cell(cell, source_id, atlas_coords, alternative_tile)


func _pick_tile(rng: RandomNumberGenerator, pool: Array[Vector2i]) -> Vector2i:
	return pool[rng.randi_range(0, pool.size() - 1)]


func _is_dir_connected(dir: int) -> bool:
	if _doors_configured:
		return dir in _connected_dirs
	var door: Door = get_door(dir)
	return door != null and door.is_connected_door


func _make_room_rng() -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	var key: String = "%s|%d,%d|%d|%d" % [
		String(room_id),
		grid_pos.x,
		grid_pos.y,
		_current_floor_num,
		int(room_type)
	]
	rng.seed = hash(key)
	return rng


func _stamp_2x2(layer: TileMapLayer, origin: Vector2i, source_id: int, atlas_origin: Vector2i, reserved: Dictionary) -> void:
	for dy in range(2):
		for dx in range(2):
			var cell := Vector2i(origin.x + dx, origin.y + dy)
			var atlas := Vector2i(atlas_origin.x + dx, atlas_origin.y + dy)
			_set_tile_safe(layer, cell, source_id, atlas)
			reserved[cell] = true


func _classify_cell_zone(cell: Vector2i, conn_n: bool, conn_s: bool, conn_w: bool, conn_e: bool) -> SpatialZone:
	# 1. ZONE_DOORWAY: vùng đệm 3 ô sâu quanh mỗi cửa đang kết nối
	if conn_n and cell.x in DOOR_SPAN_CELLS and cell.y >= FLOOR_MIN_Y and cell.y <= FLOOR_MIN_Y + 2:
		return SpatialZone.DOORWAY
	if conn_s and cell.x in DOOR_SPAN_CELLS and cell.y <= FLOOR_MAX_Y and cell.y >= FLOOR_MAX_Y - 2:
		return SpatialZone.DOORWAY
	if conn_w and cell.y in DOOR_SPAN_CELLS and cell.x >= FLOOR_MIN_X and cell.x <= FLOOR_MIN_X + 2:
		return SpatialZone.DOORWAY
	if conn_e and cell.y in DOOR_SPAN_CELLS and cell.x <= FLOOR_MAX_X and cell.x >= FLOOR_MAX_X - 2:
		return SpatialZone.DOORWAY

	# 2. ZONE_CORNER: 4 góc vát bát giác (vùng 3x3 trong lòng mỗi góc)
	var near_left: bool = cell.x <= FLOOR_MIN_X + 2
	var near_right: bool = cell.x >= FLOOR_MAX_X - 2
	var near_top: bool = cell.y <= FLOOR_MIN_Y + 2
	var near_bottom: bool = cell.y >= FLOOR_MAX_Y - 2
	if (near_left or near_right) and (near_top or near_bottom):
		return SpatialZone.CORNER

	# 3. ZONE_PERIMETER: sát tường 1 ô (trừ cửa & góc)
	if cell.x == FLOOR_MIN_X or cell.x == FLOOR_MAX_X or cell.y == FLOOR_MIN_Y or cell.y == FLOOR_MAX_Y:
		return SpatialZone.PERIMETER

	# 4. ZONE_FOCAL_POI: tâm phòng Spawn / Reward / Shop / Boss
	if room_type in [RoomType.SPAWN, RoomType.REWARD, RoomType.SHOP, RoomType.BOSS]:
		if cell.x >= -2 and cell.x <= 1 and cell.y >= -2 and cell.y <= 1:
			return SpatialZone.FOCAL_POI

	# 5. ZONE_COMBAT_CORE: tâm chiến đấu phòng Combat / Elite (>= 85% sàn tối sạch, <= 5% ô phát sáng)
	if cell.x >= -6 and cell.x <= 5 and cell.y >= -3 and cell.y <= 3:
		return SpatialZone.COMBAT_CORE

	# 6. ZONE_COVER_RING: vành đai che chắn chiến thuật (cách tường 2–4 ô)
	return SpatialZone.COVER_RING


func _stamp_grate_pad(origin: Vector2i, size: Vector2i, rng: RandomNumberGenerator, reserved: Dictionary) -> void:
	for dy in range(size.y):
		for dx in range(size.x):
			var c := Vector2i(origin.x + dx, origin.y + dy)
			if c.x < FLOOR_MIN_X or c.x > FLOOR_MAX_X or c.y < FLOOR_MIN_Y or c.y > FLOOR_MAX_Y:
				continue
			if reserved.has(c):
				continue
			_set_tile_safe(floor_tile_layer, c, SRC_FLOORS, _pick_tile(rng, FLOOR_GRATE_TILES))
			reserved[c] = true


func _stamp_conduit_line(start_cell: Vector2i, end_cell: Vector2i, rng: RandomNumberGenerator, reserved: Dictionary) -> void:
	var cur: Vector2i = start_cell
	var safety: int = 0
	while cur != end_cell and safety < 64:
		safety += 1
		if cur.x >= FLOOR_MIN_X and cur.x <= FLOOR_MAX_X and cur.y >= FLOOR_MIN_Y and cur.y <= FLOOR_MAX_Y:
			if not reserved.has(cur):
				var is_vert: bool = (cur.y != end_cell.y)
				var tile: Vector2i = _pick_tile(rng, FLOOR_CONDUIT_PIPE_V_TILES) if is_vert else _pick_tile(rng, FLOOR_CONDUIT_PIPE_H_TILES)
				_set_tile_safe(floor_tile_layer, cur, SRC_FLOORS, tile)
				reserved[cur] = true
		if cur.y != end_cell.y:
			cur.y += 1 if end_cell.y > cur.y else -1
		elif cur.x != end_cell.x:
			cur.x += 1 if end_cell.x > cur.x else -1


func _stamp_rift_cluster(
	rng: RandomNumberGenerator,
	seed_cell: Vector2i,
	target_size: int,
	reserved: Dictionary,
	conn_n: bool,
	conn_s: bool,
	conn_w: bool,
	conn_e: bool,
	allow_perimeter: bool
) -> int:
	# Chỉ tạo cụm Rift liền mạch 2–5 ô ở ZONE_CORNER (và ZONE_PERIMETER ở Tầng 3/Boss), tuyệt đối không chấm 1x1
	var cluster: Array[Vector2i] = []
	var frontier: Array[Vector2i] = [seed_cell]
	var visited: Dictionary = {seed_cell: true}
	var dirs: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]

	while cluster.size() < target_size and not frontier.is_empty():
		var idx: int = rng.randi_range(0, frontier.size() - 1)
		var cell: Vector2i = frontier[idx]
		frontier.remove_at(idx)
		if cell.x < FLOOR_MIN_X or cell.x > FLOOR_MAX_X or cell.y < FLOOR_MIN_Y or cell.y > FLOOR_MAX_Y:
			continue
		if reserved.has(cell):
			continue
		var z: SpatialZone = _classify_cell_zone(cell, conn_n, conn_s, conn_w, conn_e)
		var zone_ok: bool = (z == SpatialZone.CORNER) or (allow_perimeter and z == SpatialZone.PERIMETER)
		if not zone_ok:
			continue
		cluster.append(cell)
		for d in dirs:
			var nb: Vector2i = cell + d
			if not visited.has(nb):
				visited[nb] = true
				frontier.append(nb)

	if cluster.size() < 2:
		return 0
	for c in cluster:
		if rng.randf() < 0.55:
			_set_tile_safe(floor_tile_layer, c, SRC_FLOORS, _pick_tile(rng, FLOOR_RIFT_TILES))
		else:
			_set_tile_safe(floor_tile_layer, c, SRC_WALLS, _pick_tile(rng, WALL_STEEL_RIFT_TILES))
		reserved[c] = true
	return cluster.size()


func _build_room_tiles() -> void:
	_rebuild_tile_layers()


func _rebuild_tile_layers() -> void:
	if floor_tile_layer == null or wall_tile_layer == null:
		return

	floor_tile_layer.clear()
	if decal_tile_layer != null:
		decal_tile_layer.clear()
	wall_tile_layer.clear()
	if _corridor_vwall_left_layer != null:
		_corridor_vwall_left_layer.clear()
	if _corridor_vwall_right_layer != null:
		_corridor_vwall_right_layer.clear()
	if top_corner_wall_layer != null:
		top_corner_wall_layer.clear()
	if bottom_wall_layer != null:
		bottom_wall_layer.clear()
	if bottom_corner_wall_layer != null:
		bottom_corner_wall_layer.clear()

	# Ẩn lớp nền/tường cũ khi đã dùng TileMapLayer mới để lộ rõ vát góc 45° trên OuterHull
	if floor_rect != null:
		floor_rect.visible = false
	if floor_texture != null:
		floor_texture.visible = false
	if wall_visuals != null:
		wall_visuals.visible = false

	var rng: RandomNumberGenerator = _make_room_rng()
	var reserved: Dictionary = {}
	var is_boss: bool = (room_type == RoomType.BOSS)
	var is_heavy_rift: bool = (_current_floor_num >= 3 or is_boss)
	var conn_n: bool = _is_dir_connected(Door.Direction.NORTH)
	var conn_s: bool = _is_dir_connected(Door.Direction.SOUTH)
	var conn_w: bool = _is_dir_connected(Door.Direction.WEST)
	var conn_e: bool = _is_dir_connected(Door.Direction.EAST)

	# Các ô cắt bỏ ngoài góc vát 45° bát giác (không lót sàn để không lòi góc vuông)
	var corner_cutout: Dictionary = {
		Vector2i(-13, -8): true, Vector2i(12, -8): true,
		Vector2i(-13, 8): true, Vector2i(12, 8): true
	}

	# 1. Nền sàn nội thất theo Spatial Zone: ZONE_COMBAT_CORE >= 90% nền tối sạch; ngoài rìa ~76% Base / ~24% Worn
	for y in range(TOP_WALL_FACE_Y, BOTTOM_WALL_Y + 1):
		for x in range(FLOOR_MIN_X, FLOOR_MAX_X + 1):
			var cell := Vector2i(x, y)
			if corner_cutout.has(cell):
				continue
			var z: SpatialZone = _classify_cell_zone(cell, conn_n, conn_s, conn_w, conn_e)
			var base_ratio: float = 0.92 if z == SpatialZone.COMBAT_CORE else (0.68 if z == SpatialZone.PERIMETER else 0.78)
			var atlas: Vector2i = _pick_tile(rng, FLOOR_BASE_TILES) if rng.randf() < base_ratio else _pick_tile(rng, FLOOR_WORN_TILES)
			_set_tile_safe(floor_tile_layer, cell, SRC_FLOORS, atlas)

	# Mở rộng sàn vào cột biên x = -14 và x = 13 (y = -6..6) dưới phần trong suốt 20px của tường dọc mỏng 12px
	for y in range(FLOOR_MIN_Y + 1, FLOOR_MAX_Y):
		for side_x in [GRID_MIN_X, GRID_MAX_X]:
			var side_atlas: Vector2i = _pick_tile(rng, FLOOR_BASE_TILES) if rng.randf() < 0.72 else _pick_tile(rng, FLOOR_WORN_TILES)
			_set_tile_safe(floor_tile_layer, Vector2i(side_x, y), SRC_FLOORS, side_atlas)

	# 1b. Lót tam giác chêm góc vát 45° (Row 3/4) ở 4 góc ngoài và tấm sàn góc 1x1 (Row 3) ở 4 ô kề trong
	_place_corner_floor_fillers(rng, is_heavy_rift, reserved)

	# Lót sàn tại ngưỡng cửa 4 ô đang kết nối để nối liền với hành lang
	if conn_n:
		for x in DOOR_SPAN_CELLS:
			_set_tile_safe(floor_tile_layer, Vector2i(x, TOP_WALL_UPPER_Y), SRC_FLOORS, _pick_tile(rng, FLOOR_BASE_TILES))
			_set_tile_safe(floor_tile_layer, Vector2i(x, TOP_WALL_FACE_Y), SRC_FLOORS, _pick_tile(rng, FLOOR_BASE_TILES))
	if conn_s:
		for x in DOOR_SPAN_CELLS:
			_set_tile_safe(floor_tile_layer, Vector2i(x, BOTTOM_WALL_Y), SRC_FLOORS, _pick_tile(rng, FLOOR_BASE_TILES))
	if conn_w:
		for y in DOOR_SPAN_CELLS:
			_set_tile_safe(floor_tile_layer, Vector2i(GRID_MIN_X, y), SRC_FLOORS, _pick_tile(rng, FLOOR_BASE_TILES))
	if conn_e:
		for y in DOOR_SPAN_CELLS:
			_set_tile_safe(floor_tile_layer, Vector2i(GRID_MAX_X, y), SRC_FLOORS, _pick_tile(rng, FLOOR_BASE_TILES))

	# 2. ZONE_DOORWAY & Tấm chuyển tiếp 64x32 (Source 5 / Row 6) + dải Metal Grate liền mạch
	# Xóa ô kề phải (-1, y) và (1, y) đã lót ở bước 1 để gạch 64x32 (texture_origin = (-16, 0)) hiển thị trọn vẹn không bị cắt đôi
	var north_trans_left: Vector2i = _pick_improved_transition_tile(rng, conn_n, is_heavy_rift)
	var north_trans_right: Vector2i = _pick_improved_transition_tile(rng, conn_n, is_heavy_rift)
	floor_tile_layer.erase_cell(Vector2i(-1, FLOOR_MIN_Y))
	floor_tile_layer.erase_cell(Vector2i(1, FLOOR_MIN_Y))
	_set_tile_safe(floor_tile_layer, Vector2i(-2, FLOOR_MIN_Y), SRC_IMPROVED_TRANSITIONS, north_trans_left)
	_set_tile_safe(floor_tile_layer, Vector2i(0, FLOOR_MIN_Y), SRC_IMPROVED_TRANSITIONS, north_trans_right)
	for x in DOOR_SPAN_CELLS:
		reserved[Vector2i(x, FLOOR_MIN_Y)] = true
	if conn_n:
		for x in DOOR_SPAN_CELLS:
			var c_gr := Vector2i(x, FLOOR_MIN_Y + 1)
			_set_tile_safe(floor_tile_layer, c_gr, SRC_FLOORS, _pick_tile(rng, FLOOR_GRATE_TILES))
			reserved[c_gr] = true

	var south_trans_left: Vector2i = _pick_improved_transition_tile(rng, conn_s, is_heavy_rift)
	var south_trans_right: Vector2i = _pick_improved_transition_tile(rng, conn_s, is_heavy_rift)
	floor_tile_layer.erase_cell(Vector2i(-1, FLOOR_MAX_Y))
	floor_tile_layer.erase_cell(Vector2i(1, FLOOR_MAX_Y))
	_set_tile_safe(floor_tile_layer, Vector2i(-2, FLOOR_MAX_Y), SRC_IMPROVED_TRANSITIONS, south_trans_left, TileSetAtlasSource.TRANSFORM_FLIP_V)
	_set_tile_safe(floor_tile_layer, Vector2i(0, FLOOR_MAX_Y), SRC_IMPROVED_TRANSITIONS, south_trans_right, TileSetAtlasSource.TRANSFORM_FLIP_V)
	for x in DOOR_SPAN_CELLS:
		reserved[Vector2i(x, FLOOR_MAX_Y)] = true
	if conn_s:
		for x in DOOR_SPAN_CELLS:
			var c_gr := Vector2i(x, FLOOR_MAX_Y - 1)
			_set_tile_safe(floor_tile_layer, c_gr, SRC_FLOORS, _pick_tile(rng, FLOOR_GRATE_TILES))
			reserved[c_gr] = true

	# Ngưỡng cửa Tây/Đông: giữ nền sạch dưới cánh cửa 48px (x = -14/13) để không lòi viền vàng 2px, đặt lưới grate ở x = -13/12
	if conn_w:
		for y in DOOR_SPAN_CELLS:
			var c_base := Vector2i(GRID_MIN_X, y)
			_set_tile_safe(floor_tile_layer, c_base, SRC_FLOORS, _pick_tile(rng, FLOOR_BASE_TILES))
			reserved[c_base] = true
			var c_gr := Vector2i(FLOOR_MIN_X, y)
			_set_tile_safe(floor_tile_layer, c_gr, SRC_FLOORS, _pick_tile(rng, FLOOR_GRATE_TILES))
			reserved[c_gr] = true
	if conn_e:
		for y in DOOR_SPAN_CELLS:
			var c_base := Vector2i(GRID_MAX_X, y)
			_set_tile_safe(floor_tile_layer, c_base, SRC_FLOORS, _pick_tile(rng, FLOOR_BASE_TILES))
			reserved[c_base] = true
			var c_gr := Vector2i(FLOOR_MAX_X, y)
			_set_tile_safe(floor_tile_layer, c_gr, SRC_FLOORS, _pick_tile(rng, FLOOR_GRATE_TILES))
			reserved[c_gr] = true

	# 3. ZONE_FOCAL_POI: cụm 2x2 Reactor Hatch ở tâm phòng Spawn/Boss/Reward + ống Conduit nối liền ra tường
	if room_type in [RoomType.SPAWN, RoomType.BOSS, RoomType.REWARD]:
		_stamp_2x2(floor_tile_layer, Vector2i(-1, -1), SRC_FLOORS, Vector2i(2, 4), reserved)
		if not conn_n:
			_stamp_conduit_line(Vector2i(0, FLOOR_MIN_Y), Vector2i(0, -1), rng, reserved)
		if not conn_s:
			_stamp_conduit_line(Vector2i(-1, FLOOR_MAX_Y), Vector2i(-1, 1), rng, reserved)
	elif room_type == RoomType.SHOP:
		# Sàn kỹ thuật viền cảnh báo nhẹ tại tâm phòng Shop
		for dx in [-1, 0]:
			var c_top := Vector2i(dx, -1)
			var c_bot := Vector2i(dx, 0)
			_set_tile_safe(floor_tile_layer, c_top, SRC_FLOORS, Vector2i(6, 4))
			_set_tile_safe(floor_tile_layer, c_bot, SRC_FLOORS, Vector2i(4, 6))
			reserved[c_top] = true
			reserved[c_bot] = true

	# 4. Cụm 2x2 Energy Conduit cho Tầng 2–3 ở ZONE_COVER_RING (ngoài Combat Core) kèm ống dẫn nối tường
	if _current_floor_num >= 2:
		var conduit_spots: Array[Dictionary] = [
			{"origin": Vector2i(-10, -5), "wall": Vector2i(-10, FLOOR_MIN_Y)},
			{"origin": Vector2i(8, -5), "wall": Vector2i(8, FLOOR_MIN_Y)},
			{"origin": Vector2i(-10, 4), "wall": Vector2i(-10, FLOOR_MAX_Y)},
			{"origin": Vector2i(8, 4), "wall": Vector2i(8, FLOOR_MAX_Y)}
		]
		var target_conduits: int = 2 if _current_floor_num == 2 else 3
		var placed_conduits: int = 0
		var start_idx: int = rng.randi_range(0, conduit_spots.size() - 1)
		for i in range(conduit_spots.size()):
			if placed_conduits >= target_conduits:
				break
			var cfg: Dictionary = conduit_spots[(start_idx + i) % conduit_spots.size()]
			var origin: Vector2i = cfg["origin"]
			var can_place: bool = true
			for dy in range(2):
				for dx in range(2):
					if reserved.has(Vector2i(origin.x + dx, origin.y + dy)):
						can_place = false
						break
			if can_place:
				_stamp_2x2(floor_tile_layer, origin, SRC_FLOORS, Vector2i(2, 2), reserved)
				_stamp_conduit_line(cfg["wall"], origin, rng, reserved)
				placed_conduits += 1

	# 5. Anti-"Salt & Pepper": chỉ đặt METAL_GRATE thành bệ 3x2 liền mạch dưới máy móc sát tường
	var machine_pads: Array[Vector2i] = [
		Vector2i(-10, FLOOR_MIN_Y), Vector2i(7, FLOOR_MIN_Y),
		Vector2i(-10, FLOOR_MAX_Y - 1), Vector2i(7, FLOOR_MAX_Y - 1)
	]
	for pad_origin in machine_pads:
		_stamp_grate_pad(pad_origin, Vector2i(3, 2), rng, reserved)

	# 6. Tiến trình Rift Cracks theo 3 Tầng (cụm liền mạch 2–5 ô, TUYỆT ĐỐI không rải hạt 1x1):
	# - Tầng 1 (trừ Boss): 0% Rift
	# - Tầng 2: ~5% cụm nhỏ ở góc
	# - Tầng 3 & Boss: 15–20% cụm lớn ở góc và sát tường
	var corner_seeds: Array[Vector2i] = [
		Vector2i(-12, -6), Vector2i(11, -6), Vector2i(-12, 6), Vector2i(11, 6)
	]
	if _current_floor_num == 2 and not is_boss:
		var num_clusters: int = rng.randi_range(1, 2)
		var s_idx: int = rng.randi_range(0, corner_seeds.size() - 1)
		for i in range(num_clusters):
			_stamp_rift_cluster(rng, corner_seeds[(s_idx + i) % corner_seeds.size()], rng.randi_range(2, 3), reserved, conn_n, conn_s, conn_w, conn_e, false)
	elif is_heavy_rift:
		for seed_c in corner_seeds:
			_stamp_rift_cluster(rng, seed_c, rng.randi_range(3, 5), reserved, conn_n, conn_s, conn_w, conn_e, true)
		var edge_seeds: Array[Vector2i] = [
			Vector2i(-7, FLOOR_MIN_Y), Vector2i(6, FLOOR_MIN_Y),
			Vector2i(-7, FLOOR_MAX_Y), Vector2i(6, FLOOR_MAX_Y),
			Vector2i(FLOOR_MIN_X, -4), Vector2i(FLOOR_MAX_X, 4)
		]
		for es in edge_seeds:
			if rng.randf() < 0.65:
				_stamp_rift_cluster(rng, es, rng.randi_range(2, 4), reserved, conn_n, conn_s, conn_w, conn_e, true)

	# 7. Mảnh vỡ & Decal nhỏ gần tường/góc trên DecalTileLayer (tránh Combat Core & Doorway)
	if decal_tile_layer != null:
		var decal_chance: float = 0.05 if _current_floor_num == 1 else (0.09 if _current_floor_num == 2 else 0.14)
		for y in range(FLOOR_MIN_Y, FLOOR_MAX_Y + 1):
			for x in range(FLOOR_MIN_X, FLOOR_MAX_X + 1):
				var cell := Vector2i(x, y)
				if reserved.has(cell):
					continue
				var z: SpatialZone = _classify_cell_zone(cell, conn_n, conn_s, conn_w, conn_e)
				if (z == SpatialZone.PERIMETER or z == SpatialZone.CORNER) and rng.randf() < decal_chance:
					_set_tile_safe(decal_tile_layer, cell, SRC_FLOORS, _pick_tile(rng, DECAL_DEBRIS_TILES))

	# 8. Tường trên 3/4 cao đều 2 ô (64px: Row 0 bọc trên ở y = -9 + Row 1 mặt dưới ở y = -8), khớp phẳng cửa sổ 2x2
	var window_cols: Dictionary = {}
	if room_type in [RoomType.SPAWN, RoomType.SHOP]:
		# Giữ nguyên cửa sổ không gian 2x2 (Source 1) hai bên cửa Bắc (y = -9 và y = -8)
		var window_origins: Array[Dictionary] = [
			{"x": -10, "atlas": Vector2i(0, 2)},
			{"x": -6, "atlas": Vector2i(2, 2)},
			{"x": 4, "atlas": Vector2i(0, 2)},
			{"x": 8, "atlas": Vector2i(2, 2)}
		]
		var dummy_res: Dictionary = {}
		for w_cfg in window_origins:
			var wx: int = w_cfg["x"]
			window_cols[wx] = true
			window_cols[wx + 1] = true
			_stamp_2x2(wall_tile_layer, Vector2i(wx, TOP_WALL_UPPER_Y), SRC_WALLS, w_cfg["atlas"], dummy_res)

	# Tường Bắc thẳng trải từ x = -11..10 (chừa 3 ô mỗi bên cho góc vát 96x96 tại -13 và 12)
	for x in range(GRID_MIN_X + 3, GRID_MAX_X - 2):
		if conn_n and (x in DOOR_SPAN_CELLS):
			continue
		if window_cols.has(x):
			continue
		_set_tile_safe(wall_tile_layer, Vector2i(x, TOP_WALL_UPPER_Y), SRC_IMPROVED_WALLS, _pick_improved_top_upper_tile(rng, x, is_heavy_rift))
		_set_tile_safe(wall_tile_layer, Vector2i(x, TOP_WALL_FACE_Y), SRC_IMPROVED_WALLS, _pick_improved_horiz_lower_tile(rng, x, is_heavy_rift, false, conn_n))

	# 8b. Hai góc vát bát giác 45° trên (Source 4: 96x96 nối tường Bắc 64px sang tường dọc mỏng 12px)
	var top_corner_target: TileMapLayer = top_corner_wall_layer if top_corner_wall_layer != null else wall_tile_layer
	var tl_col: int = _pick_improved_corner_col(rng, true, true, is_heavy_rift)
	var tr_col: int = _pick_improved_corner_col(rng, true, false, is_heavy_rift)
	_set_tile_safe(top_corner_target, DIAG_CELL_TOP_LEFT, SRC_IMPROVED_CORNERS, Vector2i(tl_col, IMP_CORNER_ROW_TOP))
	_set_tile_safe(top_corner_target, DIAG_CELL_TOP_RIGHT, SRC_IMPROVED_CORNERS, Vector2i(tr_col, IMP_CORNER_ROW_TOP))

	# 9. Tường dọc mỏng 12px hai bên (Source 3 Row 2, y = -6..5; Tây nguyên bản, Đông FLIP_H sát mép ngoài)
	for y in range(FLOOR_MIN_Y + 1, FLOOR_MAX_Y - 1):
		if not (conn_w and (y in DOOR_SPAN_CELLS)):
			var w_tile: Vector2i = IMP_WALL_SIDE_DOORFRAME if (conn_w and (y == -3 or y == 2)) else _pick_improved_side_wall_tile(rng, is_heavy_rift)
			_set_tile_safe(wall_tile_layer, Vector2i(GRID_MIN_X, y), SRC_IMPROVED_WALLS, w_tile)
		if not (conn_e and (y in DOOR_SPAN_CELLS)):
			var e_tile: Vector2i = IMP_WALL_SIDE_DOORFRAME if (conn_e and (y == -3 or y == 2)) else _pick_improved_side_wall_tile(rng, is_heavy_rift)
			_set_tile_safe(wall_tile_layer, Vector2i(GRID_MAX_X, y), SRC_IMPROVED_WALLS, e_tile, TileSetAtlasSource.TRANSFORM_FLIP_H)

	# 10. Tường dưới 32px (Source 3 Row 1, x = -11..10) + hai góc vát 45° dưới (Source 4 Row 1) trên z_index = 2
	if bottom_wall_layer != null:
		for x in range(GRID_MIN_X + 3, GRID_MAX_X - 2):
			if conn_s and (x in DOOR_SPAN_CELLS):
				continue
			_set_tile_safe(bottom_wall_layer, Vector2i(x, BOTTOM_WALL_Y), SRC_IMPROVED_WALLS, _pick_improved_horiz_lower_tile(rng, x, is_heavy_rift, true, conn_s))
		var bot_corner_target: TileMapLayer = bottom_corner_wall_layer if bottom_corner_wall_layer != null else bottom_wall_layer
		var bl_col: int = _pick_improved_corner_col(rng, false, true, is_heavy_rift)
		var br_col: int = _pick_improved_corner_col(rng, false, false, is_heavy_rift)
		_set_tile_safe(bot_corner_target, DIAG_CELL_BOTTOM_LEFT, SRC_IMPROVED_CORNERS, Vector2i(bl_col, IMP_CORNER_ROW_BOTTOM))
		_set_tile_safe(bot_corner_target, DIAG_CELL_BOTTOM_RIGHT, SRC_IMPROVED_CORNERS, Vector2i(br_col, IMP_CORNER_ROW_BOTTOM))

	# 10b. Dựng hành lang nối phòng bằng TileMapLayer (Sources 0–5, nối phẳng tại trung điểm ±512 / ±352)
	_build_corridor_tiles(rng, is_heavy_rift, conn_n, conn_s, conn_w, conn_e)

	# 11. Bóng đổ 3/4 dọc chân tường trên, hai tường bên mỏng 12px và hành lang + vạch dẫn đường neon
	_rebuild_wall_shadows(conn_n, conn_s, conn_w, conn_e)

	# 12. Sinh vật thể rắn, clutter sàn & đèn báo động cửa theo 6 Spatial Zones + Archetype
	_rebuild_room_props()

	# 13. Kiểm định bố cục (BFS thông thoáng >= 2 ô, vùng đệm cửa 3x3, trần <= 5% ô phát sáng vùng lõi)
	_validate_room_layout(conn_n, conn_s, conn_w, conn_e)


func _build_corridor_tiles(
	rng: RandomNumberGenerator,
	is_heavy_rift: bool,
	conn_n: bool,
	conn_s: bool,
	conn_w: bool,
	conn_e: bool
) -> void:
	# Hành lang ngang Đông (x = 14..15 -> 448..512) & Tây (x = -16..-15 -> -512..-448)
	var horiz_specs: Array[Dictionary] = []
	if conn_e:
		horiz_specs.append({"cols": [14, 15], "mid_col": 15})
	if conn_w:
		horiz_specs.append({"cols": [-16, -15], "mid_col": -16})
	for hcfg in horiz_specs:
		var cols: Array = hcfg["cols"]
		var mid_col: int = int(hcfg["mid_col"])
		for cx_v in cols:
			var cx: int = int(cx_v)
			# Sàn hành lang (y = -2..1 -> -64..64): rìa nền thép, giữa lối đi lưới grate/ống dẫn/Rift theo tầng
			for cy in DOOR_SPAN_CELLS:
				var is_center_row: bool = (cy == -1 or cy == 0)
				var f_tile: Vector2i = _pick_corridor_floor_tile(rng, is_center_row, cx == mid_col, false, is_heavy_rift)
				_set_tile_safe(floor_tile_layer, Vector2i(cx, cy), SRC_FLOORS, f_tile)
			# Tường trên hành lang 64px (y = -4 Row 0 bọc trên + y = -3 Row 1 mặt dưới)
			var top_upper: Vector2i = _pick_corridor_top_upper_tile(rng, cx == mid_col, is_heavy_rift)
			var top_lower: Vector2i = _pick_improved_horiz_lower_tile(rng, cx, is_heavy_rift, false, false)
			_set_tile_safe(wall_tile_layer, Vector2i(cx, -4), SRC_IMPROVED_WALLS, top_upper)
			_set_tile_safe(wall_tile_layer, Vector2i(cx, -3), SRC_IMPROVED_WALLS, top_lower)
			# Tường dưới hành lang 32px (y = 2 Row 1 trên BottomWallLayer z_index = 2 để che chân nhân vật)
			if bottom_wall_layer != null:
				var bot_tile: Vector2i = _pick_improved_horiz_lower_tile(rng, cx, is_heavy_rift, true, false)
				_set_tile_safe(bottom_wall_layer, Vector2i(cx, 2), SRC_IMPROVED_WALLS, bot_tile)

	# Hành lang dọc Bắc (y = -11..-10 -> -352..-288) & Nam (y = 9..10 -> 288..352)
	var vert_specs: Array[Dictionary] = []
	if conn_n:
		vert_specs.append({"rows": [-11, -10], "mid_row": -11})
	if conn_s:
		vert_specs.append({"rows": [9, 10], "mid_row": 10})
	for vcfg in vert_specs:
		var rows: Array = vcfg["rows"]
		var mid_row: int = int(vcfg["mid_row"])
		for cy_v in rows:
			var cy: int = int(cy_v)
			# Sàn hành lang (x = -2..1 -> -64..64)
			for cx in DOOR_SPAN_CELLS:
				var is_center_col: bool = (cx == -1 or cx == 0)
				var f_tile: Vector2i = _pick_corridor_floor_tile(rng, is_center_col, cy == mid_row, true, is_heavy_rift)
				_set_tile_safe(floor_tile_layer, Vector2i(cx, cy), SRC_FLOORS, f_tile)
			# Tường dọc mỏng 12px hai bên (trái tại x=-76..-64, phải tại x=64..76 qua offset ±20px)
			var left_wall: Vector2i = _pick_improved_side_wall_tile(rng, is_heavy_rift)
			var right_wall: Vector2i = _pick_improved_side_wall_tile(rng, is_heavy_rift)
			_set_tile_safe(_corridor_vwall_left_layer, Vector2i(-3, cy), SRC_IMPROVED_WALLS, left_wall)
			_set_tile_safe(_corridor_vwall_right_layer, Vector2i(2, cy), SRC_IMPROVED_WALLS, right_wall, TileSetAtlasSource.TRANSFORM_FLIP_H)


func _pick_corridor_floor_tile(
	rng: RandomNumberGenerator,
	is_center: bool,
	is_midpoint: bool,
	is_vertical: bool,
	is_heavy_rift: bool
) -> Vector2i:
	if is_center and is_midpoint:
		return _pick_tile(rng, FLOOR_GRATE_TILES)
	if is_heavy_rift and rng.randf() < (0.35 if is_center else 0.20):
		return _pick_tile(rng, FLOOR_RIFT_TILES)
	if is_center and _current_floor_num == 2 and rng.randf() < 0.45:
		return _pick_tile(rng, FLOOR_CONDUIT_PIPE_V_TILES if is_vertical else FLOOR_CONDUIT_PIPE_H_TILES)
	return _pick_tile(rng, FLOOR_BASE_TILES) if rng.randf() < 0.78 else _pick_tile(rng, FLOOR_WORN_TILES)


func _pick_corridor_top_upper_tile(rng: RandomNumberGenerator, is_midpoint: bool, is_heavy_rift: bool) -> Vector2i:
	if is_heavy_rift:
		var pool_rift: Array[Vector2i] = [IMP_WALL_TOP_RIFT, IMP_WALL_TOP_CRACKED, IMP_WALL_TOP_BURNT, IMP_WALL_TOP_DENTED]
		return _pick_tile(rng, pool_rift)
	if is_midpoint:
		return IMP_WALL_TOP_CYAN
	if _current_floor_num == 2:
		var pool_f2: Array[Vector2i] = [IMP_WALL_TOP_SCRATCHED, IMP_WALL_TOP_VENT, IMP_WALL_TOP_CRACKED, IMP_WALL_TOP_CLEAN]
		return _pick_tile(rng, pool_f2)
	return IMP_WALL_TOP_CLEAN if rng.randf() < 0.65 else IMP_WALL_TOP_VENT


func _rebuild_wall_shadows(conn_n: bool, conn_s: bool, conn_w: bool, conn_e: bool) -> void:
	if wall_shadows == null:
		return
	for child in wall_shadows.get_children():
		child.queue_free()

	var top_shadow_col := Color(0.0, 0.0, 0.0, 0.35)
	var side_shadow_col := Color(0.0, 0.0, 0.0, 0.25)
	var strip_col := Color(_current_accent_color.r, _current_accent_color.g, _current_accent_color.b, 0.55)

	# Dải bóng đổ hình thang dưới chân tường trên ôm sát góc vát 45° TL/TR (y = -224..-208, đáy mở rộng tới ±420), chừa cửa Bắc
	if conn_n:
		wall_shadows.add_child(_make_shadow_polygon(PackedVector2Array([
			Vector2(-404.0, -224.0), Vector2(-64.0, -224.0), Vector2(-64.0, -208.0), Vector2(-420.0, -208.0)
		]), top_shadow_col))
		wall_shadows.add_child(_make_shadow_polygon(PackedVector2Array([
			Vector2(64.0, -224.0), Vector2(404.0, -224.0), Vector2(420.0, -208.0), Vector2(64.0, -208.0)
		]), top_shadow_col))
	else:
		wall_shadows.add_child(_make_shadow_polygon(PackedVector2Array([
			Vector2(-404.0, -224.0), Vector2(404.0, -224.0), Vector2(420.0, -208.0), Vector2(-420.0, -208.0)
		]), top_shadow_col))

	# Dải bóng nhẹ sát tường Tây mỏng 12px (x = -436..-426, y = -192..224 giữa 2 góc vát), chừa trống cửa Tây
	if conn_w:
		wall_shadows.add_child(_make_color_rect(Rect2(-436.0, -192.0, 10.0, 128.0), side_shadow_col))
		wall_shadows.add_child(_make_color_rect(Rect2(-436.0, 64.0, 10.0, 160.0), side_shadow_col))
	else:
		wall_shadows.add_child(_make_color_rect(Rect2(-436.0, -192.0, 10.0, 416.0), side_shadow_col))

	# Dải bóng nhẹ sát tường Đông mỏng 12px (x = 426..436, y = -192..224 giữa 2 góc vát), chừa trống cửa Đông
	if conn_e:
		wall_shadows.add_child(_make_color_rect(Rect2(426.0, -192.0, 10.0, 128.0), side_shadow_col))
		wall_shadows.add_child(_make_color_rect(Rect2(426.0, 64.0, 10.0, 160.0), side_shadow_col))
	else:
		wall_shadows.add_child(_make_color_rect(Rect2(426.0, -192.0, 10.0, 416.0), side_shadow_col))

	# Bóng đổ & vạch dẫn đường neon cho 4 đoạn hành lang đang kết nối (nối khít tại ±512 / ±352)
	if conn_e:
		wall_shadows.add_child(_make_color_rect(Rect2(448.0, -64.0, 64.0, 16.0), top_shadow_col))
		wall_shadows.add_child(_make_color_rect(Rect2(466.0, -60.0, 46.0, 2.0), strip_col))
		wall_shadows.add_child(_make_color_rect(Rect2(466.0, 58.0, 46.0, 2.0), strip_col))
	if conn_w:
		wall_shadows.add_child(_make_color_rect(Rect2(-512.0, -64.0, 64.0, 16.0), top_shadow_col))
		wall_shadows.add_child(_make_color_rect(Rect2(-512.0, -60.0, 46.0, 2.0), strip_col))
		wall_shadows.add_child(_make_color_rect(Rect2(-512.0, 58.0, 46.0, 2.0), strip_col))
	if conn_n:
		wall_shadows.add_child(_make_color_rect(Rect2(-64.0, -352.0, 10.0, 64.0), side_shadow_col))
		wall_shadows.add_child(_make_color_rect(Rect2(54.0, -352.0, 10.0, 64.0), side_shadow_col))
		wall_shadows.add_child(_make_color_rect(Rect2(-60.0, -352.0, 2.0, 64.0), strip_col))
		wall_shadows.add_child(_make_color_rect(Rect2(58.0, -352.0, 2.0, 64.0), strip_col))
	if conn_s:
		wall_shadows.add_child(_make_color_rect(Rect2(-64.0, 288.0, 10.0, 64.0), side_shadow_col))
		wall_shadows.add_child(_make_color_rect(Rect2(54.0, 288.0, 10.0, 64.0), side_shadow_col))
		wall_shadows.add_child(_make_color_rect(Rect2(-60.0, 296.0, 2.0, 56.0), strip_col))
		wall_shadows.add_child(_make_color_rect(Rect2(58.0, 296.0, 2.0, 56.0), strip_col))


func _place_corner_floor_fillers(rng: RandomNumberGenerator, is_heavy_rift: bool, reserved: Dictionary) -> void:
	var is_clean_room: bool = (room_type in [RoomType.SPAWN, RoomType.SHOP] and _current_floor_num == 1)

	# 4 tam giác chêm góc 1x1 (Row 3 cols 5/9 & Row 4 cols 0..9) lấp kín mép trong 45° không tràn vỏ ngoài
	var bl_wedge_pool: Array[Vector2i] = IMP_WEDGE_BL_CLEAN
	var br_wedge_pool: Array[Vector2i] = IMP_WEDGE_BR_CLEAN
	if is_heavy_rift:
		bl_wedge_pool = [IMP_WEDGE_BL_RIFT, IMP_WEDGE_BL_RIFT, Vector2i(2, 4), Vector2i(5, 4)]
		br_wedge_pool = IMP_WEDGE_BR_RIFT_POOL
	elif _current_floor_num == 2:
		bl_wedge_pool = IMP_WEDGE_BL_DAMAGED
		br_wedge_pool = IMP_WEDGE_BR_DAMAGED
	elif not is_clean_room:
		bl_wedge_pool = [Vector2i(0, 4), Vector2i(1, 4), Vector2i(2, 4), Vector2i(5, 4)]
		br_wedge_pool = [Vector2i(3, 4), Vector2i(6, 4)]

	_set_tile_safe(floor_tile_layer, Vector2i(-14, -7), SRC_IMPROVED_WALLS, _pick_tile(rng, bl_wedge_pool), TileSetAtlasSource.TRANSFORM_FLIP_V)
	_set_tile_safe(floor_tile_layer, Vector2i(13, -7), SRC_IMPROVED_WALLS, _pick_tile(rng, br_wedge_pool), TileSetAtlasSource.TRANSFORM_FLIP_V)
	_set_tile_safe(floor_tile_layer, Vector2i(-14, 7), SRC_IMPROVED_WALLS, _pick_tile(rng, bl_wedge_pool))
	_set_tile_safe(floor_tile_layer, Vector2i(13, 7), SRC_IMPROVED_WALLS, _pick_tile(rng, br_wedge_pool))

	# 4 tấm sàn góc vuông 1x1 kề trong (Row 3 cols 0..4, 6..8): căn đúng hướng đường vát từng góc
	var plate_tl: Vector2i = _pick_corner_square_plate(rng, true, is_clean_room, is_heavy_rift)
	var plate_tr: Vector2i = _pick_corner_square_plate(rng, false, is_clean_room, is_heavy_rift)
	var plate_bl: Vector2i = _pick_corner_square_plate(rng, false, is_clean_room, is_heavy_rift)
	var plate_br: Vector2i = _pick_corner_square_plate(rng, true, is_clean_room, is_heavy_rift)
	_set_tile_safe(floor_tile_layer, Vector2i(-13, -7), SRC_IMPROVED_WALLS, plate_tl)
	_set_tile_safe(floor_tile_layer, Vector2i(12, -7), SRC_IMPROVED_WALLS, plate_tr)
	_set_tile_safe(floor_tile_layer, Vector2i(-13, 7), SRC_IMPROVED_WALLS, plate_bl)
	_set_tile_safe(floor_tile_layer, Vector2i(12, 7), SRC_IMPROVED_WALLS, plate_br)

	for c in [
		Vector2i(-14, -7), Vector2i(13, -7), Vector2i(-14, 7), Vector2i(13, 7),
		Vector2i(-13, -7), Vector2i(12, -7), Vector2i(-13, 7), Vector2i(12, 7)
	]:
		reserved[c] = true


func _pick_corner_square_plate(rng: RandomNumberGenerator, use_fslash: bool, is_clean_room: bool, is_heavy_rift: bool) -> Vector2i:
	var steel_pool: Array[Vector2i] = IMP_CORNER_PLATE_FSLASH if use_fslash else IMP_CORNER_PLATE_BSLASH
	if is_heavy_rift:
		return IMP_CORNER_PLATE_HAZARD_RIFT if rng.randf() < 0.72 else _pick_tile(rng, steel_pool)
	if is_clean_room:
		return _pick_tile(rng, steel_pool) if rng.randf() < 0.75 else IMP_CORNER_PLATE_HAZARD_CLEAN
	if _current_floor_num == 2:
		var r: float = rng.randf()
		if r < 0.45:
			return IMP_CORNER_PLATE_HAZARD_DEBRIS
		if r < 0.72:
			return IMP_CORNER_PLATE_HAZARD_CLEAN
		return _pick_tile(rng, steel_pool)
	return IMP_CORNER_PLATE_HAZARD_CLEAN if rng.randf() < 0.35 else _pick_tile(rng, steel_pool)


func _pick_improved_transition_tile(rng: RandomNumberGenerator, is_connected_door: bool, is_heavy_rift: bool) -> Vector2i:
	if is_heavy_rift:
		if is_connected_door:
			return IMP_TRANS_RIFT if rng.randf() < 0.55 else IMP_TRANS_HAZARD
		return IMP_TRANS_RIFT if rng.randf() < 0.65 else IMP_TRANS_RIBBED
	if is_connected_door:
		return IMP_TRANS_HAZARD
	if _current_floor_num == 2:
		return IMP_TRANS_RIBBED if rng.randf() < 0.6 else IMP_TRANS_HAZARD
	return IMP_TRANS_STEEL if rng.randf() < 0.55 else IMP_TRANS_RIBBED


func _pick_improved_corner_col(rng: RandomNumberGenerator, is_top: bool, is_left: bool, is_heavy_rift: bool) -> int:
	var is_clean_room: bool = (room_type in [RoomType.SPAWN, RoomType.SHOP] and _current_floor_num == 1)
	if is_top and is_left:
		# TL (0..3): 0 sạch, 1 trầy, 2 neon cyan, 3 cháy tóe lửa
		if is_heavy_rift:
			return [3, 3, 1][rng.randi_range(0, 2)]
		if is_clean_room:
			return [2, 2, 0][rng.randi_range(0, 2)]
		if _current_floor_num == 2:
			return [1, 3, 3, 2][rng.randi_range(0, 3)]
		return [0, 1, 2, 2][rng.randi_range(0, 3)]
	if is_top and not is_left:
		# TR (4..7): 4 sạch, 5 nứt, 6 Rift tím, 7 cháy lòi cáp
		if is_heavy_rift:
			return [6, 6, 6, 7][rng.randi_range(0, 3)]
		if is_clean_room:
			return 4
		if _current_floor_num == 2:
			return [5, 5, 7, 7][rng.randi_range(0, 3)]
		return [4, 4, 5][rng.randi_range(0, 2)]
	if not is_top and is_left:
		# BL (0..3): 0 sạch, 1 hazard, 2 ống đồng tâm, 3 Rift tím
		if is_heavy_rift:
			return [3, 3, 3, 2][rng.randi_range(0, 3)]
		if is_clean_room:
			return [0, 1, 1][rng.randi_range(0, 2)]
		if _current_floor_num == 2:
			return [1, 2, 2][rng.randi_range(0, 2)]
		return [0, 1, 1, 2][rng.randi_range(0, 3)]
	# BR (4..7): 4 sạch, 5 vạch cam, 6 giáp gân, 7 Rift tím
	if is_heavy_rift:
		return [7, 7, 7, 6][rng.randi_range(0, 3)]
	if is_clean_room:
		return [4, 5, 6][rng.randi_range(0, 2)]
	if _current_floor_num == 2:
		return [5, 5, 6, 6][rng.randi_range(0, 3)]
	return [4, 5, 5, 6][rng.randi_range(0, 3)]


func _pick_improved_top_upper_tile(rng: RandomNumberGenerator, x: int, is_heavy_rift: bool) -> Vector2i:
	var is_clean_spawn: bool = (room_type in [RoomType.SPAWN, RoomType.SHOP] and _current_floor_num == 1)
	# Đèn cyan đối xứng cạnh cửa Bắc và khe giữa cửa sổ 2x2
	if x in [-11, -4, 3, 10] and rng.randf() < (0.85 if is_clean_spawn else 0.65):
		return IMP_WALL_TOP_CYAN
	if is_heavy_rift:
		var pool_rift: Array[Vector2i] = [
			IMP_WALL_TOP_RIFT, IMP_WALL_TOP_RIFT, IMP_WALL_TOP_BURNT,
			IMP_WALL_TOP_CRACKED, IMP_WALL_TOP_DENTED, IMP_WALL_TOP_SCRATCHED, IMP_WALL_TOP_VENT
		]
		return _pick_tile(rng, pool_rift)
	if is_clean_spawn:
		var pool_clean: Array[Vector2i] = [
			IMP_WALL_TOP_CLEAN, IMP_WALL_TOP_CLEAN, IMP_WALL_TOP_CLEAN,
			IMP_WALL_TOP_VENT, IMP_WALL_TOP_SCRATCHED
		]
		return _pick_tile(rng, pool_clean)
	if _current_floor_num == 2:
		var pool_f2: Array[Vector2i] = [
			IMP_WALL_TOP_SCRATCHED, IMP_WALL_TOP_VENT, IMP_WALL_TOP_CRACKED,
			IMP_WALL_TOP_DENTED, IMP_WALL_TOP_BURNT, IMP_WALL_TOP_CLEAN
		]
		return _pick_tile(rng, pool_f2)
	var pool_f1: Array[Vector2i] = [
		IMP_WALL_TOP_CLEAN, IMP_WALL_TOP_CLEAN, IMP_WALL_TOP_SCRATCHED,
		IMP_WALL_TOP_VENT, IMP_WALL_TOP_DENTED
	]
	return _pick_tile(rng, pool_f1)


func _pick_improved_horiz_lower_tile(rng: RandomNumberGenerator, x: int, is_heavy_rift: bool, is_south: bool, conn_door: bool) -> Vector2i:
	var is_clean_spawn: bool = (room_type in [RoomType.SPAWN, RoomType.SHOP] and _current_floor_num == 1)
	# Vạch hazard hai bên khung cửa đang kết nối
	if conn_door and x in [-3, 2]:
		return IMP_WALL_BOT_HAZARD
	if is_heavy_rift:
		var pool_rift: Array[Vector2i] = [
			IMP_WALL_BOT_RIFT, IMP_WALL_BOT_RIFT, IMP_WALL_BOT_FRACTURE,
			IMP_WALL_BOT_RUST, IMP_WALL_BOT_PIPES, IMP_WALL_BOT_DARK, IMP_WALL_BOT_GRATE
		]
		return _pick_tile(rng, pool_rift)
	if is_clean_spawn:
		var pool_clean: Array[Vector2i] = [
			IMP_WALL_BOT_DARK, IMP_WALL_BOT_DARK, IMP_WALL_BOT_BOLTED,
			IMP_WALL_BOT_BOLTED, IMP_WALL_BOT_GRATE, IMP_WALL_BOT_PIPES if is_south else IMP_WALL_BOT_DARK
		]
		return _pick_tile(rng, pool_clean)
	if _current_floor_num == 2:
		var pool_f2: Array[Vector2i] = [
			IMP_WALL_BOT_PIPES, IMP_WALL_BOT_RUST, IMP_WALL_BOT_FRACTURE,
			IMP_WALL_BOT_HAZARD, IMP_WALL_BOT_BOLTED, IMP_WALL_BOT_GRATE, IMP_WALL_BOT_DARK
		]
		return _pick_tile(rng, pool_f2)
	var pool_f1: Array[Vector2i] = [
		IMP_WALL_BOT_DARK, IMP_WALL_BOT_DARK, IMP_WALL_BOT_BOLTED,
		IMP_WALL_BOT_PIPES, IMP_WALL_BOT_GRATE, IMP_WALL_BOT_HAZARD
	]
	return _pick_tile(rng, pool_f1)


func _pick_improved_side_wall_tile(rng: RandomNumberGenerator, is_heavy_rift: bool) -> Vector2i:
	var is_clean_spawn: bool = (room_type in [RoomType.SPAWN, RoomType.SHOP] and _current_floor_num == 1)
	if is_heavy_rift:
		var pool_rift: Array[Vector2i] = [
			IMP_WALL_SIDE_RIFT, IMP_WALL_SIDE_RIFT, IMP_WALL_SIDE_FRACTURE,
			IMP_WALL_SIDE_RUST, IMP_WALL_SIDE_CABLES, IMP_WALL_SIDE_RIVET
		]
		return _pick_tile(rng, pool_rift)
	if is_clean_spawn:
		var pool_clean: Array[Vector2i] = [
			IMP_WALL_SIDE_CLEAN, IMP_WALL_SIDE_CLEAN, IMP_WALL_SIDE_RIVET, IMP_WALL_SIDE_VENT
		]
		return _pick_tile(rng, pool_clean)
	if _current_floor_num == 2:
		var pool_f2: Array[Vector2i] = [
			IMP_WALL_SIDE_RIVET, IMP_WALL_SIDE_CABLES, IMP_WALL_SIDE_VENT,
			IMP_WALL_SIDE_RUST, IMP_WALL_SIDE_FRACTURE
		]
		return _pick_tile(rng, pool_f2)
	var pool_f1: Array[Vector2i] = [
		IMP_WALL_SIDE_CLEAN, IMP_WALL_SIDE_CLEAN, IMP_WALL_SIDE_RIVET,
		IMP_WALL_SIDE_VENT, IMP_WALL_SIDE_CABLES
	]
	return _pick_tile(rng, pool_f1)


# ==============================================================================
# SINH VẬT THỂ RẮN TRONG PHÒNG (TĨNH & HOẠT ẢNH 4 FRAME, TẤT ĐỊNH THEO SEED)
# ==============================================================================

func _load_prop_texture(prop_key: StringName) -> Texture2D:
	if _prop_texture_cache.has(prop_key):
		return _prop_texture_cache[prop_key] as Texture2D
	var cfg: Dictionary = PROP_CATALOG.get(prop_key, {})
	var path: String = cfg.get("path", "")
	if path.is_empty() or not ResourceLoader.exists(path):
		return null
	var tex: Texture2D = load(path) as Texture2D
	_prop_texture_cache[prop_key] = tex
	return tex


func _collect_prop_exclusion_points() -> Array[Vector2]:
	var pts: Array[Vector2] = [
		Vector2.ZERO,          # Tâm phòng / Thang máy / Rift Device
		Vector2(-180.0, -80.0) # Thiết bị Data Log
	]
	if player_spawn != null:
		pts.append(player_spawn.position)
	if enemy_spawns != null:
		for child in enemy_spawns.get_children():
			if child is Node2D:
				pts.append((child as Node2D).position)
	if reward_spawns != null:
		for child in reward_spawns.get_children():
			if child is Node2D:
				pts.append((child as Node2D).position)
	return pts


func _collect_obstacle_points() -> Array[Vector2]:
	var pts: Array[Vector2] = []
	var obstacles: Node2D = get_node_or_null("Obstacles") as Node2D
	if obstacles != null:
		for child in obstacles.get_children():
			if child is Node2D:
				pts.append((child as Node2D).position)
	return pts


func _is_prop_position_safe(
	pos: Vector2,
	radius: float,
	placed: Array[Dictionary],
	exclusion_pts: Array[Vector2],
	obstacle_pts: Array[Vector2]
) -> bool:
	# Giữ trong lòng sàn đi được (872x480), tránh tường và 4 góc vát 45°
	if pos.x < -368.0 or pos.x > 368.0 or pos.y < -184.0 or pos.y > 228.0:
		return false
	if (pos.x < -344.0 or pos.x > 344.0) and (pos.y < -156.0 or pos.y > 192.0):
		return false

	# Khoảng cách an toàn tối thiểu tới 4 cửa phòng
	for door_pos in [Vector2(0.0, -256.0), Vector2(0.0, 272.0), Vector2(-442.0, 0.0), Vector2(442.0, 0.0)]:
		if pos.distance_to(door_pos) < PROP_DOORWAY_CLEARANCE:
			return false

	# Khoảng cách an toàn tới Spawn, Data Log (-180,-80), Tâm phòng, Reward
	for pt in exclusion_pts:
		if pos.distance_to(pt) < PROP_POINT_CLEARANCE:
			return false

	# Phòng Boss giữ trống đấu trường trung tâm cho Boss & Rift Device
	if room_type == RoomType.BOSS and pos.length() < 150.0:
		return false

	# Không đè lên cột/vật cản có sẵn của Combat/Elite/Boss Room
	for obs_pt in obstacle_pts:
		if pos.distance_to(obs_pt) < PROP_OBSTACLE_CLEARANCE + radius:
			return false

	# Không chồng lấn lên prop đã đặt trước đó
	for item in placed:
		var other_pos: Vector2 = item["pos"]
		var other_rad: float = item["radius"]
		if pos.distance_to(other_pos) < radius + other_rad + 18.0:
			return false

	return true


func _spawn_station_prop(
	prop_key: StringName,
	pos: Vector2,
	rng: RandomNumberGenerator,
	placed: Array[Dictionary],
	zone_tag: StringName = &"general"
) -> StationProp:
	if props_container == null or not PROP_CATALOG.has(prop_key):
		return null
	var tex: Texture2D = _load_prop_texture(prop_key)
	if tex == null:
		return null
	var cfg: Dictionary = PROP_CATALOG[prop_key]
	var prop := StationProp.new()
	prop.name = "%s_%d" % [String(prop_key), placed.size()]
	prop.position = pos
	var hframes: int = int(cfg["hframes"])
	var fps: float = float(cfg["fps"])
	var is_solid: bool = bool(cfg.get("solid", true))
	var is_alarm: bool = bool(cfg.get("combat_alarm", false))
	var phase: float = rng.randf_range(0.0, 4.0) if hframes > 1 else 0.0
	prop.setup(tex, hframes, fps, phase, is_solid, is_alarm)
	props_container.add_child(prop)
	if is_alarm:
		_alarm_beacons.append(prop)
		prop.set_alarm_active(current_state == RoomState.COMBAT)
	placed.append({
		"node": prop,
		"pos": pos,
		"radius": float(cfg["radius"]),
		"key": prop_key,
		"solid": is_solid,
		"zone": zone_tag
	})
	return prop


func _update_alarm_beacons() -> void:
	var active: bool = (current_state == RoomState.COMBAT)
	for beacon in _alarm_beacons:
		if is_instance_valid(beacon):
			beacon.set_alarm_active(active)


func _world_to_tile(pos: Vector2) -> Vector2i:
	return Vector2i(int(floor(pos.x / 32.0)), int(floor(pos.y / 32.0)))


func _rebuild_room_props() -> void:
	if props_container == null:
		return
	for child in props_container.get_children():
		props_container.remove_child(child)
		child.queue_free()
	_alarm_beacons.clear()
	_active_cover_archetype = CoverArchetype.NONE

	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%s|%d,%d|%d|%d|props" % [
		String(room_id),
		grid_pos.x,
		grid_pos.y,
		_current_floor_num,
		int(room_type)
	])

	var exclusion_pts: Array[Vector2] = _collect_prop_exclusion_points()
	var obstacle_pts: Array[Vector2] = _collect_obstacle_points()
	var placed: Array[Dictionary] = []
	var conn_n: bool = _is_dir_connected(Door.Direction.NORTH)
	var conn_s: bool = _is_dir_connected(Door.Direction.SOUTH)
	var conn_w: bool = _is_dir_connected(Door.Direction.WEST)
	var conn_e: bool = _is_dir_connected(Door.Direction.EAST)

	# 1. ZONE_DOORWAY: gắn đèn alarm_beacon sát khung tường cạnh các cửa đang kết nối (bật khi COMBAT)
	if conn_n:
		_spawn_station_prop(&"alarm_beacon", Vector2(-82.0, -212.0), rng, placed, &"doorway")
		_spawn_station_prop(&"alarm_beacon", Vector2(82.0, -212.0), rng, placed, &"doorway")
	if conn_w:
		_spawn_station_prop(&"alarm_beacon", Vector2(-422.0, -80.0), rng, placed, &"doorway")
	if conn_e:
		_spawn_station_prop(&"alarm_beacon", Vector2(422.0, -80.0), rng, placed, &"doorway")

	# 2. ZONE_PERIMETER: máy móc sát tường trên bệ grate + clutter ngữ cảnh không va chạm
	var perimeter_slots: Array[Vector2] = [
		Vector2(-304.0, -178.0), Vector2(-196.0, -178.0), Vector2(196.0, -178.0), Vector2(304.0, -178.0),
		Vector2(-360.0, -112.0), Vector2(360.0, -112.0), Vector2(-360.0, 128.0), Vector2(360.0, 128.0),
		Vector2(-304.0, 212.0), Vector2(-196.0, 212.0), Vector2(196.0, 212.0), Vector2(304.0, 212.0)
	]
	var perimeter_keys: Array[StringName] = []
	match room_type:
		RoomType.SPAWN:
			perimeter_keys = [&"vending_machine", &"computer_desk", &"server_rack", &"crate_steel", &"crate_open"]
			if _current_floor_num == 2:
				perimeter_keys.append(&"lab_tube")
		RoomType.SHOP:
			perimeter_keys = [&"vending_machine", &"computer_desk", &"server_rack", &"crate_steel", &"barrel_cyan"]
		RoomType.REWARD:
			perimeter_keys = [&"server_rack", &"computer_desk", &"crate_steel", &"barrel_cyan"]
			if _current_floor_num == 2:
				perimeter_keys.append(&"lab_tube")
		RoomType.BOSS:
			perimeter_keys = [&"spark_generator", &"desk_broken", &"barrel_rift", &"barrel_rift", &"crate_damaged"]
		_:
			if _current_floor_num == 1:
				perimeter_keys = [&"server_rack", &"spark_generator", &"crate_steel", &"crate_open"]
			elif _current_floor_num == 2:
				perimeter_keys = [&"lab_tube", &"lab_tube", &"computer_desk", &"server_rack"]
			else:
				perimeter_keys = [&"spark_generator", &"desk_broken", &"barrel_rift", &"crate_damaged"]

	var perimeter_clutter_pool: Array[StringName] = [&"cable_coil", &"steel_plate_debris", &"circuit_scrap", &"vent_leak_cyan"]
	if _current_floor_num == 2:
		perimeter_clutter_pool = [&"pipe_leak_cyan", &"lab_debris", &"vent_leak_cyan", &"cable_coil", &"circuit_scrap"]
	elif _current_floor_num >= 3 or room_type == RoomType.BOSS:
		perimeter_clutter_pool = [&"wire_spark_floor", &"pipe_leak_cyan", &"steel_plate_debris", &"lab_debris", &"circuit_scrap"]

	var p_start: int = rng.randi_range(0, perimeter_slots.size() - 1)
	for pk in perimeter_keys:
		var rad: float = float(PROP_CATALOG[pk]["radius"])
		for i in range(perimeter_slots.size()):
			var slot: Vector2 = perimeter_slots[(p_start + i) % perimeter_slots.size()]
			if _is_prop_position_safe(slot, rad, placed, exclusion_pts, obstacle_pts):
				_spawn_station_prop(pk, slot, rng, placed, &"perimeter")
				# Đặt clutter ngữ cảnh không va chạm cạnh máy móc sát tường
				if rng.randf() < 0.72:
					var cl_key: StringName = perimeter_clutter_pool[rng.randi_range(0, perimeter_clutter_pool.size() - 1)]
					var inward_dir := Vector2(-signf(slot.x) * 30.0, 24.0 if slot.y < 0.0 else -24.0)
					var cl_pos: Vector2 = Vector2(clampf(slot.x + inward_dir.x, -356.0, 356.0), clampf(slot.y + inward_dir.y, -172.0, 216.0))
					_spawn_station_prop(cl_key, cl_pos, rng, placed, &"clutter")
				break
		p_start = (p_start + 3) % perimeter_slots.size()

	# 3. ZONE_CORNER: tinh thể Rift, hố nổ, xác drone, thùng xếp góc (không tạo túi kẹt 1 ô)
	var corner_anchors: Array[Vector2] = [
		Vector2(-332.0, -148.0), Vector2(332.0, -148.0),
		Vector2(-332.0, 176.0), Vector2(332.0, 176.0)
	]
	for idx in range(corner_anchors.size()):
		var c_pos: Vector2 = corner_anchors[idx]
		if _current_floor_num == 1 and room_type != RoomType.BOSS:
			if idx % 2 == 0 and _is_prop_position_safe(c_pos, 20.0, placed, exclusion_pts, obstacle_pts):
				_spawn_station_prop(&"crate_steel" if rng.randf() < 0.6 else &"crate_open", c_pos, rng, placed, &"corner")
		elif _current_floor_num == 2 and room_type != RoomType.BOSS:
			if idx % 2 == 0:
				_spawn_station_prop(&"crystal_rift_small", c_pos, rng, placed, &"clutter")
			elif _is_prop_position_safe(c_pos, 22.0, placed, exclusion_pts, obstacle_pts):
				_spawn_station_prop(&"crate_hazard", c_pos, rng, placed, &"corner")
		else:
			# Tầng 3 & Boss: tinh thể Rift lớn + nhỏ, hố nổ, xác drone
			if _is_prop_position_safe(c_pos, 22.0, placed, exclusion_pts, obstacle_pts):
				_spawn_station_prop(&"crystal_rift", c_pos, rng, placed, &"corner")
			var near_in := c_pos + Vector2(-signf(c_pos.x) * 34.0, -signf(c_pos.y) * 20.0)
			_spawn_station_prop(&"crystal_rift_small" if idx % 2 == 0 else &"blast_crater", near_in, rng, placed, &"clutter")
			if idx == 1 or idx == 2:
				var wreck_pos := c_pos + Vector2(-signf(c_pos.x) * 62.0, 0.0)
				_spawn_station_prop(&"drone_wreck", wreck_pos, rng, placed, &"clutter")

	# 4. ZONE_COVER_RING: Archetype che chắn chiến thuật cho Combat / Elite (cách nhau >= 3 ô)
	if room_type in [RoomType.COMBAT, RoomType.ELITE]:
		var archetypes: Array[CoverArchetype] = [
			CoverArchetype.FOUR_PILLAR,
			CoverArchetype.TWIN_BARRICADE,
			CoverArchetype.CENTER_SPLIT
		]
		_active_cover_archetype = archetypes[rng.randi_range(0, archetypes.size() - 1)]
		var canister_key: StringName = &"barrel_cyan" if _current_floor_num == 1 else (&"barrel_orange" if _current_floor_num == 2 else &"barrel_rift")
		var cover_clusters: Array[Dictionary] = []
		match _active_cover_archetype:
			CoverArchetype.FOUR_PILLAR:
				cover_clusters = [
					{"pos": Vector2(-248.0, -96.0), "main": &"crate_hazard", "barrel_off": Vector2(34.0, 0.0)},
					{"pos": Vector2(248.0, -96.0), "main": &"crate_hazard", "barrel_off": Vector2(-34.0, 0.0)},
					{"pos": Vector2(-248.0, 112.0), "main": &"barricade", "barrel_off": Vector2(44.0, 0.0)},
					{"pos": Vector2(248.0, 112.0), "main": &"barricade", "barrel_off": Vector2(-44.0, 0.0)},
				]
			CoverArchetype.TWIN_BARRICADE:
				cover_clusters = [
					{"pos": Vector2(-232.0, -80.0), "main": &"barricade", "barrel_off": Vector2(46.0, 0.0)},
					{"pos": Vector2(232.0, -80.0), "main": &"barricade", "barrel_off": Vector2(-46.0, 0.0)},
					{"pos": Vector2(-232.0, 96.0), "main": &"barricade", "barrel_off": Vector2(46.0, 0.0)},
					{"pos": Vector2(232.0, 96.0), "main": &"barricade", "barrel_off": Vector2(-46.0, 0.0)},
				]
			CoverArchetype.CENTER_SPLIT:
				cover_clusters = [
					{"pos": Vector2(-256.0, -88.0), "main": &"barricade", "barrel_off": Vector2(44.0, 0.0)},
					{"pos": Vector2(256.0, 96.0), "main": &"barricade", "barrel_off": Vector2(-44.0, 0.0)},
					{"pos": Vector2(-128.0, 128.0), "main": &"crate_hazard", "barrel_off": Vector2(-34.0, 0.0)},
					{"pos": Vector2(128.0, -112.0), "main": &"crate_hazard", "barrel_off": Vector2(34.0, 0.0)},
				]

		var barrels_placed: int = 0
		for cl in cover_clusters:
			var main_key: StringName = cl["main"]
			var main_pos: Vector2 = cl["pos"]
			var main_rad: float = float(PROP_CATALOG[main_key]["radius"])
			if _is_prop_position_safe(main_pos, main_rad, placed, exclusion_pts, obstacle_pts):
				_spawn_station_prop(main_key, main_pos, rng, placed, &"cover")
				if barrels_placed < 3:
					var b_pos: Vector2 = main_pos + (cl["barrel_off"] as Vector2)
					if _is_prop_position_safe(b_pos, 16.0, placed, exclusion_pts, obstacle_pts):
						_spawn_station_prop(canister_key, b_pos, rng, placed, &"cover")
						barrels_placed += 1

	# 5. BOSS ROOM: tối đa 4 cột pillar_bollard đối xứng (cách tường >= 3 ô, cách nhau >= 5 ô)
	elif room_type == RoomType.BOSS:
		var boss_pillars: Array[Vector2] = [
			Vector2(-256.0, -112.0), Vector2(256.0, -112.0),
			Vector2(-256.0, 128.0), Vector2(256.0, 128.0)
		]
		for bp in boss_pillars:
			if _is_prop_position_safe(bp, 16.0, placed, exclusion_pts, obstacle_pts):
				_spawn_station_prop(&"pillar_bollard", bp, rng, placed, &"cover")


# ==============================================================================
# KIỂM ĐỊNH BỐ CỤC TỰ ĐỘNG (BFS THÔNG THOÁNG >= 2 Ô, ĐỆM CỬA 3x3, TRẦN PHÁT SÁNG LÕI)
# ==============================================================================

func _build_blocked_tile_map() -> Dictionary:
	var blocked: Dictionary = {}
	# 4 góc vát bát giác 45° (ô tam giác chêm biên ngoài)
	for c in [Vector2i(-14, -7), Vector2i(13, -7), Vector2i(-14, 7), Vector2i(13, 7)]:
		blocked[c] = true
	# Vật cản có sẵn trong Obstacles
	var obstacles: Node2D = get_node_or_null("Obstacles") as Node2D
	if obstacles != null:
		for child in obstacles.get_children():
			if child is Node2D:
				var t: Vector2i = _world_to_tile((child as Node2D).position)
				blocked[t] = true
	# Prop rắn (solid = true) trong Props
	if props_container != null:
		for child in props_container.get_children():
			if child is StationProp and (child as StationProp).solid:
				var t: Vector2i = _world_to_tile((child as StationProp).position)
				blocked[t] = true
	return blocked


func _is_2x2_clear(origin: Vector2i, blocked: Dictionary) -> bool:
	for dy in range(2):
		for dx in range(2):
			var c := Vector2i(origin.x + dx, origin.y + dy)
			if c.x < FLOOR_MIN_X or c.x > FLOOR_MAX_X or c.y < FLOOR_MIN_Y or c.y > FLOOR_MAX_Y:
				return false
			if blocked.has(c):
				return false
	return true


func _run_2tile_bfs(blocked: Dictionary, conn_n: bool, conn_s: bool, conn_w: bool, conn_e: bool) -> bool:
	var start := Vector2i(-1, -1)
	if not _is_2x2_clear(start, blocked):
		start = Vector2i(0, 0)
	if not _is_2x2_clear(start, blocked):
		return false

	var visited: Dictionary = {start: true}
	var queue: Array[Vector2i] = [start]
	var head: int = 0
	var dirs: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	while head < queue.size():
		var cur: Vector2i = queue[head]
		head += 1
		for d in dirs:
			var nxt: Vector2i = cur + d
			if not visited.has(nxt) and _is_2x2_clear(nxt, blocked):
				visited[nxt] = true
				queue.append(nxt)

	var targets: Array[Vector2i] = []
	if conn_n:
		targets.append(Vector2i(-1, FLOOR_MIN_Y))
	if conn_s:
		targets.append(Vector2i(-1, FLOOR_MAX_Y - 1))
	if conn_w:
		targets.append(Vector2i(FLOOR_MIN_X, -1))
	if conn_e:
		targets.append(Vector2i(FLOOR_MAX_X - 1, -1))

	for t in targets:
		if not visited.has(t):
			return false
	return true


func _validate_room_layout(conn_n: bool, conn_s: bool, conn_w: bool, conn_e: bool) -> void:
	# 1. Đảm bảo ZERO solid prop trong vùng đệm cửa 3x3
	var doorway_clear: bool = true
	if props_container != null:
		for child in props_container.get_children():
			if child is StationProp and (child as StationProp).solid:
				var cell: Vector2i = _world_to_tile((child as StationProp).position)
				if _classify_cell_zone(cell, conn_n, conn_s, conn_w, conn_e) == SpatialZone.DOORWAY:
					props_container.remove_child(child)
					child.queue_free()
					doorway_clear = false

	# 2. Kiểm định BFS thông thoáng >= 2 ô từ tâm tới mọi cửa kết nối; tự gỡ prop chắn nếu kẹt
	var blocked: Dictionary = _build_blocked_tile_map()
	var bfs_ok: bool = _run_2tile_bfs(blocked, conn_n, conn_s, conn_w, conn_e)
	if not bfs_ok and props_container != null:
		for child in props_container.get_children():
			if child is StationProp and (child as StationProp).solid:
				props_container.remove_child(child)
				child.queue_free()
				blocked = _build_blocked_tile_map()
				bfs_ok = _run_2tile_bfs(blocked, conn_n, conn_s, conn_w, conn_e)
				if bfs_ok:
					break

	# 3. Trần <= 5% ô phát sáng trong ZONE_COMBAT_CORE
	var core_total: int = 0
	var core_glow: int = 0
	if floor_tile_layer != null:
		var glow_cells: Array[Vector2i] = []
		for y in range(-3, 4):
			for x in range(-6, 6):
				var cell := Vector2i(x, y)
				if _classify_cell_zone(cell, conn_n, conn_s, conn_w, conn_e) != SpatialZone.COMBAT_CORE:
					continue
				core_total += 1
				var src: int = floor_tile_layer.get_cell_source_id(cell)
				var atlas: Vector2i = floor_tile_layer.get_cell_atlas_coords(cell)
				var is_glow: bool = (src == SRC_WALLS and atlas in WALL_STEEL_RIFT_TILES) or (src == SRC_FLOORS and (atlas in FLOOR_RIFT_TILES or (atlas.x in [2, 3] and atlas.y in [2, 3])))
				if is_glow:
					core_glow += 1
					glow_cells.append(cell)
		var max_glow: int = int(floor(float(core_total) * 0.05))
		while core_glow > max_glow and not glow_cells.is_empty():
			var fix_cell: Vector2i = glow_cells.pop_back()
			_set_tile_safe(floor_tile_layer, fix_cell, SRC_FLOORS, FLOOR_BASE_TILES[0])
			core_glow -= 1

	var solid_count: int = 0
	var clutter_count: int = 0
	if props_container != null:
		for child in props_container.get_children():
			if child is StationProp:
				if (child as StationProp).solid:
					solid_count += 1
				else:
					clutter_count += 1

	last_layout_validation = {
		"bfs_ok": bfs_ok,
		"doorway_clear": doorway_clear,
		"core_glow_ratio": float(core_glow) / float(maxi(1, core_total)),
		"cover_archetype": CoverArchetype.keys()[_active_cover_archetype],
		"solid_prop_count": solid_count,
		"clutter_count": clutter_count,
		"alarm_beacon_count": _alarm_beacons.size()
	}


# ==============================================================================
# QUẢN LÝ TRẠNG THÁI & TÍN HIỆU
# ==============================================================================

func _on_state_changed(old_state: RoomState, new_state: RoomState) -> void:
	_update_ui()
	_update_alarm_beacons()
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
