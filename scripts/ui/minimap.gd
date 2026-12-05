class_name Minimap
extends Control
## Bản đồ thu nhỏ (Minimap) cho Người C (Milestone M3).
## Hiển thị: Phòng Dungeon, Vị trí bản thân & đồng đội (mũi tên khác màu),
## Kẻ địch (chấm đỏ), và hỗ trợ mở rộng/thu nhỏ bằng phím M.

const COMPACT_SIZE: Vector2 = Vector2(200, 200)
const EXPANDED_SIZE: Vector2 = Vector2(540, 540)
const ROOM_WORLD_SIZE: Vector2 = Vector2(896.0, 576.0)
const COMPACT_ROOM_SIZE: float = 28.0
const COMPACT_GRID_STEP: float = 46.0
const COMPACT_MIN_ROOM_SIZE: float = 14.0
const EXPANDED_ROOM_SIZE: float = 56.0
const EXPANDED_GRID_STEP: float = 92.0
const EXPANDED_MIN_ROOM_SIZE: float = 24.0
const FRAME_BORDER_RATIO: float = 0.05
const MINIMAP_FRAME_TEX: Texture2D = preload("res://assets/sprites/ui/hud/minimap_frame.png")

const COL_OUTLINE := Color("#0b0f14")
const COL_CORRIDOR := Color("#4ee8ff")
const COL_CORRIDOR_DIM := Color("#2a7e94")
const COL_CURRENT_BORDER := Color("#00f5ff")
const COL_CURRENT_FILL := Color("#0d5c66")
const COL_COMBAT_BORDER := Color("#ff2255")
const COL_COMBAT_FILL := Color("#451422")
const COL_CLEARED_BORDER := Color("#7492b0")
const COL_CLEARED_FILL := Color("#354a61")
const COL_UNVISITED_BORDER := Color("#4d5a70")
const COL_UNVISITED_FILL := Color("#1f2736")
const COL_ELITE_BORDER := Color("#ff3898")
const COL_ELITE_FILL := Color("#2c2240")
const COL_ELITE_BRACKET := Color("#ffe135")
const COL_SHOP_BORDER := Color("#ffcf40")
const COL_SHOP_FILL := Color("#3b2d12")
const COL_BOSS_BORDER := Color("#ff2e88")
const COL_BOSS_FILL := Color("#38152d")
const COL_SKULL_LIGHT := Color("#ffb8d0")
const COL_SKULL_EYE := Color("#240c1a")

var is_expanded: bool = false
var _rooms_container: Node2D = null
var _players_container: Node2D = null
var _enemies_container: Node2D = null

@onready var frame_art: TextureRect = get_node_or_null("FrameArt")
@onready var map_canvas: Control = get_node_or_null("MapCanvas")
@onready var lbl_hint: Label = get_node_or_null("LblHint")


func _ready() -> void:
	clip_contents = true
	if map_canvas != null:
		map_canvas.clip_contents = true
		if not map_canvas.draw.is_connected(_on_map_canvas_draw):
			map_canvas.draw.connect(_on_map_canvas_draw)
	_apply_mode_layout()


func setup(rooms_node: Node2D, players_node: Node2D, enemies_node: Node2D) -> void:
	_rooms_container = rooms_node
	_players_container = players_node
	_enemies_container = enemies_node


func _process(_delta: float) -> void:
	if map_canvas != null:
		map_canvas.queue_redraw()
	else:
		queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_M:
		toggle_expand()
		get_viewport().set_input_as_handled()


func toggle_expand() -> void:
	is_expanded = not is_expanded
	_apply_mode_layout()


