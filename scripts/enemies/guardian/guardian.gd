extends BaseEnemy
class_name GuardianBoss
## Boss Guardian 3 phase dùng spritesheet 8 hướng `boss_*`:
## - Phase 1 (100-66% HP): 3 mẫu bullet-hell dày, tốc độ chậm dễ đọc để luồn lách (Spiral Ring, Aimed Volley, Staggered Waves).
## - Phase 2 (66-33% HP): Chuỗi dash zích-zắc 4-5 đoạn (vẽ vệt đỏ dần từ dưới chân -> giữ 1.0s -> tắt vệt -> lao siêu tốc qua từng điểm).
## - Phase 3 (33-0% HP): Kết hợp P1 (dày hơn) + P2 (chuỗi 5 đoạn) + thỉnh thoảng mở cổng triệu hồi drone.

signal phase_changed(phase: int)
signal boss_defeated

enum Pattern {
	P1_SPIRAL_RING,
	P1_AIMED_STREAM,
	P1_STAGGERED_WAVES,
	P2_TRAIL_DASH,
	P3_PORTAL_SUMMON,
}

@export_group("Boss Phases")
@export var phase_2_hp_ratio: float = 2.0 / 3.0
@export var phase_3_hp_ratio: float = 1.0 / 3.0
@export var phase_transition_invuln: float = 1.0
@export var phase_transition_stun: float = 0.45

@export_group("Boss Phase 1 - Bullet Hell")
@export var projectile_scene: PackedScene = preload("res://scenes/enemies/projectiles/enemy_bolt.tscn")
@export var spiral_bolt_speed_p1: float = 205.0
@export var spiral_bolt_speed_p3: float = 225.0
@export var wave_bolt_speed_p1: float = 190.0
@export var wave_bolt_speed_p3: float = 210.0
@export var stream_bolt_speed_p1: float = 260.0
@export var stream_bolt_speed_p3: float = 285.0
@export var ring_damage_mult: float = 0.72
@export var stream_damage_mult: float = 0.78

@export_group("Boss Phase 2 - Multi-Segment Zigzag Dash")
@export var dash_speed_p2: float = 1220.0
@export var dash_speed_p3: float = 1340.0
@export var dash_knockback: float = 320.0
@export var dash_trail_width: float = 18.0
@export var dash_trail_grow_time: float = 1.0
@export var dash_trail_hold_time: float = 1.0
@export var dash_min_segment: float = 240.0
@export var dash_max_segment: float = 460.0
@export var dash_wall_clearance: float = 48.0

@export_group("Boss Phase 3 - Portal Summon")
@export var melee_drone_scene: PackedScene = preload("res://scenes/enemies/melee_drone/melee_drone.tscn")
@export var ranger_drone_scene: PackedScene = preload("res://scenes/enemies/ranger_drone/ranger_drone.tscn")
@export var max_summoned_drones: int = 2
@export var summon_radius: float = 84.0
@export var summon_cooldown: float = 16.0
@export var summon_min_turns_between: int = 3

const ANIM_RING := &"attack_bullet_ring"
const ANIM_DASH := &"attack_line_dash"
const ANIM_SUMMON := &"attack_summon_drones"
const ATTACK_FPS: float = 10.0
const DASH_TELEGRAPH_LAST_FRAME: int = 3   # f0..f3 tụ lực
const DASH_HOLD_FRAME: int = 6             # f6 tư thế lao đỉnh điểm
const DASH_RECOVERY_START_FRAME: int = 7   # f7..f9 hãm đà về dáng đứng (0.30s @ 10 FPS)
const DASH_RECOVERY_TIME: float = 0.30
const DASH_LATERAL_PAD: float = 4.0
## Vệt đỏ xuất phát từ dưới chân Boss (sprite 384x384 anchor giữa, chân ở y ≈ +22).
const FEET_OFFSET := Vector2(0.0, 22.0)

## Bảng thông số theo từng phase (1..3).
const PHASE_CONFIG := {
	1: {
		"cooldown": 1.35,
		"recover": 0.65,
		"speed_mult": 1.0,
	},
	2: {
		"cooldown": 1.05,
		"recover": 0.55,
		"speed_mult": 1.12,
	},
	3: {
		"cooldown": 0.85,
		"recover": 0.48,
		"speed_mult": 1.25,
	},
}

const TELEGRAPH_RING_TEX: Texture2D = preload("res://assets/sprites/vfx/telegraph_ring.png")
const SUMMON_PORTAL_TEX: Texture2D = preload("res://assets/sprites/vfx/summon_portal.png")

var current_phase: int = 1

var _base_move_speed: float = 70.0
var _pattern: Pattern = Pattern.P1_SPIRAL_RING
var _last_p1_pattern: Pattern = Pattern.P1_STAGGERED_WAVES
var _last_p3_was_dash: bool = false
var _attack_dir: Vector2 = Vector2.DOWN

# Trạng thái Phase 1 (bullet-hell liên tục).
var _p1_charge_time: float = 0.35
var _p1_steps_total: int = 0
var _p1_steps_fired: int = 0
var _p1_step_interval: float = 0.075
var _p1_base_angle: float = 0.0
var _p1_spiral_dir: float = 1.0

# Trạng thái Phase 2 (chuỗi dash zích-zắc 4-5 đoạn).
var _dash_waypoints: Array[Vector2] = []
var _dash_cum_lengths: PackedFloat32Array = PackedFloat32Array()
var _dash_total_length: float = 0.0
var _dash_speed_active: float = 1220.0
var _dash_launch_time: float = 2.0
var _dash_max_duration: float = 4.0
var _dash_seg_index: int = 0
var _dash_seg_elapsed: float = 0.0
var _dash_trail_hidden: bool = false
var _dash_hit_id: int = 0
var _dash_has_hit: bool = false
var _dash_arrived: bool = false
var _dash_recovery_started: bool = false
var _streak_points: Array[Vector2] = []

# Trạng thái chuỗi dash đồng bộ cho client từ xa.
var _client_chain_active: bool = false
var _client_chain_saw_attack: bool = false
var _client_chain_time: float = 0.0
var _client_chain_grow: float = 1.0
var _client_chain_hold: float = 1.0
var _client_chain_waypoints: Array[Vector2] = []
var _client_chain_cum: PackedFloat32Array = PackedFloat32Array()
var _client_chain_total_len: float = 0.0
var _client_last_pos: Vector2 = Vector2.ZERO
var _client_dash_dir: Vector2 = Vector2.DOWN
var _client_dash_seg_idx: int = 0

# Trạng thái Phase 3 (triệu hồi cổng không thường xuyên).
var _summon_trigger_time: float = 0.55
var _summon_duration: float = 1.05
var _summon_done: bool = false
var _summon_seq: int = 0
var _summoned_drones: Array[Node] = []
var _summon_cooldown_left: float = 0.0
var _p3_attacks_since_summon: int = 0
var _pending_portal_positions: Array[Vector2] = []
var _portal_sprites: Array[Sprite2D] = []

