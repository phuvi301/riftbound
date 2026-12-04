class_name Door
extends Node2D
## Đại diện cho một cửa ra vào của phòng.
## Hỗ trợ 4 hướng: North, South, East, West.
## Trạng thái: LOCKED (khóa chặn) và OPEN (mở cho đi qua).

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

@export var direction: Direction = Direction.NORTH
@export var is_locked: bool = false:
	set(val):
		is_locked = val
		_update_door_state()

@onready var trigger_area: Area2D = $TriggerArea
@onready var static_collider: CollisionShape2D = $StaticBody2D/CollisionShape2D
@onready var visual_rect: ColorRect = $VisualRect
@onready var label: Label = $Label

var _is_transitioning: bool = false
var is_connected_door: bool = true


func _ready() -> void:
	trigger_area.body_entered.connect(_on_trigger_body_entered)
	_update_door_state()


func set_connected(connected: bool) -> void:
	is_connected_door = connected
	if not is_inside_tree():
		return
	if not is_connected_door:
		if static_collider:
			static_collider.set_deferred("disabled", false)
		if trigger_area:
			trigger_area.set_deferred("monitoring", false)
		if visual_rect:
			visual_rect.color = Color(0.15, 0.18, 0.24, 1)
		if label:
			label.visible = false
	else:
		if trigger_area:
			trigger_area.set_deferred("monitoring", true)
		if label:
			label.visible = true
		_update_door_state()


func lock() -> void:
	if not is_connected_door:
		return
	if not is_locked:
		AudioManager.play_sfx("door_lock")
	is_locked = true


func unlock() -> void:
	if not is_connected_door:
		return
	if is_locked:
		AudioManager.play_sfx("door_open")
	is_locked = false


func _update_door_state() -> void:
	if not is_inside_tree() or not is_connected_door:
		return

	if static_collider:
		# Khi khóa thì bật vật cản chặn đường
		static_collider.set_deferred("disabled", not is_locked)

	if visual_rect:
		visual_rect.color = Color("#FF2A55") if is_locked else Color("#00E676")

	if label:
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
