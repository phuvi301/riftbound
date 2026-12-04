extends BaseEnemy
class_name GuardianBoss
## Boss Guardian 3 phase (Bước 5) dùng spritesheet 8 hướng `boss_*`.
## Ngưỡng chuyển phase theo HP: Phase 1 (100-66%), Phase 2 (66-33%), Phase 3 (33-0%).
## Ba chiêu khớp phase trong `sheet-index.json`:
## - `attack_bullet_ring` (10 frame): charge (1-4) -> ring (5-7, bắn vòng đạn xoay lệch) -> recovery (8-10).
## - `attack_line_dash` (10 frame): telegraph (1-4, vạch đỏ) -> dash (5-7, lao nhanh + hitbox) -> recovery (8-10).
## - `attack_summon_drones` (10 frame): triệu hồi melee/ranger drone có giới hạn số lượng sống.

signal phase_changed(phase: int)
signal boss_defeated

enum Pattern { BULLET_RING, LINE_DASH, SUMMON_DRONES }

@export_group("Boss Phases")
@export var phase_2_hp_ratio: float = 2.0 / 3.0
@export var phase_3_hp_ratio: float = 1.0 / 3.0
@export var phase_transition_invuln: float = 1.0
@export var phase_transition_stun: float = 0.45

@export_group("Boss Attacks")
@export var projectile_scene: PackedScene = preload("res://scenes/enemies/projectiles/enemy_bolt.tscn")
@export var melee_drone_scene: PackedScene = preload("res://scenes/enemies/melee_drone/melee_drone.tscn")
@export var ranger_drone_scene: PackedScene = preload("res://scenes/enemies/ranger_drone/ranger_drone.tscn")
@export var ring_bolt_speed: float = 240.0
@export var ring_damage_mult: float = 0.8
@export var dash_speed_base: float = 460.0
@export var dash_knockback: float = 300.0
@export var dash_telegraph_width: float = 48.0
@export var max_summoned_drones: int = 2
@export var summon_radius: float = 72.0

const ANIM_RING := &"attack_bullet_ring"
const ANIM_DASH := &"attack_line_dash"
const ANIM_SUMMON := &"attack_summon_drones"
const ATTACK_FPS: float = 10.0

## Bảng thông số theo từng phase (1..3).
const PHASE_CONFIG := {
	1: {
		"cooldown": 1.6,
		"speed_mult": 1.0,
		"dash_speed_mult": 1.0,
	},
	2: {
		"cooldown": 1.25,
		"speed_mult": 1.12,
		"dash_speed_mult": 1.15,
	},
	3: {
		"cooldown": 0.95,
		"speed_mult": 1.25,
		"dash_speed_mult": 1.28,
	},
}

var current_phase: int = 1

var _base_move_speed: float = 70.0
var _pattern: Pattern = Pattern.BULLET_RING
var _attack_dir: Vector2 = Vector2.DOWN

var _ring_waves_fired: int = 0
var _dash_hit_id: int = 0
var _dash_has_hit: bool = false
var _summon_done: bool = false
var _summon_seq: int = 0
var _summoned_drones: Array[Node] = []
var _boss_defeated_emitted: bool = false

# Cửa sổ thời gian khớp sheet-index.json (có mặc định an toàn cho 10 frame @ 10 fps).
var _ring_start: float = 0.4
var _ring_duration: float = 1.0

var _dash_telegraph_end: float = 0.4
var _dash_start: float = 0.4
var _dash_end: float = 0.7
var _dash_duration: float = 1.0

var _summon_trigger_time: float = 0.5
var _summon_duration: float = 1.0

const TELEGRAPH_RING_TEX: Texture2D = preload("res://assets/sprites/vfx/telegraph_ring.png")
const SUMMON_PORTAL_TEX: Texture2D = preload("res://assets/sprites/vfx/summon_portal.png")

var _telegraph_lane: Polygon2D
var _telegraph_ring: Sprite2D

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


func _cache_phase_windows() -> void:
	var rw := get_redrawn_phase_window("attack_bullet_ring", "ring")
	if not rw.is_empty():
		_ring_start = float(rw["start_time"])
	var r_dur := get_redrawn_state_duration("attack_bullet_ring")
	if r_dur > 0.0:
		_ring_duration = r_dur

	var dt := get_redrawn_phase_window("attack_line_dash", "telegraph")
	if not dt.is_empty():
		_dash_telegraph_end = float(dt["end_time"])
	var dw := get_redrawn_phase_window("attack_line_dash", "dash")
	if not dw.is_empty():
		_dash_start = float(dw["start_time"])
		_dash_end = float(dw["end_time"])
	var d_dur := get_redrawn_state_duration("attack_line_dash")
	if d_dur > 0.0:
		_dash_duration = d_dur

	var s_dur := get_redrawn_state_duration("attack_summon_drones")
	if s_dur > 0.0:
		_summon_duration = s_dur
		_summon_trigger_time = get_anim_phase_time(ATTACK_FPS, 5)