var _boss_defeated_emitted: bool = false

# Node hiệu ứng telegraph & vệt dash.
var _telegraph_ring: Sprite2D
var _dash_trail_root: Node2D
var _dash_trail_outer: Line2D
var _dash_trail_inner: Line2D
var _dash_vertex_markers: Array[Sprite2D] = []
var _dash_speed_streak: Line2D

@onready var hitbox: Area2D = get_node_or_null("AttackHitbox")


func _get_redrawn_fps_overrides() -> Dictionary:
	return {
		"idle": 8.0,
		"move": 10.0,
		"attack_bullet_ring": ATTACK_FPS,
		"attack_line_dash": ATTACK_FPS,
		"attack_summon_drones": ATTACK_FPS,
		"death": 10.0,
	}


func _ready() -> void:
	if redrawn_enemy_key.is_empty():
		redrawn_enemy_key = "boss"
	add_to_group("bosses")
	super()
	_base_move_speed = move_speed
	_cache_phase_windows()
	_apply_phase_stats()
	if hitbox:
		hitbox.monitoring = false
	_create_telegraphs()
	if damageable and not damageable.hp_changed.is_connected(_on_boss_hp_changed):
		damageable.hp_changed.connect(_on_boss_hp_changed)


func _physics_process(delta: float) -> void:
	if _summon_cooldown_left > 0.0:
		_summon_cooldown_left = maxf(_summon_cooldown_left - delta, 0.0)
	super(delta)
	if _is_remote_client() and _client_chain_active:
		_update_client_dash_chain(delta)


func _cache_phase_windows() -> void:
	var s_dur := get_redrawn_state_duration("attack_summon_drones")
	if s_dur > 0.0:
		_summon_duration = s_dur
		_summon_trigger_time = get_anim_phase_time(ATTACK_FPS, 5)


func _create_telegraphs() -> void:
	_telegraph_ring = Sprite2D.new()
	_telegraph_ring.texture = TELEGRAPH_RING_TEX
	_telegraph_ring.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_telegraph_ring.modulate = Color(1.0, 1.0, 1.0, 0.25)
	_telegraph_ring.visible = false
	_telegraph_ring.z_as_relative = false
	_telegraph_ring.z_index = 8
	add_child(_telegraph_ring)

	# Vệt đỏ zích-zắc ở tọa độ thế giới (top_level, gốc 0,0) và z_index = 10 để luôn nổi rõ trên sàn.
	_dash_trail_root = Node2D.new()
	_dash_trail_root.top_level = true
	_dash_trail_root.global_position = Vector2.ZERO
	_dash_trail_root.visible = false
	_dash_trail_root.z_as_relative = false
	_dash_trail_root.z_index = 10
	add_child(_dash_trail_root)

	_dash_trail_outer = Line2D.new()
	_dash_trail_outer.width = dash_trail_width
	_dash_trail_outer.default_color = Color(1.0, 0.12, 0.18, 0.78)
	_dash_trail_outer.joint_mode = Line2D.LINE_JOINT_ROUND
	_dash_trail_outer.begin_cap_mode = Line2D.LINE_CAP_ROUND
	_dash_trail_outer.end_cap_mode = Line2D.LINE_CAP_ROUND
	_dash_trail_root.add_child(_dash_trail_outer)

	_dash_trail_inner = Line2D.new()
	_dash_trail_inner.width = 6.0
	_dash_trail_inner.default_color = Color(1.0, 0.72, 0.72, 0.95)
	_dash_trail_inner.joint_mode = Line2D.LINE_JOINT_ROUND
	_dash_trail_inner.begin_cap_mode = Line2D.LINE_CAP_ROUND
	_dash_trail_inner.end_cap_mode = Line2D.LINE_CAP_ROUND
	_dash_trail_root.add_child(_dash_trail_inner)

	# Vệt tốc độ ngắn bám theo Boss khi đang lao siêu tốc (sau khi vệt cảnh báo đã tắt).
	_dash_speed_streak = Line2D.new()
	_dash_speed_streak.top_level = true
	_dash_speed_streak.global_position = Vector2.ZERO
	_dash_speed_streak.width = 22.0
	_dash_speed_streak.joint_mode = Line2D.LINE_JOINT_ROUND
	_dash_speed_streak.begin_cap_mode = Line2D.LINE_CAP_ROUND
	_dash_speed_streak.end_cap_mode = Line2D.LINE_CAP_ROUND
	var grad := Gradient.new()
	grad.set_color(0, Color(1.0, 0.15, 0.22, 0.0))
	grad.set_color(1, Color(1.0, 0.45, 0.3, 0.8))
	_dash_speed_streak.gradient = grad
	_dash_speed_streak.visible = false
	_dash_speed_streak.z_as_relative = false
	_dash_speed_streak.z_index = 10
	add_child(_dash_speed_streak)


# ---------------------------------------------------------------- Phase & Debug

func _on_boss_hp_changed(cur_hp: float, max_hp: float) -> void:
	if _is_remote_client() or state == State.DEAD or max_hp <= 0.0:
		return
	var ratio := cur_hp / max_hp
	if ratio <= phase_3_hp_ratio:
		_enter_phase(3)
	elif ratio <= phase_2_hp_ratio:
		_enter_phase(2)


## Tiện ích debug: ép Boss chuyển sang phase kế tiếp.
func debug_next_phase() -> void:
	if _is_remote_client() or state == State.DEAD or current_phase >= 3:
		return
	var next_p := current_phase + 1
	if damageable:
		var target_ratio := phase_2_hp_ratio if next_p == 2 else phase_3_hp_ratio
		damageable.current_hp = minf(damageable.current_hp, damageable.max_hp * target_ratio)
		sync_hp_cache()
	_enter_phase(next_p)


func _enter_phase(new_phase: int) -> void:
	if new_phase <= current_phase or new_phase > 3:
		return
	current_phase = new_phase
	_apply_phase_stats()
	_hide_telegraphs()
	_clear_dash_trail(true)
	_clear_summon_portals()
	if hitbox:
		hitbox.set_deferred("monitoring", false)
	if current_phase == 3:
		# Cho người chơi đối mặt vài đòn P1+P2 trước khi mở cổng triệu hồi đầu tiên.
		_summon_cooldown_left = 4.5
		_p3_attacks_since_summon = 1
	if damageable:
		damageable.set_temporary_invulnerable(phase_transition_invuln)
	stun(phase_transition_stun)
	_cooldown_left = 0.5
	phase_changed.emit(current_phase)
	if _is_online_host():
		rpc("_rpc_sync_phase_changed", current_phase)