func _apply_mode_layout() -> void:
	var vp_size: Vector2 = get_viewport_rect().size
	if vp_size == Vector2.ZERO:
		vp_size = Vector2(1280, 720)

	if is_expanded:
		# Mở rộng ra giữa màn hình
		size = EXPANDED_SIZE
		position = (vp_size - EXPANDED_SIZE) * 0.5
		if lbl_hint:
			lbl_hint.text = "BẢN ĐỒ TẦNG (MỞ RỘNG)  |  [M] Thu nhỏ"
	else:
		# Thu gọn ở góc trên bên phải
		size = COMPACT_SIZE
		position = Vector2(vp_size.x - COMPACT_SIZE.x - 16.0, 16.0)
		if lbl_hint:
			lbl_hint.text = "[M] Mở rộng"

	if frame_art != null:
		frame_art.modulate = Color(1, 1, 1, 0.96 if is_expanded else 0.92)

	# Căn khung vẽ bên trong đúng phần tối của minimap_frame.png và phía trên LblHint
	var inset: float = maxf(10.0, roundf(size.x * FRAME_BORDER_RATIO))
	var hint_h: float = 20.0 if is_expanded else 16.0
	if map_canvas != null:
		map_canvas.offset_left = inset
		map_canvas.offset_top = inset
		map_canvas.offset_right = -inset
		map_canvas.offset_bottom = -(inset + hint_h)
		map_canvas.queue_redraw()
	if lbl_hint != null:
		lbl_hint.offset_left = inset
		lbl_hint.offset_right = -inset
		lbl_hint.offset_top = -(inset + hint_h)
		lbl_hint.offset_bottom = -inset


func _draw() -> void:
	# Dự phòng khi không có node FrameArt / MapCanvas trong scene
	if frame_art == null:
		if MINIMAP_FRAME_TEX != null:
			draw_texture_rect(MINIMAP_FRAME_TEX, Rect2(Vector2.ZERO, size), false, Color(1, 1, 1, 0.96 if is_expanded else 0.92))
		else:
			var bg_color := Color(0.03, 0.04, 0.07, 0.88) if is_expanded else Color(0.03, 0.04, 0.07, 0.75)
			draw_rect(Rect2(Vector2.ZERO, size), bg_color, true)
			draw_rect(Rect2(Vector2.ZERO, size), Color(0.25, 0.55, 0.8, 0.9), false, 2.0)
	if map_canvas == null:
		_draw_map_contents(self, size)


func _on_map_canvas_draw() -> void:
	if map_canvas != null:
		_draw_map_contents(map_canvas, map_canvas.size)


