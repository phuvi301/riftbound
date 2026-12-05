class_name Projectile
extends Area2D
## Đạn bắn từ vũ khí (Area2D). Tự hủy khi va chạm tường hoặc mục tiêu hợp lệ.

@export var max_lifetime: float = 3.0

var direction: Vector2 = Vector2.RIGHT
var speed: float = 700.0
var damage: float = 12.0
var team: StringName = &"player"
var is_crit: bool = false
var piercing: bool = false
var chain_lightning: bool = false
var visual_only: bool = false
var hit_id: int = 0

var _lifetime_timer: float = 0.0
var _has_hit: bool = false


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	area_entered.connect(_on_area_entered)
	if hit_id == 0:
		hit_id = get_instance_id()


func setup(pos: Vector2, dir: Vector2, proj_speed: float, proj_damage: float, attacker_team: StringName = &"player") -> void:
	global_position = pos
	direction = dir.normalized()
	rotation = direction.angle()
	speed = proj_speed
	damage = proj_damage
	team = attacker_team
	reset_physics_interpolation()


func _physics_process(delta: float) -> void:
	global_position += direction * speed * delta
	_lifetime_timer += delta
	if _lifetime_timer >= max_lifetime:
		queue_free()


func _on_body_entered(body: Node2D) -> void:
	if _try_damage_node(body):
		return
	# Va chạm tường/vật cản (Layer 1: Environment)
	if body is StaticBody2D or body is TileMapLayer:
		VfxOneShot.spawn(get_tree(), &"hit_impact", global_position, rotation, 0.65)
		queue_free()


func _on_area_entered(area: Area2D) -> void:
	_try_damage_node(area)


func _try_damage_node(target: Node) -> bool:
	if _has_hit and not piercing:
		return false

	var damageable: Damageable = target.get_node_or_null("Damageable") as Damageable
	if damageable == null and target.get_parent() != null:
		damageable = target.get_parent().get_node_or_null("Damageable") as Damageable

	if damageable == null:
		return false

	if visual_only:
		if damageable.team != team:
			VfxOneShot.spawn(get_tree(), &"hit_impact", global_position, rotation, 0.75)
			if not piercing:
				_has_hit = true
				queue_free()
			return true
		return false

	var hit_info: Dictionary = {
		"amount": damage,
		"team": team,
		"is_crit": is_crit,
		"hit_id": hit_id,
		"knockback": direction * 80.0,
	}

	if damageable.take_damage(hit_info):
		VfxOneShot.spawn(get_tree(), &"hit_impact", global_position, rotation, 0.75)
		if chain_lightning:
			_trigger_chain_lightning(target, damageable)
		if not piercing:
			_has_hit = true
			queue_free()
		return true

	return false


func _trigger_chain_lightning(primary_target: Node, primary_dmg: Damageable) -> void:
	var candidates: Array[Damageable] = []
	for node: Node in get_tree().get_nodes_in_group("damageable"):
		var d: Damageable = node as Damageable
		if d == null or d == primary_dmg or d.is_dead or d.team == team:
			continue
		var parent_2d: Node2D = d.get_parent() as Node2D
		if parent_2d == null:
			continue
		if parent_2d.global_position.distance_to(global_position) <= 95.0:
			candidates.append(d)

	var chained: int = 0
	for d: Damageable in candidates:
		if chained >= 2:
			break
		var p2d: Node2D = d.get_parent() as Node2D
		if p2d != null:
			VfxOneShot.spawn(get_tree(), &"chain_spark", p2d.global_position, 0.0, 0.85)
		d.take_damage({
			"amount": maxf(1.0, damage * 0.5),
			"team": team,
			"is_crit": false,
			"hit_id": hit_id + 1000 + chained,
			"knockback": Vector2.ZERO,
		})
		chained += 1
