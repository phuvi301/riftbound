class_name Elevator
extends Node2D
## Thang máy chuyển tầng (Người C - Milestone M2).
## Cho phép người chơi di chuyển giữa Tầng 1 -> Tầng 2 -> Tầng 3.

signal floor_transition_triggered(target_floor: int)

@export var target_floor: int = 2
@export var is_active: bool = true:
	set(val):
		is_active = val
		_update_visuals()

const TEX_ACTIVE: Texture2D = preload("res://assets/sprites/environment/elevator_active.png")
const TEX_LOCKED: Texture2D = preload("res://assets/sprites/environment/elevator_locked.png")

@onready var trigger_area: Area2D = $TriggerArea
@onready var platform_sprite: Sprite2D = $PlatformSprite
@onready var lbl_prompt: WorldPrompt = $LblPrompt

var _player_in_zone: Node2D = null


func _ready() -> void:
	trigger_area.body_entered.connect(_on_body_entered)
	trigger_area.body_exited.connect(_on_body_exited)
	_update_visuals()


func _unhandled_input(event: InputEvent) -> void:
	if not is_active or _player_in_zone == null:
		return

	if event.is_action_pressed("interact") or (event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_E):
		_trigger_transition()


func _trigger_transition() -> void:
	# Chỉ Host mới có quyền kích hoạt chuyển tầng chính thức qua mạng
	if NetworkManager.is_host:
		AudioManager.play_sfx("elevator")
		floor_transition_triggered.emit(target_floor)
	else:
		lbl_prompt.set_prompt("Chờ Host kích hoạt thang máy...", WorldPrompt.ACCENT_GOLD)


func _update_visuals() -> void:
	if not is_inside_tree():
		return

	if platform_sprite:
		platform_sprite.texture = TEX_ACTIVE if is_active else TEX_LOCKED

	if lbl_prompt:
		if is_active:
			lbl_prompt.set_prompt("THANG MÁY TẦNG %d\n[E] Kích hoạt" % target_floor, WorldPrompt.ACCENT_CYAN)
		else:
			lbl_prompt.set_prompt("THANG MÁY [KHÓA]", WorldPrompt.ACCENT_LOCKED)
		lbl_prompt.visible = is_active and (_player_in_zone != null)


func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player") or body is CharacterBody2D:
		if body.get("peer_id") == NetworkManager.local_peer_id:
			_player_in_zone = body
			_update_visuals()


func _on_body_exited(body: Node2D) -> void:
	if body == _player_in_zone:
		_player_in_zone = null
		lbl_prompt.visible = false
