extends BaseEnemy
class_name MeleeDrone
## Melee Drone: đuổi Nova, lao nhẹ và chém cận chiến.
## Đòn đánh = chuẩn bị (windup) -> cửa sổ trúng đòn (AttackHitbox bật) -> hết đòn.
## Mỗi đòn dùng một hit_id riêng nên chỉ trúng mục tiêu một lần.

@export_group("Melee")
## Thời gian chuẩn bị trước khi hitbox bật (khớp phase anticipation frame 1-2).
@export var windup_time: float = 0.1667
## Thời gian hitbox bật (khớp phase strike frame 3-4).
@export var active_time: float = 0.1667
## Tốc độ phát animation đòn đánh 6 khung (12 FPS => mỗi phase 2 khung = 0.1667s, tổng 0.5s).
@export var attack_anim_fps: float = 12.0
## Tốc độ lao tới trong cửa sổ trúng đòn.
@export var lunge_speed: float = 220.0
@export var hit_knockback: float = 140.0

var _attack_dir: Vector2 = Vector2.RIGHT
var _attack_hit_id: int = 0
var _hit_targets: Dictionary[int, bool] = {}

@onready var hitbox: Area2D = get_node_or_null("AttackHitbox")


func _get_redrawn_fps_overrides() -> Dictionary:
	return {"attack": attack_anim_fps}


func _ready() -> void:
	super()
	if uses_redrawn_sprites():
		var strike_phase := get_redrawn_phase_window("attack", "strike")
		if not strike_phase.is_empty():
			windup_time = float(strike_phase["start_time"])
			active_time = float(strike_phase["end_time"]) - windup_time
		var dur := get_redrawn_state_duration("attack")
		if dur > 0.0:
			attack_duration = dur
	else:
		attack_duration = windup_time + active_time + 0.1
	if hitbox:
		hitbox.monitoring = false


func _perform_attack() -> void:
	_attack_hit_id = BaseEnemy.next_hit_id()
	_hit_targets.clear()
	if target != null and is_instance_valid(target):
		_attack_dir = global_position.direction_to(target.global_position)
	set_facing_dir(_attack_dir)
	if hitbox:
		hitbox.position = _attack_dir * 18.0
		hitbox.monitoring = false


func _process_attack() -> void:
	var in_window := _state_time >= windup_time and _state_time < windup_time + active_time
	if hitbox:
		hitbox.monitoring = in_window
	if in_window:
		velocity = _attack_dir * lunge_speed
		_try_hit()
	super()


func _try_hit() -> void:
	if hitbox == null:
		return
	for body in hitbox.get_overlapping_bodies():
		var dmg := body.get_node_or_null("Damageable") as Damageable
		if dmg == null or dmg.team == damageable.team:
			continue
		var info := make_hit_info(get_attack_damage(), _attack_dir * hit_knockback, _attack_hit_id)
		var id := body.get_instance_id()
		if not _hit_targets.has(id) and dmg.take_damage(info):
			_hit_targets[id] = true


func _on_state_entered(new_state: State, old_state: State) -> void:
	super(new_state, old_state)
	if old_state == State.ATTACK and hitbox:
		hitbox.set_deferred("monitoring", false)