func _draw_map_contents(canvas: Control, canvas_size: Vector2) -> void:
	var rooms: Array[RoomBase] = _collect_rooms()
	if rooms.is_empty():
		return

	var base_room: float = EXPANDED_ROOM_SIZE if is_expanded else COMPACT_ROOM_SIZE
	var base_step: float = EXPANDED_GRID_STEP if is_expanded else COMPACT_GRID_STEP
	var min_room: float = EXPANDED_MIN_ROOM_SIZE if is_expanded else COMPACT_MIN_ROOM_SIZE
	var pad: float = 14.0 if is_expanded else 8.0
	var px: float = 2.0 if is_expanded else 1.0

	var min_g := Vector2(INF, INF)
	var max_g := Vector2(-INF, -INF)
	for room in rooms:
		min_g.x = minf(min_g.x, float(room.grid_pos.x))
		min_g.y = minf(min_g.y, float(room.grid_pos.y))
		max_g.x = maxf(max_g.x, float(room.grid_pos.x))
		max_g.y = maxf(max_g.y, float(room.grid_pos.y))

	# Tự động thu nhỏ room_px & grid_step để toàn bộ phòng nằm gọn trong vùng tối của khung
	var usable := Vector2(maxf(canvas_size.x - pad * 2.0, 32.0), maxf(canvas_size.y - pad * 2.0, 32.0))
	var grid_span: Vector2 = max_g - min_g
	var base_w: float = grid_span.x * base_step + base_room + px * 2.0
	var base_h: float = grid_span.y * base_step + base_room + px * 2.0
	var fit_scale: float = minf(1.0, minf(usable.x / maxf(base_w, 1.0), usable.y / maxf(base_h, 1.0)))

	var room_px: float = maxf(min_room, floorf(base_room * fit_scale * 0.5) * 2.0)
	var min_step: float = room_px + (8.0 if is_expanded else 6.0)
	var grid_step: float = maxf(min_step, floorf(base_step * fit_scale))

	var total_w: float = grid_span.x * grid_step + room_px + px * 2.0
	var total_h: float = grid_span.y * grid_step + room_px + px * 2.0
	var fits_all: bool = (total_w <= usable.x + 1.0 and total_h <= usable.y + 1.0)

	var current_room: RoomBase = _find_player_room(rooms)
	var focus_grid: Vector2 = (min_g + max_g) * 0.5
	if not fits_all and not is_expanded and current_room != null:
		focus_grid = Vector2(current_room.grid_pos)

	var center_offset: Vector2 = (canvas_size * 0.5).round()
	var scale_ratio: float = clampf(room_px / base_room, 0.65, 1.0)

	# 1. Vẽ hành lang nối màu cyan mảnh giữa các phòng
	for room in rooms:
		_draw_room_corridors(canvas, room, focus_grid, center_offset, grid_step, room_px)

	# 2. Vẽ từng phòng theo phong cách pixel HUD (minimap_panel.png)
	for room in rooms:
		var is_current: bool = (room == current_room)
		_draw_room(canvas, room, focus_grid, center_offset, grid_step, room_px, is_current)

	# 3. Vẽ Kẻ địch còn sống bằng chấm đỏ
	if _enemies_container:
		for enemy in _enemies_container.get_children():
			if not (enemy is Node2D) or not is_instance_valid(enemy) or enemy.is_queued_for_deletion():
				continue
			if not (enemy is BaseEnemy or enemy.is_in_group("enemies")):
				continue
			if enemy.has_method("is_dead") and enemy.is_dead():
				continue
			var dmg: Damageable = enemy.get_node_or_null("Damageable")
			if dmg == null or dmg.is_dead:
				continue
			var enemy_map_pos: Vector2 = _world_to_grid_map(enemy.global_position, rooms, focus_grid, center_offset, grid_step, room_px)
			var dot_radius: float = (3.5 if is_expanded else 2.2) * scale_ratio
			canvas.draw_circle(enemy_map_pos, maxf(1.5, dot_radius), Color("#FF2A55"))

	# 4. Vẽ Người chơi bằng mũi tên / điểm sáng trong phòng
	if _players_container:
		for p in _players_container.get_children():
			if p is CharacterBody2D and is_instance_valid(p):
				_draw_player_arrow(canvas, p, rooms, focus_grid, center_offset, grid_step, room_px, scale_ratio)


func _collect_rooms() -> Array[RoomBase]:
	var result: Array[RoomBase] = []
	if _rooms_container:
		for child in _rooms_container.get_children():
			if child is RoomBase and is_instance_valid(child):
				result.append(child as RoomBase)
	return result


func _find_player_room(rooms: Array[RoomBase]) -> RoomBase:
	var p_pos: Vector2 = _get_local_player_pos()
	var best_room: RoomBase = null
	var best_dist_sq: float = INF
	for room in rooms:
		var d_sq: float = room.global_position.distance_squared_to(p_pos)
		if d_sq < best_dist_sq:
			best_dist_sq = d_sq
			best_room = room
	return best_room


