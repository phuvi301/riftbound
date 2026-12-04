class_name Minimap
extends Control
## Bản đồ thu nhỏ (Minimap) cho Người C (Milestone M3).
## Hiển thị: Phòng Dungeon, Vị trí bản thân & đồng đội (mũi tên khác màu),
## Kẻ địch (chấm đỏ), và hỗ trợ mở rộng/thu nhỏ bằng phím M.

const COMPACT_SIZE: Vector2 = Vector2(230, 165)
const EXPANDED_SIZE: Vector2 = Vector2(760, 520)
const COMPACT_SCALE: float = 0.038
const EXPANDED_SCALE: float = 0.095
const ROOM_WORLD_SIZE: Vector2 = Vector2(1280.0, 720.0)

var is_expanded: bool = false
var _rooms_container: Node2D = null
var _players_container: Node2D = null
var _enemies_container: Node2D = null

@onready var lbl_hint: Label = $LblHint


func _ready() -> void:
	clip_contents = true
	_apply_mode_layout()


func setup(rooms_node: Node2D, players_node: Node2D, enemies_node: Node2D) -> void:
	_rooms_container = rooms_node
	_players_container = players_node
	_enemies_container = enemies_node


func _process(_delta: float) -> void:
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


func _draw() -> void:
	# 1. Vẽ nền Minimap
	var bg_color := Color(0.03, 0.04, 0.07, 0.88) if is_expanded else Color(0.03, 0.04, 0.07, 0.75)
	draw_rect(Rect2(Vector2.ZERO, size), bg_color, true)
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.25, 0.55, 0.8, 0.9), false, 2.0)

	var map_scale: float = EXPANDED_SCALE if is_expanded else COMPACT_SCALE
	var focus_world_pos: Vector2 = _get_focus_world_pos()
	var center_offset: Vector2 = size * 0.5

	# 2. Vẽ hành lang nối & các Phòng Dungeon
	if _rooms_container:
		for child in _rooms_container.get_children():
			if child is RoomBase:
				_draw_room_corridors(child, focus_world_pos, center_offset, map_scale)
		for child in _rooms_container.get_children():
			if child is RoomBase:
				_draw_room(child, focus_world_pos, center_offset, map_scale)

	# 3. Vẽ Kẻ địch còn sống bằng chấm đỏ (bỏ qua xác chết Sprite2D / node không phải enemy)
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
			var enemy_map_pos: Vector2 = _world_to_map(enemy.global_position, focus_world_pos, center_offset, map_scale)
			var dot_radius: float = 4.5 if is_expanded else 3.0
			draw_circle(enemy_map_pos, dot_radius, Color("#FF2A55"))

	# 4. Vẽ Người chơi bằng mũi tên khác màu
	if _players_container:
		for p in _players_container.get_children():
			if p is CharacterBody2D and is_instance_valid(p):
				_draw_player_arrow(p, focus_world_pos, center_offset, map_scale)


func _draw_room_corridors(room: RoomBase, focus_pos: Vector2, center_offset: Vector2, map_scale: float) -> void:
	if not room.doors_container:
		return
	var corridor_color := Color(0.24, 0.42, 0.58, 0.95)
	var half_room: Vector2 = ROOM_WORLD_SIZE * 0.5
	var thickness: float = maxf(3.0, 140.0 * map_scale)
	for child in room.doors_container.get_children():
		if child is Door and child.is_connected_door:
			var p0: Vector2 = room.global_position
			var p1: Vector2 = p0
			match child.direction:
				Door.Direction.NORTH:
					p0.y -= half_room.y
					p1.y -= 450.0
				Door.Direction.SOUTH:
					p0.y += half_room.y
					p1.y += 450.0
				Door.Direction.EAST:
					p0.x += half_room.x
					p1.x += 700.0
				Door.Direction.WEST:
					p0.x -= half_room.x
					p1.x -= 700.0
			var m0: Vector2 = _world_to_map(p0, focus_pos, center_offset, map_scale)
			var m1: Vector2 = _world_to_map(p1, focus_pos, center_offset, map_scale)
			draw_line(m0, m1, corridor_color, thickness)


