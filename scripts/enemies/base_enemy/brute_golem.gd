extends BaseEnemy
class_name BruteGolem
## Brute Golem: chậm, máu và giáp cao. Đòn lao gồm 4 bước khớp `golem_attack.png` (10 khung):
## WINDUP (1-3, tụ lực khóa hướng) -> CHARGE (4-6, lao thẳng) -> IMPACT (7-8, dậm mạnh + hitbox nổ) -> RECOVERY (9-10).

@export_group("Brute")
@export var telegraph_time: float = 0.375
@export var dash_time: float = 0.375
@export var impact_time: float = 0.25
## Tốc độ phát animation 10 khung (8 FPS => windup 0.375s, charge 0.375s, impact 0.25s, recovery 0.25s, tổng 1.25s).
@export var attack_anim_fps: float = 8.0
@export var dash_speed: float = 430.0
@export var hit_knockback: float = 260.0
@export var impact_knockback: float = 320.0
## Độ dịch hitbox về phía trước ở pha dậm (impact) để khớp tay đập của sprite.
@export var impact_hitbox_offset: float = 10.0

var _dash_dir: Vector2 = Vector2.RIGHT
var _charge_hit_id: int = 0
var _impact_hit_id: int = 0
var _hit_targets: Dictionary[int, bool] = {}
var _charge_started: bool = false

@onready var hitbox: Area2D = get_node_or_null("AttackHitbox")
@onready var hurtbox: Area2D = get_node_or_null("Hurtbox")


func _get_redrawn_fps_overrides() -> Dictionary:
	return {"attack": attack_anim_fps}


func _ready() -> void:
	super()
	if uses_redrawn_sprites():
		var windup_p := get_redrawn_phase_window("attack", "windup")
		var charge_p := get_redrawn_phase_window("attack", "charge")
		var impact_p := get_redrawn_phase_window("attack", "impact")
		if not windup_p.is_empty():
			telegraph_time = float(windup_p["end_time"])
		if not charge_p.is_empty():
			dash_time = float(charge_p["end_time"]) - float(charge_p["start_time"])
		if not impact_p.is_empty():
			impact_time = float(impact_p["end_time"]) - float(impact_p["start_time"])
		var dur := get_redrawn_state_duration("attack")
		if dur > 0.0:
			attack_duration = dur
	else:
		attack_duration = telegraph_time + dash_time + impact_time
	if hitbox:
		hitbox.monitoring = false


func _perform_attack() -> void:
	_charge_hit_id = BaseEnemy.next_hit_id()
	_impact_hit_id = _charge_hit_id
	_hit_targets.clear()
	_charge_started = false
	if target != null and is_instance_valid(target):
		_dash_dir = global_position.direction_to(target.global_position)
	set_facing_dir(_dash_dir)
	if hitbox:
		hitbox.position = Vector2.ZERO
		hitbox.monitoring = false
	# Spritesheet 8 hướng tự chạy frame 1-3 (windup); chỉ giữ frame 0 nếu dùng sprite cũ.
	if visual and not uses_redrawn_sprites():
		visual.frame = 0
		visual.pause()


func _process_attack() -> void:
	var charge_end := telegraph_time + dash_time
	var impact_end := charge_end + impact_time
	if _state_time < telegraph_time:
		# Phase windup (frame 1-3): đứng yên tụ lực theo hướng đã khóa.
		super()
		return
	if not _charge_started:
		_charge_started = true
		if visual and not uses_redrawn_sprites():
			visual.play(&"attack")
	if _state_time < charge_end:
		# Phase charge (frame 4-6): lao thẳng theo hướng đã khóa.
		if hitbox:
			hitbox.position = Vector2.ZERO
			hitbox.monitoring = true
		velocity = _dash_dir * dash_speed
		_try_charge_hit()
	elif _state_time < impact_end:
		# Phase impact (frame 7-8): phanh dậm mạnh và kích hoạt vùng va đập phía trước.
		velocity = Vector2.ZERO
		if hitbox:
			hitbox.position = _dash_dir * impact_hitbox_offset
			hitbox.monitoring = true
		_try_impact_hit()
	else:
		# Phase recovery (frame 9-10): tắt hitbox, đứng yên hoàn tất animation.
		velocity = Vector2.ZERO
		if hitbox:
			hitbox.position = Vector2.ZERO
			hitbox.monitoring = false
	super()


func _try_charge_hit() -> void:
	_try_hit_bodies(_charge_hit_id, hit_knockback)


func _try_impact_hit() -> void:
	_try_hit_bodies(_impact_hit_id, impact_knockback)


func _try_hit_bodies(hit_id: int, kb_force: float) -> void:
	if hitbox == null:
		return
	for body in hitbox.get_overlapping_bodies():
		var id := body.get_instance_id()
		var dmg := body.get_node_or_null("Damageable") as Damageable
		if dmg == null or dmg.team == damageable.team or _hit_targets.has(id):
			continue
		var info := make_hit_info(get_attack_damage(), _dash_dir * kb_force, hit_id)
		if dmg.take_damage(info):
			_hit_targets[id] = true


func _on_state_entered(new_state: State, old_state: State) -> void:
	super(new_state, old_state)
	if new_state != State.ATTACK:
		_charge_started = false
		if hitbox:
			hitbox.position = Vector2.ZERO
			hitbox.set_deferred("monitoring", false)
	if new_state == State.DEAD and hurtbox:
		hurtbox.set_deferred("monitorable", false)
		hurtbox.set_deferred("collision_layer", 0)
