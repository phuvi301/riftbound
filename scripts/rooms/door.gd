class_name Door
extends Node2D
## Đại diện cho một cửa cổng ra vào của phòng.
## Hỗ trợ 4 hướng: North/South (cổng ngang) và East/West (cổng dọc dựng thẳng).
## Hoạt ảnh 4 frame: frame 0 = Đóng/Khóa, frame 1-2 = Đang mở/đóng, frame 3 = Mở hoàn toàn.

enum Direction {
	NORTH,
	SOUTH,
	EAST,
	WEST
}

enum State {
	LOCKED,
	OPEN
}

signal door_traversed(direction: int, player: Node2D)
signal gate_animation_finished(is_open: bool)

const FRAME_COUNT: int = 4
const FRAME_CLOSED: int = 0
const FRAME_OPEN: int = 3
const ANIM_FRAME_DURATION: float = 0.09

const BARRIER_SIZE_H := Vector2(128.0, 48.0)
const TRIGGER_SIZE_H := Vector2(100.0, 48.0)
const BARRIER_SIZE_V := Vector2(48.0, 128.0)
const TRIGGER_SIZE_V := Vector2(48.0, 100.0)

const GATE_H_PATHS: Array[String] = [
	"res://assets/sprites/environment/gates/horizontal/gate_h_tier1_sheet.png",
	"res://assets/sprites/environment/gates/horizontal/gate_h_tier2_sheet.png",
	"res://assets/sprites/environment/gates/horizontal/gate_h_tier3_sheet.png",
	"res://assets/sprites/environment/gates/horizontal/gate_h_tier4_sheet.png",
]
const GATE_V_PATHS: Array[String] = [
	"res://assets/sprites/environment/gates/vertical/gate_v_tier1_sheet.png",
	"res://assets/sprites/environment/gates/vertical/gate_v_tier2_sheet.png",
	"res://assets/sprites/environment/gates/vertical/gate_v_tier3_sheet.png",
	"res://assets/sprites/environment/gates/vertical/gate_v_tier4_sheet.png",
]

const GATE_H_TEXTURES: Array[Texture2D] = [
	preload("res://assets/sprites/environment/gates/horizontal/gate_h_tier1_sheet.png"),
	preload("res://assets/sprites/environment/gates/horizontal/gate_h_tier2_sheet.png"),
	preload("res://assets/sprites/environment/gates/horizontal/gate_h_tier3_sheet.png"),
	preload("res://assets/sprites/environment/gates/horizontal/gate_h_tier4_sheet.png"),
]
const GATE_V_TEXTURES: Array[Texture2D] = [
	preload("res://assets/sprites/environment/gates/vertical/gate_v_tier1_sheet.png"),
	preload("res://assets/sprites/environment/gates/vertical/gate_v_tier2_sheet.png"),
	preload("res://assets/sprites/environment/gates/vertical/gate_v_tier3_sheet.png"),
	preload("res://assets/sprites/environment/gates/vertical/gate_v_tier4_sheet.png"),
]

@export var direction: Direction = Direction.NORTH:
	set(val):
		direction = val
		if is_inside_tree():
			_apply_orientation()
			_apply_gate_texture()

@export_range(1, 4) var gate_tier: int = 1:
	set(val):
		gate_tier = clampi(val, 1, 4)
		if is_inside_tree():
			_apply_gate_texture()

@export var is_locked: bool = false:
	set(val):
		var changed: bool = (is_locked != val)
		is_locked = val
		if not _changing_via_action and changed:
			_update_door_state(false)

@onready var trigger_area: Area2D = $TriggerArea
@onready var trigger_collider: CollisionShape2D = $TriggerArea/CollisionShape2D
@onready var static_collider: CollisionShape2D = $StaticBody2D/CollisionShape2D
@onready var door_sprite: Sprite2D = $DoorSprite
@onready var label: Label = get_node_or_null("Label") as Label

var _is_transitioning: bool = false
var is_connected_door: bool = true
var _current_frame: int = FRAME_OPEN
var _target_frame: int = FRAME_OPEN
var _anim_timer: float = 0.0
var _is_animating: bool = false
var _using_animated_sheet: bool = false
var _changing_via_action: bool = false


## Quy đổi tầng & loại phòng sang cấp độ biến dạng cổng (1..4).
static func resolve_tier(floor_num: int, is_boss_room: bool = false) -> int:
	if is_boss_room or floor_num >= 4:
		return 4
	return clampi(floor_num, 1, 3)


func _ready() -> void:
	set_process(false)
	trigger_area.body_entered.connect(_on_trigger_body_entered)
	if label:
		label.visible = false
	_apply_orientation()
	_apply_gate_texture()
	set_connected(is_connected_door)


func _process(delta: float) -> void:
	if not _is_animating:
		set_process(false)
		return
	_anim_timer += delta
	while _anim_timer >= ANIM_FRAME_DURATION and _is_animating:
		_anim_timer -= ANIM_FRAME_DURATION
		if _current_frame < _target_frame:
			_current_frame += 1
		elif _current_frame > _target_frame:
			_current_frame -= 1
		_apply_sprite_frame()
		if _current_frame == _target_frame:
			_is_animating = false
			set_process(false)
			gate_animation_finished.emit(not is_locked)


func is_vertical() -> bool:
	return direction == Direction.EAST or direction == Direction.WEST