func _draw_room_corridors(canvas: Control, room: RoomBase, focus_grid: Vector2, center_offset: Vector2, grid_step: float, room_px: float) -> void:
	if not room.doors_container:
		return
	var from_center: Vector2 = _grid_to_map(Vector2(room.grid_pos), focus_grid, center_offset, grid_step)
	var thickness: float = 3.0 if is_expanded else 2.0
	var half_r: float = room_px * 0.5
	var corridor_col: Color = COL_CORRIDOR if room.current_state != RoomBase.RoomState.UNVISITED else COL_CORRIDOR_DIM

	for child in room.doors_container.get_children():
		if not (child is Door and child.is_connected_door):
			continue
		var dir_vec := Vector2.ZERO
		match child.direction:
			Door.Direction.NORTH:
				dir_vec = Vector2.UP
			Door.Direction.SOUTH:
				dir_vec = Vector2.DOWN
			Door.Direction.EAST:
				dir_vec = Vector2.RIGHT
			Door.Direction.WEST:
				dir_vec = Vector2.LEFT
		if dir_vec == Vector2.ZERO:
			continue
		var p0: Vector2 = (from_center + dir_vec * half_r).round()
		var p1: Vector2 = (from_center + dir_vec * (grid_step * 0.5)).round()
		canvas.draw_line(p0, p1, corridor_col, thickness, false)


func _draw_room(canvas: Control, room: RoomBase, focus_grid: Vector2, center_offset: Vector2, grid_step: float, room_px: float, is_current: bool) -> void:
	var center: Vector2 = _grid_to_map(Vector2(room.grid_pos), focus_grid, center_offset, grid_step).round()
	var half: float = floorf(room_px * 0.5)
	var top_left := Vector2(center.x - half, center.y - half)
	var px: float = 2.0 if is_expanded else 1.0

	var border_col: Color = COL_UNVISITED_BORDER
	var fill_col: Color = COL_UNVISITED_FILL

	if room.room_type == RoomBase.RoomType.BOSS:
		border_col = COL_BOSS_BORDER
		fill_col = COL_BOSS_FILL
	elif room.room_type == RoomBase.RoomType.ELITE:
		border_col = COL_ELITE_BORDER
		fill_col = COL_ELITE_FILL
	elif room.room_type == RoomBase.RoomType.SHOP or room.room_type == RoomBase.RoomType.REWARD:
		border_col = COL_SHOP_BORDER
		fill_col = COL_SHOP_FILL
	elif room.current_state == RoomBase.RoomState.COMBAT or (room.room_type == RoomBase.RoomType.COMBAT and room.current_state == RoomBase.RoomState.UNVISITED):
		border_col = COL_COMBAT_BORDER
		fill_col = COL_COMBAT_FILL
	elif room.current_state == RoomBase.RoomState.CLEARED or room.room_type == RoomBase.RoomType.SPAWN:
		border_col = COL_CLEARED_BORDER
		fill_col = COL_CLEARED_FILL

	if is_current:
		border_col = COL_CURRENT_BORDER
		if room.room_type != RoomBase.RoomType.BOSS and room.room_type != RoomBase.RoomType.ELITE:
			fill_col = COL_CURRENT_FILL

	# Khung ngoài tối 1px bo góc pixel (cắt 4 góc)
	_draw_pixel_rounded_box(canvas, top_left - Vector2(px, px), Vector2(room_px + px * 2.0, room_px + px * 2.0), px, COL_OUTLINE)
	# Viền màu chính bo góc pixel
	_draw_pixel_rounded_box(canvas, top_left, Vector2(room_px, room_px), px, border_col)
	# Viền bóng tối bên trong tạo độ sâu
	var inset_border: float = px * 2.0
	canvas.draw_rect(Rect2(top_left + Vector2(inset_border, inset_border), Vector2(room_px - inset_border * 2.0, room_px - inset_border * 2.0)), COL_OUTLINE, true)
	# Nền màu phòng bên trong
	var inset_fill: float = px * 3.0
	var inner_span: float = maxf(2.0, room_px - inset_fill * 2.0)
	canvas.draw_rect(Rect2(top_left + Vector2(inset_fill, inset_fill), Vector2(inner_span, inner_span)), fill_col, true)

	# Chi tiết đặc trưng theo loại phòng (giống minimap_panel.png)
	if room.room_type == RoomBase.RoomType.ELITE:
		var bracket_span: float = room_px - (inset_fill + px) * 2.0
		if bracket_span >= 4.0:
			_draw_corner_brackets(canvas, top_left + Vector2(inset_fill + px, inset_fill + px), bracket_span, px, COL_ELITE_BRACKET)
	elif room.room_type == RoomBase.RoomType.BOSS:
		_draw_boss_skull(canvas, center, px, inner_span)
	elif room.room_type == RoomBase.RoomType.SHOP or room.room_type == RoomBase.RoomType.REWARD:
		_draw_shop_diamond(canvas, center, px, inner_span)