@rpc("authority", "call_remote", "reliable")
func _rpc_sync_phase_changed(new_phase: int) -> void:
	if new_phase == current_phase:
		return
	current_phase = clampi(new_phase, 1, 3)
	_apply_phase_stats()
	_hide_telegraphs()
	_clear_dash_trail(false)
	_clear_summon_portals()
	phase_changed.emit(current_phase)


func _apply_phase_stats() -> void:
	var cfg: Dictionary = PHASE_CONFIG.get(current_phase, PHASE_CONFIG[1])
	attack_cooldown = float(cfg["cooldown"])
	recover_time = float(cfg["recover"])
	move_speed = _base_move_speed * float(cfg["speed_mult"])
	if nav_agent:
		nav_agent.max_speed = move_speed


# ---------------------------------------------------------------- Chọn & Khởi tạo đòn đánh

func _perform_attack() -> void:
	if target != null and is_instance_valid(target):
		var to_t := target.global_position - global_position
		if to_t.length_squared() > 0.001:
			_attack_dir = to_t.normalized()
	set_facing_dir(_attack_dir)
	_hide_telegraphs()
	_clear_dash_trail(true)
	_clear_summon_portals()
	if hitbox:
		hitbox.monitoring = false

	_pattern = _pick_next_pattern()
	if current_phase == 3 and _pattern != Pattern.P3_PORTAL_SUMMON:
		_p3_attacks_since_summon += 1

	match _pattern:
		Pattern.P1_SPIRAL_RING:
			_start_p1_spiral_ring()
		Pattern.P1_AIMED_STREAM:
			_start_p1_aimed_stream()
		Pattern.P1_STAGGERED_WAVES:
			_start_p1_staggered_waves()
		Pattern.P2_TRAIL_DASH:
			_start_p2_trail_dash()
		Pattern.P3_PORTAL_SUMMON:
			_start_p3_portal_summon()


func _pick_next_pattern() -> Pattern:
	if current_phase == 1:
		return _pick_p1_projectile_pattern()
	if current_phase == 2:
		return Pattern.P2_TRAIL_DASH
	# Phase 3: ưu tiên xen kẽ đòn P1 (dày hơn) + P2 dash 5 đoạn, thỉnh thoảng mở cổng triệu hồi.
	if (
		_summon_cooldown_left <= 0.0
		and _p3_attacks_since_summon >= summon_min_turns_between
		and _alive_summoned_count() < max_summoned_drones
		and randf() < 0.45
	):
		return Pattern.P3_PORTAL_SUMMON
	var do_dash := randf() < (0.35 if _last_p3_was_dash else 0.55)
	_last_p3_was_dash = do_dash
	if do_dash:
		return Pattern.P2_TRAIL_DASH
	return _pick_p1_projectile_pattern()


func _pick_p1_projectile_pattern() -> Pattern:
	var pool: Array[Pattern] = [
		Pattern.P1_SPIRAL_RING,
		Pattern.P1_AIMED_STREAM,
		Pattern.P1_STAGGERED_WAVES,
	]
	pool.erase(_last_p1_pattern)
	var chosen: Pattern = pool[randi() % pool.size()]
	_last_p1_pattern = chosen
	return chosen


func _process_attack() -> void:
	match _pattern:
		Pattern.P1_SPIRAL_RING:
			_process_p1_spiral_ring()
		Pattern.P1_AIMED_STREAM:
			_process_p1_aimed_stream()
		Pattern.P1_STAGGERED_WAVES:
			_process_p1_staggered_waves()
		Pattern.P2_TRAIL_DASH:
			_process_p2_trail_dash()
		Pattern.P3_PORTAL_SUMMON:
			_process_p3_portal_summon()
	super()


func _update_visual() -> void:
	if state == State.ATTACK and _pattern == Pattern.P2_TRAIL_DASH:
		return
	super()


func _restore_client_dash_visual_state() -> void:
	if _client_dash_dir.length_squared() > 0.0001:
		set_facing_dir(_client_dash_dir)
	if visual != null:
		var is_nw := (_directional_art and BaseEnemy._dir_suffix(_client_dash_dir) == "nw")
		visual.flip_h = (is_nw and visual.animation == StringName("%s_ne" % String(ANIM_DASH)))


func _play_anim(base_anim: StringName, from_start: bool = false) -> void:
	if _is_remote_client() and _client_chain_active:
		if state == State.ATTACK:
			_client_chain_saw_attack = true
		if state == State.DEAD or state == State.STUNNED:
			_clear_dash_trail(false)
		elif String(base_anim).begins_with(String(ANIM_DASH)):
			# Giữ nguyên khung hình, hướng mặt & trạng thái lật ngang đang do _update_client_dash_chain điều khiển.
			_restore_client_dash_visual_state()
			return
		elif state != State.ATTACK:
			if _client_chain_saw_attack:
				_clear_dash_trail(false)
			else:
				# Bỏ qua gói đồng bộ cũ (CHASE/IDLE/RECOVER) đến trễ trước khi gói ATTACK đầu tiên tới.
				_restore_client_dash_visual_state()
				return
	super(base_anim, from_start)


# ---------------------------------------------------------------- Phase 1: 3 mẫu bullet-hell dày, chậm dễ né

func _start_p1_spiral_ring() -> void:
	var is_p3 := current_phase >= 3
	_p1_charge_time = 0.32 if is_p3 else 0.36
	# P1: 3 tia x 16 nhịp = 48 viên; P3: 4 tia x 18 nhịp = 72 viên.
	_p1_steps_total = 18 if is_p3 else 16
	_p1_steps_fired = 0
	_p1_step_interval = 0.09 if is_p3 else 0.11
	_p1_base_angle = _attack_dir.angle()
	_p1_spiral_dir = 1.0 if randf() < 0.5 else -1.0
	attack_duration = _p1_charge_time + float(_p1_steps_total - 1) * _p1_step_interval + 0.25
	_play_anim(ANIM_RING, true)


func _process_p1_spiral_ring() -> void:
	if _state_time < _p1_charge_time:
		return

	var elapsed := _state_time - _p1_charge_time
	var is_p3 := current_phase >= 3
	var arm_count := 4 if is_p3 else 3
	var bolt_speed := spiral_bolt_speed_p3 if is_p3 else spiral_bolt_speed_p1
	var step_angle := (0.22 if is_p3 else 0.24) * _p1_spiral_dir
	while _p1_steps_fired < _p1_steps_total and elapsed >= float(_p1_steps_fired) * _p1_step_interval:
		var base_ang := _p1_base_angle + float(_p1_steps_fired) * step_angle
		var angles := PackedFloat32Array()
		angles.resize(arm_count)
		for a in arm_count:
			angles[a] = base_ang + TAU * float(a) / float(arm_count)
		var play_sfx := (_p1_steps_fired % 3 == 0)
		_fire_bolt_batch(angles, bolt_speed, ring_damage_mult, play_sfx, randf_range(0.74, 0.86))
		_p1_steps_fired += 1