func _create_telegraphs() -> void:
	_telegraph_lane = Polygon2D.new()
	_telegraph_lane.color = Color(0.95, 0.15, 0.2, 0.35)
	_telegraph_lane.visible = false
	_telegraph_lane.z_index = -1
	add_child(_telegraph_lane)

	_telegraph_ring = Sprite2D.new()
	_telegraph_ring.texture = TELEGRAPH_RING_TEX
	_telegraph_ring.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_telegraph_ring.modulate = Color(1.0, 1.0, 1.0, 0.25)
	_telegraph_ring.visible = false
	_telegraph_ring.z_index = -1
	add_child(_telegraph_ring)


# ---------------------------------------------------------------- Phase & Debug

func _on_boss_hp_changed(cur_hp: float, max_hp: float) -> void:
	if _is_remote_client() or state == State.DEAD or max_hp <= 0.0:
		return
	var ratio := cur_hp / max_hp
	if ratio <= phase_3_hp_ratio:
		_enter_phase(3)
	elif ratio <= phase_2_hp_ratio:
		_enter_phase(2)


## Tiện ích debug (Bước 5): ép Boss chuyển sang phase kế tiếp.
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
	if hitbox:
		hitbox.set_deferred("monitoring", false)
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
	phase_changed.emit(current_phase)


func _apply_phase_stats() -> void:
	var cfg: Dictionary = PHASE_CONFIG.get(current_phase, PHASE_CONFIG[1])
	attack_cooldown = float(cfg["cooldown"])
	move_speed = _base_move_speed * float(cfg["speed_mult"])
	if nav_agent:
		nav_agent.max_speed = move_speed


# ---------------------------------------------------------------- Đòn đánh

func _perform_attack() -> void:
	if target != null and is_instance_valid(target):
		var to_t := target.global_position - global_position
		if to_t.length_squared() > 0.001:
			_attack_dir = to_t.normalized()
	set_facing_dir(_attack_dir)
	_hide_telegraphs()
	if hitbox:
		hitbox.monitoring = false

	_pattern = _pick_next_pattern()
	match _pattern:
		Pattern.BULLET_RING:
			attack_duration = _ring_duration
			_ring_waves_fired = 0
			if _telegraph_ring:
				_telegraph_ring.texture = TELEGRAPH_RING_TEX
				_telegraph_ring.visible = true
				_telegraph_ring.scale = Vector2(0.45, 0.45)
				_telegraph_ring.modulate.a = 0.25
			_play_anim(ANIM_RING, true)
		Pattern.LINE_DASH:
			attack_duration = _dash_duration
			_dash_hit_id = BaseEnemy.next_hit_id()
			_dash_has_hit = false
			_setup_dash_telegraph()
			_play_anim(ANIM_DASH, true)
		Pattern.SUMMON_DRONES:
			attack_duration = _summon_duration
			_summon_done = false
			if _telegraph_ring:
				_telegraph_ring.texture = SUMMON_PORTAL_TEX
				_telegraph_ring.visible = true
				_telegraph_ring.scale = Vector2(0.65, 0.65)
				_telegraph_ring.modulate.a = 0.35
			_play_anim(ANIM_SUMMON, true)


func _pick_next_pattern() -> Pattern:
	var ratio := damageable.current_hp / maxf(damageable.max_hp, 1.0)
	if ratio > phase_2_hp_ratio:
		return Pattern.BULLET_RING
	if ratio > phase_3_hp_ratio:
		return Pattern.LINE_DASH
	return Pattern.SUMMON_DRONES


func _setup_dash_telegraph() -> void:
	if _telegraph_lane == null:
		return
	var cfg: Dictionary = PHASE_CONFIG.get(current_phase, PHASE_CONFIG[1])
	var speed := dash_speed_base * float(cfg["dash_speed_mult"])
	var dash_len := speed * maxf(_dash_end - _dash_start, 0.1)
	var half := dash_telegraph_width * 0.5
	_telegraph_lane.rotation = _attack_dir.angle()
	_telegraph_lane.polygon = PackedVector2Array([
		Vector2(0.0, -half), Vector2(dash_len, -half),
		Vector2(dash_len, half), Vector2(0.0, half),
	])
	_telegraph_lane.color.a = 0.2
	_telegraph_lane.visible = true


