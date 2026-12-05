class_name Pickup
extends Area2D
## Vật phẩm nhặt trong trận: HP Cell, Shield Cell, Scrap Cache, Scrap.

enum PickupKind {
	HP_CELL,
	SHIELD_CELL,
	SCRAP_CACHE,
	SCRAP,
}

@export var kind: PickupKind = PickupKind.SCRAP:
	set(val):
		kind = val
		if is_inside_tree():
			_apply_visual()

@export var value: float = 10.0

@onready var sprite: Sprite2D = $Sprite2D

var _bob_time: float = 0.0
var _base_y: float = 0.0

const TEXTURES := {
	PickupKind.HP_CELL: preload("res://assets/sprites/items/hp_cell.png"),
	PickupKind.SHIELD_CELL: preload("res://assets/sprites/items/shield_cell.png"),
	PickupKind.SCRAP_CACHE: preload("res://assets/sprites/items/scrap_cache.png"),
	PickupKind.SCRAP: preload("res://assets/sprites/items/scrap.png"),
}


func _ready() -> void:
	_base_y = sprite.position.y
	_apply_visual()
	body_entered.connect(_on_body_entered)


func _process(delta: float) -> void:
	_bob_time += delta * 3.5
	sprite.position.y = _base_y + sin(_bob_time) * 2.0


func _apply_visual() -> void:
	if sprite != null and TEXTURES.has(kind):
		sprite.texture = TEXTURES[kind]


func _on_body_entered(body: Node2D) -> void:
	if not (body is Player):
		return
	var p: Player = body as Player
	if p.damageable.is_dead:
		return

	match kind:
		PickupKind.HP_CELL:
			if p.damageable.current_hp >= p.damageable.max_hp:
				return
			p.damageable.heal(value if value > 0.0 else 25.0)
		PickupKind.SHIELD_CELL:
			p.add_max_armor(2)
			p.damageable.heal(value if value > 0.0 else 10.0)
		PickupKind.SCRAP_CACHE:
			p.add_scrap(int(value) if value > 0.0 else 25)
		PickupKind.SCRAP:
			p.add_scrap(int(value) if value > 0.0 else 5)

	var audio_mgr := get_node_or_null("/root/AudioManager")
	if audio_mgr != null and audio_mgr.has_method("play_sfx"):
		audio_mgr.play_sfx("coin_collect", 0.0, randf_range(0.95, 1.08))

	queue_free()