func _start_p1_aimed_stream() -> void:
	var is_p3 := current_phase >= 3
	_p1_charge_time = 0.36 if is_p3 else 0.42
	# P1: 3 làn x 7 loạt = 21 viên; P3: 5 làn x 8 loạt = 40 viên.
	_p1_steps_total = 8 if is_p3 else 7
	_p1_steps_fired = 0
	_p1_step_interval = 0.17 if is_p3 else 0.22
	_p1_base_angle = _attack_dir.angle()
	attack_duration = _p1_charge_time + float(_p1_steps_total - 1) * _p1_step_interval + 0.25
	_play_anim(ANIM_RING, true)


func _process_p1_aimed_stream() -> void:
	if _state_time < _p1_charge_time:
		var t := clampf(_state_time / maxf(_p1_charge_time, 0.001), 0.0, 1.0)
		# Bám mục tiêu ở 65% đầu pha nạp đòn rồi khóa hướng để người chơi luồn qua các làn đạn.
		if t < 0.65 and target != null and is_instance_valid(target):
			var to_t := target.global_position - global_position
			if to_t.length_squared() > 0.001:
				_attack_dir = to_t.normalized()
				_p1_base_angle = _attack_dir.angle()
				set_facing_dir(_attack_dir)
		return

	var elapsed := _state_time - _p1_charge_time
	var is_p3 := current_phase >= 3
	var lane_count := 5 if is_p3 else 3
	var lane_spacing := 0.12 if is_p3 else 0.14
	var bolt_speed := stream_bolt_speed_p3 if is_p3 else stream_bolt_speed_p1
	while _p1_steps_fired < _p1_steps_total and elapsed >= float(_p1_steps_fired) * _p1_step_interval:
		var angles := PackedFloat32Array()
		angles.resize(lane_count)
		var half_idx := float(lane_count - 1) * 0.5
		for l in lane_count:
			angles[l] = _p1_base_angle + (float(l) - half_idx) * lane_spacing
		var play_sfx := (_p1_steps_fired % 3 == 0)
		_fire_bolt_batch(angles, bolt_speed, stream_damage_mult, play_sfx, randf_range(0.92, 1.04))
		_p1_steps_fired += 1


func _start_p1_staggered_waves() -> void:
	var is_p3 := current_phase >= 3
	_p1_charge_time = 0.34 if is_p3 else 0.38
	# P1: 5 đợt x 14 viên = 70 viên; P3: 6 đợt x 18 viên = 108 viên.
	_p1_steps_total = 6 if is_p3 else 5
	_p1_steps_fired = 0
	_p1_step_interval = 0.38 if is_p3 else 0.48
	_p1_base_angle = _attack_dir.angle()
	attack_duration = _p1_charge_time + float(_p1_steps_total - 1) * _p1_step_interval + 0.26
	_play_anim(ANIM_RING, true)


func _process_p1_staggered_waves() -> void:
	if _state_time < _p1_charge_time:
		return

	var elapsed := _state_time - _p1_charge_time
	var is_p3 := current_phase >= 3
	var bolts_per_wave := 18 if is_p3 else 14
	var bolt_speed := wave_bolt_speed_p3 if is_p3 else wave_bolt_speed_p1
	while _p1_steps_fired < _p1_steps_total and elapsed >= float(_p1_steps_fired) * _p1_step_interval:
		var half_step := (PI / float(bolts_per_wave)) if (_p1_steps_fired % 2 == 1) else 0.0
		var angles := PackedFloat32Array()
		angles.resize(bolts_per_wave)
		for i in bolts_per_wave:
			angles[i] = _p1_base_angle + half_step + TAU * float(i) / float(bolts_per_wave)
		_fire_bolt_batch(angles, bolt_speed, ring_damage_mult, true, 0.66 + 0.04 * float(_p1_steps_fired))
		_p1_steps_fired += 1


func _fire_bolt_batch(angles: PackedFloat32Array, speed: float, dmg_mult: float, play_sfx: bool, pitch: float) -> void:
	if projectile_scene == null or angles.is_empty():
		return
	var dmg := maxf(1.0, get_attack_damage() * dmg_mult)
	var base_hit_id := BaseEnemy.next_hit_id()
	for _i in range(angles.size() - 1):
		BaseEnemy.next_hit_id()
	_spawn_bolts(global_position, angles, speed, dmg, base_hit_id, play_sfx, pitch, false)
	if _is_online_host():
		rpc("_rpc_spawn_bolts", global_position, angles, speed, dmg, base_hit_id, play_sfx, pitch)


@rpc("authority", "call_remote", "reliable")
func _rpc_spawn_bolts(origin: Vector2, angles: PackedFloat32Array, speed: float, dmg: float, base_hit_id: int, play_sfx: bool, pitch: float) -> void:
	if projectile_scene == null:
		return
	_spawn_bolts(origin, angles, speed, dmg, base_hit_id, play_sfx, pitch, true)


func _spawn_bolts(origin: Vector2, angles: PackedFloat32Array, speed: float, dmg: float, base_hit_id: int, play_sfx: bool, pitch: float, is_visual_only: bool) -> void:
	var holder: Node = get_tree().current_scene if get_tree().current_scene != null else get_parent()
	if holder == null:
		return
	if play_sfx:
		var audio_mgr := get_node_or_null("/root/AudioManager")
		if audio_mgr != null:
			audio_mgr.play_sfx("gun_shot", -3.5, pitch)
	for i in angles.size():
		var bolt := projectile_scene.instantiate() as Projectile
		if bolt == null:
			continue
		var angle := angles[i]
		var dir := Vector2(cos(angle), sin(angle))
		bolt.visual_only = is_visual_only
		bolt.hit_id = base_hit_id + i
		holder.add_child(bolt)
		bolt.setup(origin + dir * 28.0, dir, speed, dmg, &"enemy")


# ---------------------------------------------------------------- Phase 2: Chuỗi dash zích-zắc 4-5 đoạn

func _apply_dash_pose(dir: Vector2, frame_idx: int) -> void:
	if dir.length_squared() > 0.0001:
		set_facing_dir(dir)
	if visual == null or visual.sprite_frames == null:
		return
	var anim_name := _resolve_anim_name(ANIM_DASH)
	var flip_x := false
	# Hàng nw có góc lao gần ngang; lật ngang attack_line_dash_ne ở các frame lao (4..6) để có góc 45° lên-trái rõ nét.
	if _directional_art and _facing == &"nw" and frame_idx >= 4 and frame_idx <= 6:
		var mirrored := StringName("%s_ne" % String(ANIM_DASH))
		if visual.sprite_frames.has_animation(mirrored):
			anim_name = mirrored
			flip_x = true
	if anim_name == &"" or not visual.sprite_frames.has_animation(anim_name):
		return
	if _directional_art:
		RedrawnSpriteLoader.apply_state_transform(visual, _redrawn_meta, anim_name)
	visual.flip_h = flip_x
	visual.flip_v = false
	if visual.animation != anim_name:
		visual.animation = anim_name
	visual.pause()
	var max_f := visual.sprite_frames.get_frame_count(anim_name)
	if max_f > 0:
		visual.set_frame_and_progress(clampi(frame_idx, 0, max_f - 1), 0.0)