func _process_attack() -> void:
	match _pattern:
		Pattern.BULLET_RING:
			_process_bullet_ring()
		Pattern.LINE_DASH:
			_process_line_dash()
		Pattern.SUMMON_DRONES:
			_process_summon_drones()
	super()


func _process_bullet_ring() -> void:
	if _state_time < _ring_start:
		if _telegraph_ring and _ring_start > 0.0:
			var t := clampf(_state_time / _ring_start, 0.0, 1.0)
			_telegraph_ring.scale = Vector2.ONE * lerpf(0.45, 1.05, t)
			_telegraph_ring.modulate.a = lerpf(0.25, 0.85, t)
			_telegraph_ring.rotation = t * 1.1
		return
	if _telegraph_ring and _telegraph_ring.visible:
		_telegraph_ring.visible = false
	if _ring_waves_fired == 0:
		_fire_bullet_ring(12, _attack_dir.angle())
		_ring_waves_fired = 1


func _fire_bullet_ring(count: int, base_angle: float) -> void:
	if projectile_scene == null:
		return
	var dmg := maxf(1.0, get_attack_damage() * ring_damage_mult)
	var base_hit_id := BaseEnemy.next_hit_id()
	for _i in range(count - 1):
		BaseEnemy.next_hit_id()
	_spawn_bolt_ring(global_position, count, base_angle, ring_bolt_speed, dmg, base_hit_id, false)
	if _is_online_host():
		rpc("_rpc_spawn_bolt_ring", global_position, count, base_angle, ring_bolt_speed, dmg, base_hit_id)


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
		audio_mgr.play_sfx("gun_shot", -2.5, randf_range(0.68, 0.76))
	for i in count:
		var bolt := projectile_scene.instantiate() as Projectile
		if bolt == null:
			continue
		var angle := base_angle + TAU * float(i) / float(count)
		var dir := Vector2(cos(angle), sin(angle))
		bolt.visual_only = is_visual_only
		bolt.hit_id = base_hit_id + i
		holder.add_child(bolt)
		bolt.setup(origin + dir * 28.0, dir, speed, dmg, &"enemy")


func _process_line_dash() -> void:
	if _state_time < _dash_start:
		if _telegraph_lane and _dash_telegraph_end > 0.0:
			_telegraph_lane.color.a = lerpf(0.2, 0.65, clampf(_state_time / _dash_telegraph_end, 0.0, 1.0))
		return
	if _telegraph_lane and _telegraph_lane.visible:
		_telegraph_lane.visible = false
	var in_dash := _state_time >= _dash_start and _state_time < _dash_end
	if hitbox:
		hitbox.monitoring = in_dash
	if in_dash:
		var cfg: Dictionary = PHASE_CONFIG.get(current_phase, PHASE_CONFIG[1])
		velocity = _attack_dir * dash_speed_base * float(cfg["dash_speed_mult"])
		_try_dash_hit()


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


func _process_summon_drones() -> void:
	if _state_time < _summon_trigger_time:
		if _telegraph_ring and _summon_trigger_time > 0.0:
			var t := clampf(_state_time / _summon_trigger_time, 0.0, 1.0)
			_telegraph_ring.scale = Vector2.ONE * lerpf(0.65, 1.35, t)
			_telegraph_ring.modulate.a = lerpf(0.35, 0.9, t)
			_telegraph_ring.rotation = t * 2.2
		return
	if _telegraph_ring and _telegraph_ring.visible:
		_telegraph_ring.visible = false
	if not _summon_done:
		_summon_done = true
		_do_summon_drones()


func _do_summon_drones() -> void:
	if _is_remote_client():
		return
	if _alive_summoned_count() > 0 or max_summoned_drones < 2:
		return
	var to_spawn := 2
	for i in to_spawn:
		var scene: PackedScene = melee_drone_scene if (i % 2 == 0) else ranger_drone_scene
		if scene == null:
			continue
		_summon_seq += 1
		var angle := TAU * float(i) / float(maxi(to_spawn, 1)) + randf_range(-0.35, 0.35)
		var pos := global_position + Vector2(cos(angle), sin(angle)) * summon_radius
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
	if _telegraph_lane:
		_telegraph_lane.visible = false
	if _telegraph_ring:
		_telegraph_ring.visible = false


func _on_state_entered(new_state: State, old_state: State) -> void:
	super(new_state, old_state)
	if new_state != State.ATTACK:
		_hide_telegraphs()
		if hitbox:
			hitbox.set_deferred("monitoring", false)


# ---------------------------------------------------------------- Chết & boss_defeated

func die() -> void:
	if state == State.DEAD:
		return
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
	if not _boss_defeated_emitted:
		_boss_defeated_emitted = true
		boss_defeated.emit()
