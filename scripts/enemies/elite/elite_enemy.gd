extends BaseEnemy
class_name EliteEnemy
## Elite Stalker: enemy tinh anh độc lập dùng spritesheet 8 hướng `elite_*`.
## Hai đòn đánh khớp phase trong `sheet-index.json`:
## - `attack_claw_combo` (8 frame): windup (1-2) -> right_claw (3-4, hit #1) -> left_claw (5-6, hit #2) -> recovery (7-8).
## - `attack_core_burst` (8 frame): charge (1-3, vòng cảnh báo) -> burst (4-6, bắn vòng đạn đồng bộ RPC) -> recovery (7-8).

enum Pattern { CLAW_COMBO, CORE_BURST }

@export_group("Elite Combat")
## Tầm ưu tiên tung đòn cào cận chiến (ngoài tầm này sẽ dùng Core Burst).
@export var claw_range: float = 76.0
@export var claw_lunge_speed: float = 190.0
@export var claw_hitbox_offset: float = 14.0
@export var claw_knockback: float = 170.0
@export var core_burst_count: int = 5
@export var core_burst_speed: float = 250.0
@export var core_burst_damage_mult: float = 0.85
@export var core_burst_radius: float = 42.0
@export var projectile_scene: PackedScene = preload("res://scenes/enemies/projectiles/enemy_bolt.tscn")

const ANIM_CLAW := &"attack_claw_combo"
const ANIM_BURST := &"attack_core_burst"
const CLAW_FPS: float = 8.0
const BURST_FPS: float = 10.0

var _pattern: Pattern = Pattern.CLAW_COMBO
var _attack_dir: Vector2 = Vector2.DOWN
var _next_is_claw := true

var _right_hit_id: int = 0
var _left_hit_id: int = 0
var _right_hit_done: bool = false
var _left_hit_done: bool = false
var _burst_fired: bool = false
var _burst_angle_offset: float = 0.0

# Cửa sổ thời gian đồng bộ theo phase trong sheet-index.json (có mặc định an toàn).
var _claw_right_start: float = 0.2
var _claw_right_end: float = 0.4
var _claw_left_start: float = 0.4
var _claw_left_end: float = 0.6
var _claw_duration: float = 0.8

var _burst_charge_end: float = 0.3
var _burst_start: float = 0.3
var _burst_duration: float = 0.8

const TELEGRAPH_RING_TEX: Texture2D = preload("res://assets/sprites/vfx/telegraph_ring.png")
## Tâm lõi ngực trên sprite (anchor dưới chân ở (160, 300), scale 0.25 => ngực ở y ≈ -28).
const CORE_OFFSET := Vector2(0.0, -28.0)

var _telegraph_ring: Sprite2D

@onready var hitbox: Area2D = get_node_or_null("AttackHitbox")
@onready var hurtbox: Area2D = get_node_or_null("Hurtbox")


func _get_redrawn_fps_overrides() -> Dictionary:
	return {
		"idle": 8.0,
		"move": 10.0,
		"attack_claw_combo": CLAW_FPS,
		"attack_core_burst": BURST_FPS,
		"death": 10.0,
	}


func _ready() -> void:
	# EliteEnemy là scene tinh anh độc lập: tránh bị nhân đúp hệ số is_elite nếu WaveEntry lỡ bật cờ elite.
	is_elite = false
	if redrawn_enemy_key.is_empty():
		redrawn_enemy_key = "elite"
	super()
	_cache_phase_windows()
	if hitbox:
		hitbox.monitoring = false
	_create_telegraph_ring()


func _cache_phase_windows() -> void:
	var right_w := get_redrawn_phase_window("attack_claw_combo", "right_claw")
	if not right_w.is_empty():
		_claw_right_start = float(right_w["start_time"])
		_claw_right_end = float(right_w["end_time"])
	var left_w := get_redrawn_phase_window("attack_claw_combo", "left_claw")
	if not left_w.is_empty():
		_claw_left_start = float(left_w["start_time"])
		_claw_left_end = float(left_w["end_time"])
	var claw_dur := get_redrawn_state_duration("attack_claw_combo")
	if claw_dur > 0.0:
		_claw_duration = claw_dur

	var charge_w := get_redrawn_phase_window("attack_core_burst", "charge")
	if not charge_w.is_empty():
		_burst_charge_end = float(charge_w["end_time"])
	var burst_w := get_redrawn_phase_window("attack_core_burst", "burst")
	if not burst_w.is_empty():
		_burst_start = float(burst_w["start_time"])
	var burst_dur := get_redrawn_state_duration("attack_core_burst")
	if burst_dur > 0.0:
		_burst_duration = burst_dur


func _create_telegraph_ring() -> void:
	_telegraph_ring = Sprite2D.new()
	_telegraph_ring.texture = TELEGRAPH_RING_TEX
	_telegraph_ring.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_telegraph_ring.position = CORE_OFFSET
	_telegraph_ring.modulate = Color(1.0, 1.0, 1.0, 0.25)
	_telegraph_ring.visible = false
	_telegraph_ring.z_index = -1
	add_child(_telegraph_ring)