func _draw_pixel_rounded_box(canvas: Control, pos: Vector2, box_size: Vector2, corner: float, col: Color) -> void:
	canvas.draw_rect(Rect2(pos.x + corner, pos.y, box_size.x - corner * 2.0, box_size.y), col, true)
	canvas.draw_rect(Rect2(pos.x, pos.y + corner, box_size.x, box_size.y - corner * 2.0), col, true)


func _draw_corner_brackets(canvas: Control, pos: Vector2, span: float, px: float, col: Color) -> void:
	var arm: float = minf(maxf(px * 2.0, floorf(span * 0.25)), floorf(span * 0.4))
	var right: float = pos.x + span
	var bottom: float = pos.y + span
	# Góc trên-trái
	canvas.draw_rect(Rect2(pos.x, pos.y, arm, px), col, true)
	canvas.draw_rect(Rect2(pos.x, pos.y, px, arm), col, true)
	# Góc trên-phải
	canvas.draw_rect(Rect2(right - arm, pos.y, arm, px), col, true)
	canvas.draw_rect(Rect2(right - px, pos.y, px, arm), col, true)
	# Góc dưới-trái
	canvas.draw_rect(Rect2(pos.x, bottom - px, arm, px), col, true)
	canvas.draw_rect(Rect2(pos.x, bottom - arm, px, arm), col, true)
	# Góc dưới-phải
	canvas.draw_rect(Rect2(right - arm, bottom - px, arm, px), col, true)
	canvas.draw_rect(Rect2(right - px, bottom - arm, px, arm), col, true)


func _draw_boss_skull(canvas: Control, center: Vector2, px: float, inner_span: float) -> void:
	var s: float = minf(maxf(1.5, px * 1.1), maxf(1.0, inner_span / 7.5))
	# Hộp sọ
	canvas.draw_rect(Rect2(center.x - s * 3.0, center.y - s * 3.0, s * 6.0, s * 4.0), COL_SKULL_LIGHT, true)
	canvas.draw_rect(Rect2(center.x - s * 2.0, center.y - s * 4.0, s * 4.0, s * 1.0), COL_SKULL_LIGHT, true)
	# Hàm dưới & răng
	canvas.draw_rect(Rect2(center.x - s * 2.0, center.y + s * 1.0, s * 4.0, s * 2.0), COL_SKULL_LIGHT, true)
	canvas.draw_rect(Rect2(center.x - s * 1.0, center.y + s * 2.0, s * 0.8, s * 1.2), COL_SKULL_EYE, true)
	canvas.draw_rect(Rect2(center.x + s * 0.3, center.y + s * 2.0, s * 0.8, s * 1.2), COL_SKULL_EYE, true)
	# Hốc mắt
	canvas.draw_rect(Rect2(center.x - s * 2.1, center.y - s * 1.6, s * 1.4, s * 1.6), COL_SKULL_EYE, true)
	canvas.draw_rect(Rect2(center.x + s * 0.7, center.y - s * 1.6, s * 1.4, s * 1.6), COL_SKULL_EYE, true)