func is_animating() -> bool:
	return _is_animating


func get_current_frame() -> int:
	return _current_frame


func get_sheet_path() -> String:
	var idx: int = clampi(gate_tier - 1, 0, 3)
	return GATE_V_PATHS[idx] if is_vertical() else GATE_H_PATHS[idx]


## Cấu hình cấp độ cổng theo tầng hiện tại và có phải phòng Boss hay không.
func configure_theme(floor_num: int, is_boss_room: bool = false) -> void:
	gate_tier = resolve_tier(floor_num, is_boss_room)


func set_tier(tier: int) -> void:
	gate_tier = clampi(tier, 1, 4)


func set_connected(connected: bool) -> void:
	is_connected_door = connected
	if not is_inside_tree():
		return
	if not is_connected_door:
		_stop_animation()
		_current_frame = FRAME_CLOSED
		_target_frame = FRAME_CLOSED
		if static_collider:
			static_collider.set_deferred("disabled", false)
		if trigger_area:
			trigger_area.set_deferred("monitoring", false)
		if door_sprite:
			door_sprite.frame = FRAME_CLOSED
			door_sprite.visible = false
		if label:
			label.visible = false
	else:
		if trigger_area:
			trigger_area.set_deferred("monitoring", true)
		if door_sprite:
			door_sprite.visible = true
		_apply_orientation()
		_apply_gate_texture()
		_update_door_state(false)


func lock() -> void:
	if not is_connected_door:
		return
	if is_locked:
		if not _is_animating and _current_frame != FRAME_CLOSED:
			_update_door_state(false)
		return
	if is_inside_tree() and AudioManager != null:
		AudioManager.play_sfx("door_lock")
	_changing_via_action = true
	is_locked = true
	_changing_via_action = false
	_update_door_state(true)


func unlock() -> void:
	if not is_connected_door:
		return
	if not is_locked:
		if not _is_animating and _current_frame != FRAME_OPEN:
			_update_door_state(false)
		return
	if is_inside_tree() and AudioManager != null:
		AudioManager.play_sfx("door_open")
	_changing_via_action = true
	is_locked = false
	_changing_via_action = false
	_update_door_state(true)


func _apply_orientation() -> void:
	# Cổng Đông/Tây dùng sprite dọc dựng thẳng (không xoay 90°); xoay kích thước collider theo hướng cửa
	rotation = 0.0
	var vertical: bool = is_vertical()
	var barrier_size: Vector2 = BARRIER_SIZE_V if vertical else BARRIER_SIZE_H
	var trigger_size: Vector2 = TRIGGER_SIZE_V if vertical else TRIGGER_SIZE_H

	if static_collider != null:
		var b_shape := RectangleShape2D.new()
		b_shape.size = barrier_size
		static_collider.shape = b_shape
	if trigger_collider != null:
		var t_shape := RectangleShape2D.new()
		t_shape.size = trigger_size
		trigger_collider.shape = t_shape


func _get_sheet_texture() -> Texture2D:
	var idx: int = clampi(gate_tier - 1, 0, 3)
	return GATE_V_TEXTURES[idx] if is_vertical() else GATE_H_TEXTURES[idx]


func _apply_gate_texture() -> void:
	if door_sprite == null:
		return
	door_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var sheet_tex: Texture2D = _get_sheet_texture()
	if sheet_tex != null:
		_using_animated_sheet = true
		door_sprite.texture = sheet_tex
		door_sprite.hframes = FRAME_COUNT
		door_sprite.vframes = 1
		_apply_sprite_frame()


func _apply_sprite_frame() -> void:
	if door_sprite == null:
		return
	if _using_animated_sheet:
		door_sprite.frame = clampi(_current_frame, FRAME_CLOSED, FRAME_OPEN)


func _stop_animation() -> void:
	_is_animating = false
	_anim_timer = 0.0
	set_process(false)


func _start_frame_animation(target: int) -> void:
	_target_frame = clampi(target, FRAME_CLOSED, FRAME_OPEN)
	if not _using_animated_sheet or _current_frame == _target_frame:
		_current_frame = _target_frame
		_stop_animation()
		_apply_sprite_frame()
		return
	_anim_timer = 0.0
	_is_animating = true
	set_process(true)


func _update_door_state(animate: bool = false) -> void:
	if not is_inside_tree() or not is_connected_door:
		return

	if static_collider:
		# Khi khóa thì bật vật cản chặn đường
		static_collider.set_deferred("disabled", not is_locked)

	var desired_frame: int = FRAME_CLOSED if is_locked else FRAME_OPEN
	if animate and _using_animated_sheet:
		_start_frame_animation(desired_frame)
	else:
		_stop_animation()
		_current_frame = desired_frame
		_target_frame = desired_frame
		_apply_sprite_frame()

	if label and label.visible:
		var dir_str: String = Direction.keys()[direction]
		label.text = "%s [%s]" % [dir_str, "KHÓA" if is_locked else "MỞ"]


func _on_trigger_body_entered(body: Node2D) -> void:
	if is_locked or _is_transitioning:
		return
	if body.is_in_group("player") or body is CharacterBody2D:
		_is_transitioning = true
		door_traversed.emit(direction, body)
		await get_tree().create_timer(0.4).timeout
		_is_transitioning = false