func _play_dash_recovery() -> void:
	if _dash_recovery_started:
		return
	_dash_recovery_started = true
	if visual == null or visual.sprite_frames == null:
		return
	var anim_name := _resolve_anim_name(ANIM_DASH)
	if anim_name == &"" or not visual.sprite_frames.has_animation(anim_name):
		return
	if _directional_art:
		RedrawnSpriteLoader.apply_state_transform(visual, _redrawn_meta, anim_name)
	visual.flip_h = false
	visual.flip_v = false
	visual.play(anim_name)
	var max_f := visual.sprite_frames.get_frame_count(anim_name)
	if max_f > 0:
		visual.set_frame_and_progress(mini(DASH_RECOVERY_START_FRAME, max_f - 1), 0.0)


func _start_p2_trail_dash() -> void:
	_knockback = Vector2.ZERO
	var seg_count := 5 if current_phase >= 3 else (4 if randf() < 0.5 else 5)
	_dash_waypoints = _build_dash_waypoints(seg_count)
	_dash_cum_lengths = _compute_cumulative_lengths(_dash_waypoints)
	_dash_total_length = _dash_cum_lengths[_dash_cum_lengths.size() - 1] if not _dash_cum_lengths.is_empty() else 0.0

	_dash_speed_active = dash_speed_p3 if current_phase >= 3 else dash_speed_p2
	_dash_launch_time = dash_trail_grow_time + dash_trail_hold_time
	_dash_seg_index = 0
	_dash_seg_elapsed = 0.0
	_dash_trail_hidden = false
	_dash_arrived = _dash_waypoints.size() < 2
	_dash_recovery_started = false
	_dash_hit_id = BaseEnemy.next_hit_id()
	_dash_has_hit = false
	_streak_points.clear()

	if _dash_arrived:
		_dash_launch_time = 0.0
		_dash_max_duration = DASH_RECOVERY_TIME
		attack_duration = DASH_RECOVERY_TIME
		_play_dash_recovery()
		return

	var seg0 := _dash_waypoints[1] - _dash_waypoints[0]
	if seg0.length_squared() > 0.0001:
		_attack_dir = seg0.normalized()

	var total_travel := maxf(_dash_total_length / maxf(_dash_speed_active, 200.0), 0.15)
	var num_segs := maxi(_dash_waypoints.size() - 1, 1)
	_dash_max_duration = _dash_launch_time + total_travel + float(num_segs) * 0.25 + DASH_RECOVERY_TIME
	attack_duration = _dash_max_duration

	_rebuild_vertex_markers(_dash_waypoints)
	_render_progressive_chain(_dash_waypoints, _dash_cum_lengths, _dash_total_length, 0.0, 0.0)
	if _is_online_host():
		rpc("_rpc_start_dash_chain", PackedVector2Array(_dash_waypoints), dash_trail_grow_time, dash_trail_hold_time)
	_apply_dash_pose(_attack_dir, 0)


func _build_dash_waypoints(segment_count: int) -> Array[Vector2]:
	var pts: Array[Vector2] = [global_position]
	var cur := global_position
	var prev_dir := _attack_dir
	var turn_sign := 1.0 if randf() < 0.5 else -1.0
	var player_seg_idx := randi_range(0, 1)

	for seg in segment_count:
		var best_next := cur
		var best_dir := prev_dir
		var best_dist := 0.0

		if seg == player_seg_idx and target != null and is_instance_valid(target):
			var to_p := target.global_position - cur
			if to_p.length_squared() > 16.0:
				var p_dir := to_p.normalized()
				var desired := clampf(to_p.length() + 130.0, dash_min_segment, dash_max_segment)
				var safe := _sweep_dash_dist(cur, p_dir, desired)
				if safe >= 120.0:
					best_dir = p_dir
					best_dist = safe
					best_next = cur + p_dir * safe

		if best_dist < 120.0:
			# Chọn góc zích-zắc đổi hướng rõ rệt (lên/xuống/chéo/trái/phải) có đường thoáng nhất trong phòng.
			var base_turn := prev_dir.angle() + PI * 0.72 * turn_sign
			for attempt in 8:
				var spread := float(attempt) * 0.42 * (1.0 if (attempt % 2 == 0) else -1.0)
				var cand_ang := base_turn + spread + randf_range(-0.18, 0.18)
				var cand_dir := Vector2(cos(cand_ang), sin(cand_ang))
				var desired := randf_range(dash_min_segment + 40.0, dash_max_segment)
				var safe := _sweep_dash_dist(cur, cand_dir, desired)
				if safe > best_dist:
					best_dist = safe
					best_dir = cand_dir
					best_next = cur + cand_dir * safe
					if best_dist >= dash_min_segment:
						break
			turn_sign = -turn_sign

		if best_dist < 64.0:
			# Dự phòng quét đều 12 hướng 360° khi Boss bị kẹt góc hẹp giữa trụ và tường/vật cản.
			for k in 12:
				var cand_ang := TAU * float(k) / 12.0
				var cand_dir := Vector2(cos(cand_ang), sin(cand_ang))
				var safe := _sweep_dash_dist(cur, cand_dir, dash_min_segment)
				if safe > best_dist:
					best_dist = safe
					best_dir = cand_dir
					best_next = cur + cand_dir * safe

		if best_dist >= 64.0:
			pts.append(best_next)
			cur = best_next
			prev_dir = best_dir
		else:
			break
	return pts


func _get_dash_body_radius() -> float:
	var col := get_node_or_null("CollisionShape2D") as CollisionShape2D
	if col != null and col.shape is CircleShape2D:
		var circle := col.shape as CircleShape2D
		var scale_factor := maxf(absf(col.global_scale.x), absf(col.global_scale.y))
		return circle.radius * maxf(scale_factor, 0.01)
	return 28.0


## Quét hình khối va chạm thực của Boss theo hướng `dir` để vệt cảnh báo luôn khớp hành lang đi được.
func _sweep_dash_dist(origin: Vector2, dir: Vector2, desired_dist: float) -> float:
	if desired_dist <= 0.0 or dir.length_squared() < 0.0001:
		return 0.0
	var unit_dir := dir.normalized()
	var stop_buffer := maxf(dash_wall_clearance - _get_dash_body_radius(), 12.0)
	var probe_dist := desired_dist + stop_buffer
	var from := global_transform
	from.origin = origin
	var padded_margin := safe_margin + DASH_LATERAL_PAD
	var col := KinematicCollision2D.new()
	# Nếu Boss không đứng sát tường (< 4px), dùng margin đệm để tránh sượt mép trụ/cửa khi lao nhanh.
	var starts_near_wall := test_move(from, Vector2.ZERO, null, padded_margin, true)
	var hit: bool
	if not starts_near_wall:
		hit = test_move(from, unit_dir * probe_dist, col, padded_margin, true)
	else:
		hit = test_move(from, unit_dir * probe_dist, col, safe_margin, false)
	if not hit:
		return desired_dist
	var travel_along := maxf(col.get_travel().dot(unit_dir), 0.0)
	return minf(desired_dist, maxf(travel_along - stop_buffer, 0.0))


