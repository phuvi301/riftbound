class_name RiftDevice
extends Node2D
## Thiết bị phong ấn Vết nứt Rift (Người C - Milestone M2).
## Mục tiêu kết thúc lượt chơi: Sau khi diệt Boss / thỏa mãn điều kiện thử,
## người chơi tương tác để phong ấn Rift và hoàn thành game.

signal rift_sealed()

enum State {
	LOCKED,
	UNLOCKED,
	SEALED
}

@export var current_state: State = State.LOCKED:
	set(val):
		current_state = val
		_update_visuals()

const TEX_LOCKED: Texture2D = preload("res://assets/sprites/environment/rift_device_locked.png")
const TEX_UNLOCKED: Texture2D = preload("res://assets/sprites/environment/rift_device_unlocked.png")
const TEX_SEALED: Texture2D = preload("res://assets/sprites/environment/rift_device_sealed.png")

@onready var trigger_area: Area2D = $TriggerArea
@onready var device_sprite: Sprite2D = $DeviceSprite
@onready var lbl_prompt: WorldPrompt = $LblPrompt
@onready var anim_timer: Timer = $Timer

var _player_nearby: Node2D = null


func _ready() -> void:
	trigger_area.body_entered.connect(_on_body_entered)
	trigger_area.body_exited.connect(_on_body_exited)
	_update_visuals()


func unlock_device() -> void:
	if not NetworkManager.is_host:
		return
	if NetworkManager.connection_state != NetworkManager.ConnectionState.DISCONNECTED and multiplayer.multiplayer_peer != null:
		rpc("_rpc_sync_unlocked")
	else:
		_rpc_sync_unlocked()


@rpc("authority", "call_local", "reliable")
func _rpc_sync_unlocked() -> void:
	if current_state != State.SEALED:
		current_state = State.UNLOCKED


func apply_synced_state(unlocked: bool, sealed: bool) -> void:
	if sealed:
		current_state = State.SEALED
	elif unlocked:
		current_state = State.UNLOCKED
	else:
		current_state = State.LOCKED


func _unhandled_input(event: InputEvent) -> void:
	if current_state != State.UNLOCKED or _player_nearby == null:
		return

	if event.is_action_pressed("interact") or (event is InputEventKey and event.pressed and event.keycode == KEY_E):
		_seal_rift()


func _seal_rift() -> void:
	# Cả Host hoặc Client tương tác đều kích hoạt đồng bộ qua mạng
	if NetworkManager.is_host:
		_execute_seal()
	else:
		rpc_id(1, "_rpc_request_seal")


@rpc("any_peer", "call_remote", "reliable")
func _rpc_request_seal() -> void:
	if NetworkManager.is_host and current_state == State.UNLOCKED:
		_execute_seal()


func _execute_seal() -> void:
	if NetworkManager.connection_state != NetworkManager.ConnectionState.DISCONNECTED and multiplayer.multiplayer_peer != null:
		rpc("_rpc_sync_sealed")
	else:
		_rpc_sync_sealed()


@rpc("authority", "call_local", "reliable")
func _rpc_sync_sealed() -> void:
	AudioManager.play_sfx("rift_seal")
	current_state = State.SEALED
	rift_sealed.emit()


func _update_visuals() -> void:
	if not is_inside_tree():
		return

	match current_state:
		State.LOCKED:
			if device_sprite:
				device_sprite.texture = TEX_LOCKED
			lbl_prompt.set_prompt("THIẾT BỊ PHONG ẤN RIFT\n[BỊ KHÓA - CẦN HẠ BOSS]", WorldPrompt.ACCENT_LOCKED)
			lbl_prompt.visible = (_player_nearby != null)
		State.UNLOCKED:
			if device_sprite:
				device_sprite.texture = TEX_UNLOCKED
			lbl_prompt.set_prompt("THIẾT BỊ SẴN SÀNG!\n[E] PHONG ẤN RIFT", WorldPrompt.ACCENT_GOLD)
			lbl_prompt.visible = (_player_nearby != null)
		State.SEALED:
			if device_sprite:
				device_sprite.texture = TEX_SEALED
			lbl_prompt.set_prompt("RIFT ĐÃ ĐƯỢC PHONG ẤN!", WorldPrompt.ACCENT_READY)
			lbl_prompt.visible = true


func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player") or body is CharacterBody2D:
		if body.get("peer_id") == NetworkManager.local_peer_id:
			_player_nearby = body
			lbl_prompt.visible = true


func _on_body_exited(body: Node2D) -> void:
	if body == _player_nearby:
		_player_nearby = null
		lbl_prompt.visible = (current_state == State.SEALED)
