class_name StationProp
extends StaticBody2D
## Vật thể trang trí / vật cản rắn hoặc mảnh vỡ nền (không va chạm) trong phòng trạm Asterion.
## Hỗ trợ ảnh tĩnh (hframes = 1), spritesheet ngang 4 frame (hframes = 4),
## chế độ không va chạm (solid = false) cho clutter sàn, và chế độ đèn báo động khi COMBAT.

@export var sprite_texture: Texture2D = null
@export var hframes_count: int = 1
@export var anim_fps: float = 6.0
@export var anim_phase: float = 0.0
@export var solid: bool = true
@export var combat_alarm_mode: bool = false
@export var col_size_override: Vector2 = Vector2.ZERO
@export var col_offset_override: Vector2 = Vector2.ZERO

var _sprite: Sprite2D = null
var _collider: CollisionShape2D = null
var _shadow: Polygon2D = null
var _anim_timer: float = 0.0
var _alarm_active: bool = false
var _initialized: bool = false


func _ready() -> void:
	_apply_collision_flags()
	if not _initialized:
		_build_visuals_and_collider()


## Cấu hình nhanh prop khi sinh bằng code trong RoomBase.
func setup(
	tex: Texture2D,
	p_hframes: int = 1,
	p_fps: float = 6.0,
	p_phase: float = 0.0,
	p_solid: bool = true,
	p_combat_alarm: bool = false,
	p_col_size: Vector2 = Vector2.ZERO,
	p_col_offset: Vector2 = Vector2.ZERO
) -> void:
	sprite_texture = tex
	hframes_count = maxi(1, p_hframes)
	anim_fps = maxf(0.1, p_fps)
	anim_phase = maxf(0.0, p_phase)
	solid = p_solid
	combat_alarm_mode = p_combat_alarm
	col_size_override = p_col_size
	col_offset_override = p_col_offset
	if is_inside_tree():
		_apply_collision_flags()
		_build_visuals_and_collider()


## Bật/tắt chế độ nhấp nháy báo động cho alarm_beacon cạnh cửa (COMBAT -> bật, CLEARED -> tắt).
func set_alarm_active(active: bool) -> void:
	_alarm_active = active
	if not combat_alarm_mode or _sprite == null:
		return
	if _alarm_active and hframes_count > 1:
		set_process(true)
	else:
		set_process(false)
		_sprite.frame = 0


func _apply_collision_flags() -> void:
	if solid:
		collision_layer = 1
		collision_mask = 0
		if not is_in_group("nav_obstacles"):
			add_to_group("nav_obstacles")
	else:
		collision_layer = 0
		collision_mask = 0
		if is_in_group("nav_obstacles"):
			remove_from_group("nav_obstacles")


func _build_visuals_and_collider() -> void:
	_initialized = true
	if sprite_texture == null:
		return

	var tex_size: Vector2 = sprite_texture.get_size()
	var frame_w: float = maxf(8.0, tex_size.x / float(maxi(1, hframes_count)))
	var frame_h: float = maxf(8.0, tex_size.y)

	if solid:
		z_index = 0
		# Bóng đổ hình elip tối nhẹ dưới chân vật thể rắn
		if _shadow == null:
			_shadow = Polygon2D.new()
			_shadow.name = "GroundShadow"
			_shadow.z_index = -1
			_shadow.color = Color(0.0, 0.0, 0.0, 0.34)
			add_child(_shadow)
		_shadow.visible = true
		_shadow.polygon = _make_ellipse_points(frame_w * 0.48, maxf(4.0, frame_h * 0.16), Vector2(0.0, -2.0))
	else:
		# Clutter nền không va chạm: nằm dưới nhân vật, không bóng đổ, không collider
		z_index = -1
		if _shadow != null:
			_shadow.visible = false
		if _collider != null:
			_collider.queue_free()
			_collider = null

	# Sprite: neo đáy với vật thể rắn để Y-Sort chuẩn 3/4, căn giữa với clutter sàn
	if _sprite == null:
		_sprite = Sprite2D.new()
		_sprite.name = "Sprite2D"
		_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		add_child(_sprite)
	_sprite.texture = sprite_texture
	_sprite.hframes = maxi(1, hframes_count)
	_sprite.vframes = 1
	_sprite.offset = Vector2(0.0, -frame_h * 0.5) if solid else Vector2.ZERO

	if hframes_count > 1:
		var frame_dur: float = 1.0 / anim_fps
		var total_dur: float = frame_dur * float(hframes_count)
		_anim_timer = fmod(anim_phase, total_dur)
		if combat_alarm_mode and not _alarm_active:
			_sprite.frame = 0
			set_process(false)
		else:
			_sprite.frame = int(floor(_anim_timer / frame_dur)) % hframes_count
			set_process(true)
	else:
		_sprite.frame = 0
		set_process(false)

	# Collider chân đế chỉ tạo cho vật thể rắn (solid = true)
	if solid:
		var col_size: Vector2 = col_size_override
		if col_size == Vector2.ZERO:
			var col_w: float = maxf(12.0, round(frame_w * 0.82))
			var col_h: float = clampf(round(frame_h * 0.34), 10.0, 14.0)
			col_size = Vector2(col_w, col_h)
		var col_pos: Vector2 = col_offset_override
		if col_pos == Vector2.ZERO:
			col_pos = Vector2(0.0, -col_size.y * 0.5 - 1.0)
		if _collider == null:
			_collider = CollisionShape2D.new()
			_collider.name = "CollisionShape2D"
			add_child(_collider)
		var rect_shape := RectangleShape2D.new()
		rect_shape.size = col_size
		_collider.shape = rect_shape
		_collider.position = col_pos


func _process(delta: float) -> void:
	if _sprite == null or hframes_count <= 1:
		return
	if combat_alarm_mode and not _alarm_active:
		_sprite.frame = 0
		set_process(false)
		return
	var frame_dur: float = 1.0 / anim_fps
	_anim_timer += delta
	if _anim_timer >= frame_dur * float(hframes_count):
		_anim_timer = fmod(_anim_timer, frame_dur * float(hframes_count))
	_sprite.frame = int(floor(_anim_timer / frame_dur)) % hframes_count


func _make_ellipse_points(rx: float, ry: float, center: Vector2, segments: int = 12) -> PackedVector2Array:
	var pts := PackedVector2Array()
	pts.resize(segments)
	for i in range(segments):
		var angle: float = (TAU * float(i)) / float(segments)
		pts[i] = center + Vector2(cos(angle) * rx, sin(angle) * ry)
	return pts