func _compute_cumulative_lengths(pts: Array[Vector2]) -> PackedFloat32Array:
	var cum := PackedFloat32Array()
	if pts.is_empty():
		return cum
	cum.resize(pts.size())
	cum[0] = 0.0
	for i in range(1, pts.size()):
		cum[i] = cum[i - 1] + pts[i - 1].distance_to(pts[i])
	return cum


func _process_p2_trail_dash() -> void:
	# Khử knockback suốt pha cảnh báo & lao để Boss không trôi khỏi điểm gốc hoặc lệch hành lang đã quét.
	_knockback = Vector2.ZERO

	# Pha 1 & 2: vẽ dần vệt đỏ từ dưới chân Boss qua 4-5 đoạn (~1.0s), rồi giữ nguyên 1.0s.
	if _state_time < _dash_launch_time:
		var grow_t := clampf(_state_time / maxf(dash_trail_grow_time, 0.01), 0.0, 1.0)
		var hold_t := clampf((_state_time - dash_trail_grow_time) / maxf(dash_trail_hold_time, 0.01), 0.0, 1.0)
		_render_progressive_chain(_dash_waypoints, _dash_cum_lengths, _dash_total_length, grow_t, hold_t)
		var telegraph_frame := mini(int(grow_t * 4.0), DASH_TELEGRAPH_LAST_FRAME)
		_apply_dash_pose(_attack_dir, telegraph_frame)
		return

	# Đúng lúc hết 1.0s giữ vệt: tắt hẳn vệt đỏ cảnh báo rồi lập tức phóng qua từng điểm!
	if not _dash_trail_hidden:
		_dash_trail_hidden = true
		_hide_dash_telegraph_only()
		_streak_points = [global_position + FEET_OFFSET]
		if not _dash_arrived:
			_apply_dash_pose(_attack_dir, DASH_HOLD_FRAME)

	if _dash_arrived or _dash_seg_index >= _dash_waypoints.size() - 1:
		velocity = Vector2.ZERO
		if hitbox:
			hitbox.monitoring = false
		_hide_speed_streak()
		_play_dash_recovery()
		return

	# Chặn BaseEnemy._process_attack() cắt ngang sang State.RECOVER khi chuỗi dash chưa hoàn tất.
	if _state_time < _dash_max_duration:
		attack_duration = maxf(attack_duration, _state_time + DASH_RECOVERY_TIME)

	var seg_start := _dash_waypoints[_dash_seg_index]
	var seg_end := _dash_waypoints[_dash_seg_index + 1]
	var to_end := seg_end - global_position
	var dist_left := to_end.length()
	var dt := maxf(get_physics_process_delta_time(), 0.001)
	_dash_seg_elapsed += dt

	var expected_seg_time := seg_start.distance_to(seg_end) / maxf(_dash_speed_active, 200.0)
	if dist_left <= _dash_speed_active * dt * 1.15 or _dash_seg_elapsed > expected_seg_time + 0.18:
		if dist_left > 1.0 and _dash_seg_elapsed <= expected_seg_time + 0.18:
			_attack_dir = to_end / dist_left
			velocity = to_end / dt
		else:
			velocity = Vector2.ZERO
		_dash_seg_index += 1
		_dash_seg_elapsed = 0.0
		_dash_hit_id = BaseEnemy.next_hit_id()
		_dash_has_hit = false
		if _dash_seg_index >= _dash_waypoints.size() - 1:
			_dash_arrived = true
			attack_duration = _state_time + DASH_RECOVERY_TIME
			if hitbox:
				hitbox.monitoring = false
			_hide_speed_streak()
			_play_dash_recovery()
			return
		# Đổi ngay sprite sang hướng đoạn kế tiếp ngay khung bẻ góc để không bị trễ 1 tick.
		var next_vec := _dash_waypoints[_dash_seg_index + 1] - _dash_waypoints[_dash_seg_index]
		if next_vec.length_squared() > 0.0001:
			_attack_dir = next_vec.normalized()
		_apply_dash_pose(_attack_dir, DASH_HOLD_FRAME)
	else:
		_attack_dir = to_end / dist_left
		velocity = _attack_dir * _dash_speed_active
		_apply_dash_pose(_attack_dir, DASH_HOLD_FRAME)

	if hitbox:
		hitbox.monitoring = true
	_try_dash_hit()
	_update_speed_streak(global_position + FEET_OFFSET)


func _rebuild_vertex_markers(pts: Array[Vector2]) -> void:
	for m in _dash_vertex_markers:
		if is_instance_valid(m):
			m.queue_free()
	_dash_vertex_markers.clear()
	if _dash_trail_root == null:
		return
	for i in range(1, pts.size()):
		var marker := Sprite2D.new()
		marker.texture = TELEGRAPH_RING_TEX
		marker.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		marker.position = pts[i] + FEET_OFFSET
		marker.scale = Vector2(0.45, 0.45)
		marker.modulate = Color(1.0, 0.2, 0.25, 0.0)
		marker.visible = false
		_dash_trail_root.add_child(marker)
		_dash_vertex_markers.append(marker)


func _render_progressive_chain(pts: Array[Vector2], cum: PackedFloat32Array, total_len: float, grow_t: float, hold_t: float) -> void:
	if _dash_trail_root == null or pts.size() < 2 or total_len <= 1.0:
		return
	_dash_trail_root.global_position = Vector2.ZERO
	_dash_trail_root.visible = true
	var draw_dist := maxf(total_len * clampf(grow_t, 0.0, 1.0), 12.0)
	var poly := PackedVector2Array()
	poly.append(pts[0] + FEET_OFFSET)
	for i in range(1, pts.size()):
		if draw_dist >= cum[i]:
			poly.append(pts[i] + FEET_OFFSET)
		else:
			var seg_len := maxf(cum[i] - cum[i - 1], 0.001)
			var frac := clampf((draw_dist - cum[i - 1]) / seg_len, 0.0, 1.0)
			if frac > 0.0:
				poly.append(pts[i - 1].lerp(pts[i], frac) + FEET_OFFSET)
			break

	var pulse := 0.5 + 0.5 * sin(hold_t * PI * 5.0)
	if _dash_trail_outer:
		_dash_trail_outer.points = poly
		_dash_trail_outer.width = dash_trail_width * lerpf(0.95, 1.15, pulse if grow_t >= 1.0 else grow_t)
		_dash_trail_outer.default_color = Color(1.0, 0.12, 0.18, lerpf(0.72, 0.88, hold_t))
	if _dash_trail_inner:
		_dash_trail_inner.points = poly
		_dash_trail_inner.width = 6.0 * lerpf(0.9, 1.18, hold_t)
		_dash_trail_inner.default_color = Color(1.0, lerpf(0.68, 0.88, hold_t), lerpf(0.68, 0.88, hold_t), 0.95)

	for idx in _dash_vertex_markers.size():
		var marker := _dash_vertex_markers[idx]
		if not is_instance_valid(marker):
			continue
		var reached := draw_dist >= cum[idx + 1] - 4.0
		marker.visible = reached
		if reached:
			var is_final := (idx == _dash_vertex_markers.size() - 1)
			marker.scale = Vector2.ONE * (lerpf(0.55, 0.85, hold_t) if is_final else lerpf(0.38, 0.55, hold_t))
			marker.modulate = Color(1.0, 0.22, 0.28, lerpf(0.6, 0.95, pulse))
			marker.rotation = hold_t * 2.5