func _draw_shop_diamond(canvas: Control, center: Vector2, px: float, inner_span: float) -> void:
	var s: float = minf(maxf(2.0, px * 1.6), maxf(1.2, inner_span / 3.8))
	var pts := PackedVector2Array([
		center + Vector2(0, -s * 1.6),
		center + Vector2(s * 1.4, 0),
		center + Vector2(0, s * 1.6),
		center + Vector2(-s * 1.4, 0),
	])
	canvas.draw_colored_polygon(pts, COL_SHOP_BORDER)


func _draw_player_arrow(canvas: Control, player: CharacterBody2D, rooms: Array[RoomBase], focus_grid: Vector2, center_offset: Vector2, grid_step: float, room_px: float, scale_ratio: float) -> void:
	var p_pos: Vector2 = _world_to_grid_map(player.global_position, rooms, focus_grid, center_offset, grid_step, room_px)
	var p_peer_id: int = int(player.get("peer_id"))
	var is_self: bool = (p_peer_id == NetworkManager.local_peer_id)

	# Bản thân = Vàng sáng / Cyan nổi bật, Đồng đội = Cam
	var arrow_color: Color = Color("#FFE135") if is_self else Color("#FF9F00")
	var outline_color: Color = COL_OUTLINE

	var angle: float = 0.0
	var weapon_pivot: Node2D = player.get_node_or_null("WeaponPivot")
	if weapon_pivot:
		angle = weapon_pivot.rotation
	elif player.velocity.length_squared() > 10.0:
		angle = player.velocity.angle()

	var arrow_size: float = (6.5 if is_expanded else 4.2) * scale_ratio
	var tip := Vector2(arrow_size * 1.35, 0).rotated(angle) + p_pos
	var left_wing := Vector2(-arrow_size * 0.85, -arrow_size * 0.78).rotated(angle) + p_pos
	var notch := Vector2(-arrow_size * 0.35, 0).rotated(angle) + p_pos
	var right_wing := Vector2(-arrow_size * 0.85, arrow_size * 0.78).rotated(angle) + p_pos

	var points := PackedVector2Array([tip, left_wing, notch, right_wing])
	canvas.draw_colored_polygon(points, arrow_color)
	canvas.draw_polyline(PackedVector2Array([tip, left_wing, notch, right_wing, tip]), outline_color, 1.2, false)


func _get_local_player_pos() -> Vector2:
	if _players_container:
		for p in _players_container.get_children():
			if p is CharacterBody2D and is_instance_valid(p) and p.get("peer_id") == NetworkManager.local_peer_id:
				return p.global_position
	return Vector2.ZERO


func _grid_to_map(grid_pos: Vector2, focus_grid: Vector2, center_offset: Vector2, grid_step: float) -> Vector2:
	return (grid_pos - focus_grid) * grid_step + center_offset


func _world_to_grid_map(world_pos: Vector2, rooms: Array[RoomBase], focus_grid: Vector2, center_offset: Vector2, grid_step: float, room_px: float) -> Vector2:
	var nearest: RoomBase = null
	var best_d_sq: float = INF
	for room in rooms:
		var d_sq: float = room.global_position.distance_squared_to(world_pos)
		if d_sq < best_d_sq:
			best_d_sq = d_sq
			nearest = room
	if nearest == null:
		return center_offset
	var room_center: Vector2 = _grid_to_map(Vector2(nearest.grid_pos), focus_grid, center_offset, grid_step)
	var rel: Vector2 = world_pos - nearest.global_position
	var inner_half: float = maxf(3.0, room_px * 0.28)
	var room_world_size: Vector2 = nearest.get_room_world_size() if nearest.has_method("get_room_world_size") else ROOM_WORLD_SIZE
	var norm := Vector2(
		clampf(rel.x / maxf(1.0, room_world_size.x * 0.5), -1.0, 1.0),
		clampf(rel.y / maxf(1.0, room_world_size.y * 0.5), -1.0, 1.0)
	)
	return room_center + norm * inner_half