func _perform_attack() -> void:
	var dist := INF
	if target != null and is_instance_valid(target):
		var to_target := target.global_position - global_position
		dist = to_target.length()
		if dist > 0.001:
			_attack_dir = to_target / dist
	set_facing_dir(_attack_dir)

	# Gần thì ưu tiên cào 2 nhịp; đánh cào 2 lần liên tiếp hoặc ở tầm trung thì bắn vòng đạn.
	if _next_is_claw:
		_pattern = Pattern.CLAW_COMBO
		_next_is_claw = false
		attack_duration = _claw_duration
		_right_hit_id = BaseEnemy.next_hit_id()
		_left_hit_id = BaseEnemy.next_hit_id()
		_right_hit_done = false
		_left_hit_done = false
		if hitbox:
			hitbox.position = _attack_dir * claw_hitbox_offset
			hitbox.monitoring = false
		if _telegraph_ring:
			_telegraph_ring.visible = false
		_play_anim(ANIM_CLAW, true)
	else:
		_pattern = Pattern.CORE_BURST
		_next_is_claw = true
		attack_duration = _burst_duration
		_burst_fired = false
		_burst_angle_offset = _attack_dir.angle()
		if hitbox:
			hitbox.monitoring = false
		if _telegraph_ring:
			_telegraph_ring.visible = true
			_telegraph_ring.scale = Vector2(0.35, 0.35)
			_telegraph_ring.modulate.a = 0.25
		_play_anim(ANIM_BURST, true)


func _process_attack() -> void:
	if _pattern == Pattern.CLAW_COMBO:
		_process_claw_combo()
	else:
		_process_core_burst()
	super()


func _process_claw_combo() -> void:
	var in_right := _state_time >= _claw_right_start and _state_time < _claw_right_end
	var in_left := _state_time >= _claw_left_start and _state_time < _claw_left_end
	if hitbox:
		hitbox.monitoring = in_right or in_left
		hitbox.position = _attack_dir * claw_hitbox_offset
	if in_right:
		velocity = _attack_dir * claw_lunge_speed
		if not _right_hit_done:
			_right_hit_done = _try_claw_hit(_right_hit_id)
	elif in_left:
		velocity = _attack_dir * claw_lunge_speed
		if not _left_hit_done:
			_left_hit_done = _try_claw_hit(_left_hit_id)


func _try_claw_hit(hit_id: int) -> bool:
	if hitbox == null:
		return false
	for body in hitbox.get_overlapping_bodies():
		var dmg := body.get_node_or_null("Damageable") as Damageable
		if dmg == null or dmg.team == damageable.team:
			continue
		var info := make_hit_info(get_attack_damage(), _attack_dir * claw_knockback, hit_id)
		if dmg.take_damage(info):
			return true
	return false


func _process_core_burst() -> void:
	if _state_time < _burst_start:
		# Pha charge (frame 1-3): vòng cảnh báo nở dần.
		if _telegraph_ring and _burst_charge_end > 0.0:
			var t := clampf(_state_time / _burst_charge_end, 0.0, 1.0)
			_telegraph_ring.scale = Vector2.ONE * lerpf(0.35, 0.8, t)
			_telegraph_ring.modulate.a = lerpf(0.25, 0.85, t)
			_telegraph_ring.rotation = t * 0.8
		return
	if _telegraph_ring and _telegraph_ring.visible:
		_telegraph_ring.visible = false
	if not _burst_fired:
		_burst_fired = true
		_fire_core_burst()


func _fire_core_burst() -> void:
	if projectile_scene == null:
		return
	var count := maxi(core_burst_count, 1)
	var dmg := maxf(1.0, get_attack_damage() * core_burst_damage_mult)
	var base_hit_id := BaseEnemy.next_hit_id()
	# Dành trước dãy hit_id riêng cho từng viên đạn trong vòng.
	for _i in range(count - 1):
		BaseEnemy.next_hit_id()
	var burst_origin := global_position + CORE_OFFSET
	_spawn_bolt_ring(burst_origin, count, _burst_angle_offset, core_burst_speed, dmg, base_hit_id, false)
	if _is_online_host():
		rpc("_rpc_spawn_bolt_ring", burst_origin, count, _burst_angle_offset, core_burst_speed, dmg, base_hit_id)


@rpc("authority", "call_remote", "reliable")
func _rpc_spawn_bolt_ring(origin: Vector2, count: int, base_angle: float, speed: float, dmg: float, base_hit_id: int) -> void:
	if projectile_scene == null:
		return
	_spawn_bolt_ring(origin, count, base_angle, speed, dmg, base_hit_id, true)


func _spawn_bolt_ring(origin: Vector2, count: int, base_angle: float, speed: float, dmg: float, base_hit_id: int, is_visual_only: bool) -> void:
	var holder: Node = get_tree().current_scene if get_tree().current_scene != null else get_parent()
	if holder == null:
		return
	var audio_mgr := get_node_or_null("/root/AudioManager")
	if audio_mgr != null:
		audio_mgr.play_sfx("gun_shot", -3.5, randf_range(0.76, 0.84))
	for i in count:
		var bolt := projectile_scene.instantiate() as Projectile
		if bolt == null:
			continue
		var angle := base_angle + (float(i) - float(count - 1) * 0.5) * PI / 12.0
		var dir := Vector2(cos(angle), sin(angle))
		bolt.visual_only = is_visual_only
		bolt.hit_id = base_hit_id + i
		holder.add_child(bolt)
		bolt.setup(origin + dir * 20.0, dir, speed, dmg, &"enemy")


func _on_state_entered(new_state: State, old_state: State) -> void:
	super(new_state, old_state)
	if new_state != State.ATTACK:
		if _telegraph_ring:
			_telegraph_ring.visible = false
		if hitbox:
			hitbox.position = Vector2.ZERO
			hitbox.set_deferred("monitoring", false)
	if new_state == State.DEAD and hurtbox:
		hurtbox.set_deferred("monitorable", false)
		hurtbox.set_deferred("collision_layer", 0)