func _update_speed_streak(foot_pos: Vector2) -> void:
	if _dash_speed_streak == null:
		return
	_dash_speed_streak.global_position = Vector2.ZERO
	_streak_points.append(foot_pos)
	while _streak_points.size() > 7:
		_streak_points.remove_at(0)
	_dash_speed_streak.points = PackedVector2Array(_streak_points)
	_dash_speed_streak.visible = _streak_points.size() >= 2


func _hide_speed_streak() -> void:
	_streak_points.clear()
	if _dash_speed_streak:
		_dash_speed_streak.visible = false
		_dash_speed_streak.points = PackedVector2Array()


func _hide_dash_telegraph_only() -> void:
	if _dash_trail_root:
		_dash_trail_root.visible = false
	for m in _dash_vertex_markers:
		if is_instance_valid(m):
			m.visible = false


func _clear_dash_trail(broadcast: bool) -> void:
	_client_chain_active = false
	_client_chain_saw_attack = false
	_hide_dash_telegraph_only()
	_hide_speed_streak()
	if visual:
		visual.flip_h = false
	if broadcast and _is_online_host():
		rpc("_rpc_clear_dash_trail")


@rpc("authority", "call_remote", "reliable")
func _rpc_start_dash_chain(waypoints: PackedVector2Array, grow_time: float, hold_time: float) -> void:
	_client_chain_waypoints.clear()
	for wp in waypoints:
		_client_chain_waypoints.append(wp)
	_client_chain_cum = _compute_cumulative_lengths(_client_chain_waypoints)
	_client_chain_total_len = _client_chain_cum[_client_chain_cum.size() - 1] if not _client_chain_cum.is_empty() else 0.0
	_client_chain_grow = maxf(grow_time, 0.01)
	_client_chain_hold = maxf(hold_time, 0.01)
	_client_chain_time = 0.0
	_client_chain_active = _client_chain_waypoints.size() >= 2
	_client_chain_saw_attack = false
	_client_last_pos = global_position
	_client_dash_seg_idx = 0
	_streak_points.clear()
	_rebuild_vertex_markers(_client_chain_waypoints)
	if _client_chain_active:
		var seg0 := _client_chain_waypoints[1] - _client_chain_waypoints[0]
		_client_dash_dir = seg0.normalized() if seg0.length_squared() > 0.0001 else _facing_dir
		_apply_dash_pose(_client_dash_dir, 0)
		_render_progressive_chain(_client_chain_waypoints, _client_chain_cum, _client_chain_total_len, 0.0, 0.0)


@rpc("authority", "call_remote", "reliable")
func _rpc_clear_dash_trail() -> void:
	_clear_dash_trail(false)


func _update_client_dash_chain(delta: float) -> void:
	if state == State.ATTACK:
		_client_chain_saw_attack = true
	_client_chain_time += delta
	var launch_t := _client_chain_grow + _client_chain_hold
	if _client_chain_time < launch_t:
		var grow_t := clampf(_client_chain_time / _client_chain_grow, 0.0, 1.0)
		var hold_t := clampf((_client_chain_time - _client_chain_grow) / _client_chain_hold, 0.0, 1.0)
		_render_progressive_chain(_client_chain_waypoints, _client_chain_cum, _client_chain_total_len, grow_t, hold_t)
		var tf := mini(int(grow_t * 4.0), DASH_TELEGRAPH_LAST_FRAME)
		_apply_dash_pose(_client_dash_dir, tf)
		_client_last_pos = global_position
	else:
		_hide_dash_telegraph_only()
		_update_speed_streak(global_position + FEET_OFFSET)
		while _client_dash_seg_idx < _client_chain_waypoints.size() - 2:
			if global_position.distance_to(_client_chain_waypoints[_client_dash_seg_idx + 1]) <= 36.0:
				_client_dash_seg_idx += 1
			else:
				break
		var move_dir := _client_dash_dir
		var net_delta := _net_target_pos - global_position
		var step_delta := global_position - _client_last_pos
		if net_delta.length_squared() > 16.0:
			move_dir = net_delta.normalized()
		elif step_delta.length_squared() > 1.0:
			move_dir = step_delta.normalized()
		elif _client_dash_seg_idx < _client_chain_waypoints.size() - 1:
			var seg_vec := _client_chain_waypoints[_client_dash_seg_idx + 1] - _client_chain_waypoints[_client_dash_seg_idx]
			if seg_vec.length_squared() > 0.0001:
				move_dir = seg_vec.normalized()
		_client_dash_dir = move_dir
		_apply_dash_pose(_client_dash_dir, DASH_HOLD_FRAME)
		_client_last_pos = global_position
		if _client_chain_time > launch_t + 3.5:
			_clear_dash_trail(false)


func _try_dash_hit() -> void:
	if _dash_has_hit or hitbox == null:
		return
	for body in hitbox.get_overlapping_bodies():
		var dmg := body.get_node_or_null("Damageable") as Damageable
		if dmg == null or dmg.team == damageable.team:
			continue
		var info := make_hit_info(get_attack_damage(), _attack_dir * dash_knockback, _dash_hit_id)
		if dmg.take_damage(info):
			_dash_has_hit = true
			return


# ---------------------------------------------------------------- Phase 3: Cổng triệu hồi (không thường xuyên)