func _draw_room(room: RoomBase, focus_pos: Vector2, center_offset: Vector2, map_scale: float) -> void:
	var room_map_pos: Vector2 = _world_to_map(room.global_position, focus_pos, center_offset, map_scale)
	var room_map_size: Vector2 = ROOM_WORLD_SIZE * map_scale
	var rect := Rect2(room_map_pos - room_map_size * 0.5, room_map_size)

	# Màu phòng theo trạng thái / loại phòng
	var fill_color := Color(0.12, 0.16, 0.22, 0.9)
	if room.current_state == RoomBase.RoomState.COMBAT:
		fill_color = Color(0.35, 0.1, 0.14, 0.92)
	elif room.current_state == RoomBase.RoomState.CLEARED:
		fill_color = Color(0.16, 0.24, 0.30, 0.9)

	if room.room_type == RoomBase.RoomType.SPAWN:
		fill_color = Color(0.08, 0.24, 0.32, 0.9)
	elif room.room_type == RoomBase.RoomType.SHOP:
		fill_color = Color(0.30, 0.25, 0.08, 0.9)
	elif room.room_type == RoomBase.RoomType.BOSS:
		fill_color = Color(0.32, 0.08, 0.30, 0.92)
	elif room.room_type == RoomBase.RoomType.ELITE:
		fill_color = Color(0.32, 0.16, 0.08, 0.9)

	draw_rect(rect, fill_color, true)
	draw_rect(rect, Color(0.35, 0.5, 0.65, 0.8), false, 1.0)


func _draw_player_arrow(player: CharacterBody2D, focus_pos: Vector2, center_offset: Vector2, map_scale: float) -> void:
	var p_pos: Vector2 = _world_to_map(player.global_position, focus_pos, center_offset, map_scale)
	var p_peer_id: int = int(player.get("peer_id"))
	var is_self: bool = (p_peer_id == NetworkManager.local_peer_id)

	# Màu mũi tên: Bản thân = Cyan sáng (#00E5FF), Người chơi khác = Vàng Cam (#FF9F00)
	var arrow_color: Color = Color("#00E5FF") if is_self else Color("#FF9F00")
	var outline_color: Color = Color.WHITE if is_self else Color(0.2, 0.1, 0.0, 1.0)

	# Lấy góc hướng ngắm của người chơi
	var angle: float = 0.0
	var weapon_pivot: Node2D = player.get_node_or_null("WeaponPivot")
	if weapon_pivot:
		angle = weapon_pivot.rotation
	elif player.velocity.length_squared() > 10.0:
		angle = player.velocity.angle()

	var arrow_size: float = 9.0 if is_expanded else 6.5

	# Hình tam giác mũi tên nhọn hướng theo góc `angle`
	var tip := Vector2(arrow_size * 1.3, 0).rotated(angle) + p_pos
	var left_wing := Vector2(-arrow_size * 0.8, -arrow_size * 0.75).rotated(angle) + p_pos
	var notch := Vector2(-arrow_size * 0.35, 0).rotated(angle) + p_pos
	var right_wing := Vector2(-arrow_size * 0.8, arrow_size * 0.75).rotated(angle) + p_pos

	var points := PackedVector2Array([tip, left_wing, notch, right_wing])
	draw_colored_polygon(points, arrow_color)
	draw_polyline(PackedVector2Array([tip, left_wing, notch, right_wing, tip]), outline_color, 1.2, true)


func _get_focus_world_pos() -> Vector2:
	if is_expanded and _rooms_container and _rooms_container.get_child_count() > 0:
		# Khi mở rộng, căn giữa theo tổng thể các phòng của tầng
		var min_pos := Vector2(INF, INF)
		var max_pos := Vector2(-INF, -INF)
		for child in _rooms_container.get_children():
			if child is RoomBase:
				min_pos.x = minf(min_pos.x, child.global_position.x)
				min_pos.y = minf(min_pos.y, child.global_position.y)
				max_pos.x = maxf(max_pos.x, child.global_position.x)
				max_pos.y = maxf(max_pos.y, child.global_position.y)
		if min_pos.x != INF:
			return (min_pos + max_pos) * 0.5

	# Ở chế độ thu gọn, bám theo vị trí bản thân
	if _players_container:
		for p in _players_container.get_children():
			if p is CharacterBody2D and p.get("peer_id") == NetworkManager.local_peer_id:
				return p.global_position

	return Vector2.ZERO


func _world_to_map(world_pos: Vector2, focus_pos: Vector2, center_offset: Vector2, map_scale: float) -> Vector2:
	return (world_pos - focus_pos) * map_scale + center_offset