func _start_p3_portal_summon() -> void:
	attack_duration = _summon_duration
	_summon_done = false
	_summon_cooldown_left = summon_cooldown
	_p3_attacks_since_summon = 0
	_pending_portal_positions.clear()

	var slots := maxi(max_summoned_drones - _alive_summoned_count(), 0)
	var to_spawn := mini(slots, 2)
	for i in to_spawn:
		var angle := _attack_dir.angle() + (0.9 if i == 0 else -0.9) + randf_range(-0.25, 0.25)
		var dir := Vector2(cos(angle), sin(angle))
		var dist := summon_radius
		var ray := PhysicsRayQueryParameters2D.create(
			global_position,
			global_position + dir * (summon_radius + 24.0),
			LAYER_WORLD,
			[get_rid()]
		)
		var hit := get_world_2d().direct_space_state.intersect_ray(ray)
		if not hit.is_empty():
			dist = maxf(global_position.distance_to(hit["position"] as Vector2) - 28.0, 32.0)
		_pending_portal_positions.append(global_position + dir * dist)

	_spawn_summon_portals(_pending_portal_positions)
	if _is_online_host() and not _pending_portal_positions.is_empty():
		var packed := PackedVector2Array(_pending_portal_positions)
		rpc("_rpc_show_summon_portals", packed)

	if _telegraph_ring:
		_telegraph_ring.texture = SUMMON_PORTAL_TEX
		_telegraph_ring.visible = true
		_telegraph_ring.scale = Vector2(0.65, 0.65)
		_telegraph_ring.modulate = Color(1.0, 1.0, 1.0, 0.35)
	_play_anim(ANIM_SUMMON, true)


func _process_p3_portal_summon() -> void:
	if _state_time < _summon_trigger_time:
		var t := clampf(_state_time / maxf(_summon_trigger_time, 0.01), 0.0, 1.0)
		if _telegraph_ring:
			_telegraph_ring.scale = Vector2.ONE * lerpf(0.65, 1.3, t)
			_telegraph_ring.modulate.a = lerpf(0.35, 0.9, t)
			_telegraph_ring.rotation = t * 2.2
		for portal in _portal_sprites:
			if is_instance_valid(portal):
				portal.scale = Vector2.ONE * lerpf(0.35, 1.05, t)
				portal.modulate.a = lerpf(0.3, 0.95, t)
				portal.rotation = -t * 3.0
		return
	if _telegraph_ring and _telegraph_ring.visible:
		_telegraph_ring.visible = false
	if not _summon_done:
		_summon_done = true
		_do_summon_drones()
		_clear_summon_portals()
		if _is_online_host():
			rpc("_rpc_clear_summon_portals")


func _spawn_summon_portals(positions: Array[Vector2]) -> void:
	_clear_summon_portals()
	for pos in positions:
		var portal := Sprite2D.new()
		portal.texture = SUMMON_PORTAL_TEX
		portal.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		portal.top_level = true
		portal.global_position = pos
		portal.scale = Vector2(0.35, 0.35)
		portal.modulate = Color(0.9, 0.45, 1.0, 0.35)
		portal.z_as_relative = false
		portal.z_index = 8
		add_child(portal)
		_portal_sprites.append(portal)


func _clear_summon_portals() -> void:
	for portal in _portal_sprites:
		if is_instance_valid(portal):
			portal.queue_free()
	_portal_sprites.clear()


@rpc("authority", "call_remote", "reliable")
func _rpc_show_summon_portals(positions: PackedVector2Array) -> void:
	var list: Array[Vector2] = []
	for p in positions:
		list.append(p)
	_spawn_summon_portals(list)


@rpc("authority", "call_remote", "reliable")
func _rpc_clear_summon_portals() -> void:
	_clear_summon_portals()


func _do_summon_drones() -> void:
	if _is_remote_client():
		return
	var slots := maxi(max_summoned_drones - _alive_summoned_count(), 0)
	var to_spawn := mini(slots, _pending_portal_positions.size())
	for i in to_spawn:
		var scene: PackedScene = melee_drone_scene if ((_summon_seq + i) % 2 == 0) else ranger_drone_scene
		if scene == null:
			continue
		_summon_seq += 1
		var pos := _pending_portal_positions[i]
		var node_name := "BossSummon_%d_%d" % [get_instance_id(), _summon_seq]
		var drone := _spawn_summoned_node(scene.resource_path, node_name, pos)
		if drone != null:
			_summoned_drones.append(drone)
			if _is_online_host():
				rpc("_rpc_spawn_summoned_drone", scene.resource_path, node_name, pos)


@rpc("authority", "call_remote", "reliable")
func _rpc_spawn_summoned_drone(scene_path: String, node_name: String, spawn_pos: Vector2) -> void:
	var drone := _spawn_summoned_node(scene_path, node_name, spawn_pos)
	if drone != null:
		_summoned_drones.append(drone)


func _spawn_summoned_node(scene_path: String, node_name: String, spawn_pos: Vector2) -> Node:
	var parent := get_parent()
	if parent == null or scene_path.is_empty():
		return null
	if parent.has_node(NodePath(node_name)):
		return parent.get_node(NodePath(node_name))
	var packed := load(scene_path) as PackedScene
	if packed == null:
		return null
	var drone := packed.instantiate() as Node2D
	if drone == null:
		return null
	drone.name = node_name
	drone.set_meta(&"boss_guard", true)
	drone.set_meta(&"guard_owner", String(name))
	drone.set_meta(&"enemy_type", "ranger" if scene_path.ends_with("ranger_drone.tscn") else "melee")
	parent.add_child(drone)
	drone.global_position = spawn_pos
	return drone


func register_restored_guard(guard: Node) -> void:
	if not _summoned_drones.has(guard):
		_summoned_drones.append(guard)


func _alive_summoned_count() -> int:
	var alive: Array[Node] = []
	for d in _summoned_drones:
		if is_instance_valid(d) and not (d is BaseEnemy and (d as BaseEnemy).is_dead()):
			alive.append(d)
	_summoned_drones = alive
	return _summoned_drones.size()


func _hide_telegraphs() -> void:
	if _telegraph_ring:
		_telegraph_ring.visible = false


func _on_state_entered(new_state: State, old_state: State) -> void:
	super(new_state, old_state)
	if new_state != State.ATTACK:
		_hide_telegraphs()
		_clear_dash_trail(true)
		_clear_summon_portals()
		if visual:
			visual.flip_h = false
		if hitbox:
			hitbox.set_deferred("monitoring", false)


# ---------------------------------------------------------------- Chết & boss_defeated

func die() -> void:
	if state == State.DEAD:
		return
	_hide_telegraphs()
	_clear_dash_trail(true)
	_clear_summon_portals()
	for drone in _summoned_drones:
		if is_instance_valid(drone):
			drone.queue_free()
	_summoned_drones.clear()
	if not _boss_defeated_emitted:
		_boss_defeated_emitted = true
		if _is_online_host():
			rpc("_rpc_sync_boss_defeated")
		boss_defeated.emit()
	super()


@rpc("authority", "call_remote", "reliable")
func _rpc_sync_boss_defeated() -> void:
	_hide_telegraphs()
	_clear_dash_trail(false)
	_clear_summon_portals()
	if not _boss_defeated_emitted:
		_boss_defeated_emitted = true
		boss_defeated.emit()
