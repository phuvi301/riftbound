extends BaseEnemy
class_name GuardianBoss
## Boss Guardian 3 phase dùng spritesheet 8 hướng `boss_*`:
## - Phase 1 (100-66% HP): 4 họ đạn Bullet Hell (Ring, Spiral, Fan, Wall) tốc độ chậm dễ đọc để luồn lách.
## - Phase 2 (66-33% HP): Biến thể Dash đa tuyến (X, Parallel, Fan, Grid, Aimed Offset) với thứ tự
##   Sequential / Random / Outside-In kết hợp Bullet Hell nâng cấp Phase 2.
## - Phase 3 (33-0% HP): Bullet Hell Phase 3 + Dash tốc độ cao/nhịp gấp + thỉnh thoảng mở cổng triệu hồi drone.

signal phase_changed(phase: int)
signal boss_defeated

enum Pattern {
	BH_RING,
	BH_SPIRAL,
	BH_FAN,
	BH_WALL,
	DASH_PATTERN,
	P3_PORTAL_SUMMON,
}

enum RingVariant {
	ROTATING_GAP,
	DOUBLE_OFFSET,
	ALTERNATING_SPEED,
}

enum FanMode {
	AIMED,
	FIXED,
	SWEEPING,
}

enum WallOrientation {
	HORIZONTAL,
	VERTICAL,
	DIAGONAL,
}

enum DashLayout {
	X_SHAPE,
	PARALLEL,
	FAN,
	GRID,
	AIMED_OFFSET,
}

enum DashOrder {
	SEQUENTIAL,
	RANDOM,
	OUTSIDE_IN,
}

@export_group("Boss Phases")
@export var phase_2_hp_ratio: float = 2.0 / 3.0
@export var phase_3_hp_ratio: float = 1.0 / 3.0
@export var phase_transition_invuln: float = 1.0
@export var phase_transition_stun: float = 0.45

@export_group("Boss Bullet Hell")
@export var projectile_scene: PackedScene = preload("res://scenes/enemies/projectiles/enemy_bolt.tscn")
## Tốc độ đạn đã giảm ~25-35% so với bản cũ để né mượt trong phòng Boss trống.
@export var ring_bolt_speed_p1: float = 148.0
@export var ring_bolt_speed_p2: float = 166.0
@export var ring_bolt_speed_p3: float = 184.0
@export var ring_alt_slow_p1: float = 122.0
@export var ring_alt_slow_p2: float = 136.0
@export var ring_alt_slow_p3: float = 150.0
@export var ring_alt_fast_p1: float = 188.0
@export var ring_alt_fast_p2: float = 206.0
@export var ring_alt_fast_p3: float = 224.0
@export var spiral_bolt_speed_p1: float = 148.0
@export var spiral_bolt_speed_p2: float = 166.0
@export var spiral_bolt_speed_p3: float = 184.0
@export var fan_bolt_speed_p1: float = 168.0
@export var fan_bolt_speed_p2: float = 188.0
@export var fan_bolt_speed_p3: float = 208.0
@export var wall_bolt_speed_p1: float = 145.0
@export var wall_bolt_speed_p2: float = 165.0
@export var wall_bolt_speed_p3: float = 185.0
@export var ring_damage_mult: float = 0.72
@export var stream_damage_mult: float = 0.76
@export var wall_damage_mult: float = 0.75
## Hệ số giảm tốc độ đạn của drone đồng minh / triệu hồi trong trận đánh Boss.
@export var boss_encounter_drone_speed_mult: float = 0.68

@export_group("Boss Dash Patterns")
@export var dash_speed_p1: float = 920.0
@export var dash_speed_p2: float = 1100.0
@export var dash_speed_p3: float = 1280.0
@export var dash_gap_p1: float = 0.42
@export var dash_gap_p2: float = 0.32
@export var dash_gap_p3: float = 0.24
@export var dash_knockback: float = 320.0
@export var dash_trail_width: float = 18.0
@export var dash_trail_grow_time: float = 0.56
@export var dash_trail_hold_time: float = 0.52
@export var dash_wall_clearance: float = 52.0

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

## Biên lề an toàn bên trong lòng phòng Boss (872x480, góc vát 32x32).
const WALL_SPAWN_MARGIN: float = 40.0
const DASH_ARENA_MARGIN: float = 52.0
const CORNER_CHAMFER_CLEARANCE: float = 56.0
const BOSS_BOLT_DRAG_RATE: float = 0.0
const BOSS_BOLT_LIFETIME: float = 6.8
const WALL_BOLT_LIFETIME: float = 7.5
const FALLBACK_ARENA_HALF := Vector2(396.0, 200.0)

const COLOR_BOLT_FAST := Color(1.0, 0.96, 0.62, 1.0)
const COLOR_BOLT_SLOW := Color(0.68, 1.0, 0.92, 1.0)
const COLOR_BOLT_NORMAL := Color(1.0, 1.0, 1.0, 1.0)

## Bảng thông số theo từng phase (1..3).
const PHASE_CONFIG := {
	1: {
		"cooldown": 1.35,
		"recover": 0.65,
		"speed_mult": 1.0,
	},
	2: {
		"cooldown": 1.08,
		"recover": 0.56,
		"speed_mult": 1.12,
	},
	3: {
		"cooldown": 0.88,
		"recover": 0.48,
		"speed_mult": 1.24,
	},
}

const TELEGRAPH_RING_TEX: Texture2D = preload("res://assets/sprites/vfx/telegraph_ring.png")
const SUMMON_PORTAL_TEX: Texture2D = preload("res://assets/sprites/vfx/summon_portal.png")

var current_phase: int = 1

var _base_move_speed: float = 70.0
var _arena_fallback_center: Vector2 = Vector2.ZERO
var _pattern: Pattern = Pattern.BH_RING
var _attack_dir: Vector2 = Vector2.DOWN

# Hàng đợi xoay vòng để các mẫu đòn đa dạng, không bị lặp liên tiếp.
var _bh_bag: Array[Pattern] = []
var _ring_variant_cursor: int = 0
var _fan_mode_cursor: int = 0
var _wall_orient_cursor: int = 0
var _dash_layout_bag: Array[DashLayout] = []
var _dash_order_cursor: int = 0
var _last_was_dash: bool = false

# Trạng thái đòn Bullet Hell hiện tại.
var _bh_cfg: Dictionary = {}
var _bh_charge_time: float = 0.36
var _bh_events_fired: int = 0
var _bh_events_total: int = 0
var _bh_spiral_angle: float = 0.0
var _bh_spiral_cur_dir: float = 1.0
var _bh_spiral_reversed_cue_done: bool = false
var _bh_wall_preview_shown_for: int = -1

# Trạng thái đòn Dash đa tuyến (Host).
var _dash_cfg: Dictionary = {}
var _dash_segments: Array[Dictionary] = []
var _dash_speed_active: float = 1100.0
var _dash_gap_active: float = 0.32
var _dash_grow_active: float = 0.52
var _dash_hold_active: float = 0.50
var _dash_launch_time: float = 1.02
var _dash_max_duration: float = 6.0
var _dash_seg_index: int = 0
var _dash_in_gap: bool = false
var _dash_gap_elapsed: float = 0.0
var _dash_gap_duration: float = 0.32
var _dash_gap_from: Vector2 = Vector2.ZERO
var _dash_seg_elapsed: float = 0.0
var _dash_started_exec: bool = false
var _dash_hit_id: int = 0
var _dash_has_hit: bool = false
var _dash_arrived: bool = false
var _dash_recovery_started: bool = false
var _streak_points: Array[Vector2] = []

# Trạng thái đồng bộ Dash đa tuyến cho client từ xa.
var _client_dash_active: bool = false
var _client_dash_saw_attack: bool = false
var _client_dash_time: float = 0.0
var _client_dash_grow: float = 0.52
var _client_dash_hold: float = 0.50
var _client_dash_gap: float = 0.32
var _client_dash_segments: Array[Dictionary] = []
var _client_dash_seg_idx: int = 0
var _client_dash_in_dash: bool = false
var _client_last_pos: Vector2 = Vector2.ZERO
var _client_dash_dir: Vector2 = Vector2.DOWN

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
var _watched_enemy_parent: Node = null

# Node hiệu ứng telegraph & vệt dash / vệt cảnh báo Wall.
var _telegraph_ring: Sprite2D
var _dash_trail_root: Node2D
var _dash_line_outers: Array[Line2D] = []
var _dash_line_inners: Array[Line2D] = []
var _dash_start_markers: Array[Sprite2D] = []
var _dash_end_markers: Array[Sprite2D] = []
var _dash_speed_streak: Line2D
var _wall_telegraph_root: Node2D
var _wall_telegraph_lines: Array[Line2D] = []
var _wall_telegraph_timer: float = 0.0
var _wall_telegraph_duration: float = 0.35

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
	_arena_fallback_center = global_position
	_cache_phase_windows()
	_apply_phase_stats()
	if hitbox:
		hitbox.monitoring = false
	_create_telegraphs()
	if damageable and not damageable.hp_changed.is_connected(_on_boss_hp_changed):
		damageable.hp_changed.connect(_on_boss_hp_changed)
	_attach_boss_room_drone_watcher()


func _exit_tree() -> void:
	_detach_boss_room_drone_watcher()


func _physics_process(delta: float) -> void:
	if _summon_cooldown_left > 0.0:
		_summon_cooldown_left = maxf(_summon_cooldown_left - delta, 0.0)
	_update_wall_telegraph(delta)
	super(delta)
	if _is_remote_client() and _client_dash_active:
		_update_client_dash_pattern(delta)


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

	# Gốc vệt cảnh báo Dash đa tuyến ở tọa độ thế giới (top_level, z_index = 10).
	_dash_trail_root = Node2D.new()
	_dash_trail_root.top_level = true
	_dash_trail_root.global_position = Vector2.ZERO
	_dash_trail_root.visible = false
	_dash_trail_root.z_as_relative = false
	_dash_trail_root.z_index = 10
	add_child(_dash_trail_root)

	# Vệt tốc độ ngắn bám theo Boss khi đang lao siêu tốc.
	_dash_speed_streak = Line2D.new()
	_dash_speed_streak.top_level = true
	_dash_speed_streak.global_position = Vector2.ZERO
	_dash_speed_streak.width = 22.0
	_dash_speed_streak.joint_mode = Line2D.LINE_JOINT_ROUND
	_dash_speed_streak.begin_cap_mode = Line2D.LINE_CAP_ROUND
	_dash_speed_streak.end_cap_mode = Line2D.LINE_CAP_ROUND
	var grad := Gradient.new()
	grad.set_color(0, Color(1.0, 0.15, 0.22, 0.0))
	grad.set_color(1, Color(1.0, 0.45, 0.3, 0.85))
	_dash_speed_streak.gradient = grad
	_dash_speed_streak.visible = false
	_dash_speed_streak.z_as_relative = false
	_dash_speed_streak.z_index = 10
	add_child(_dash_speed_streak)

	# Gốc cảnh báo biên Wall (hiển thị 2 đoạn cạnh tường có khoảng trống ở khe né).
	_wall_telegraph_root = Node2D.new()
	_wall_telegraph_root.top_level = true
	_wall_telegraph_root.global_position = Vector2.ZERO
	_wall_telegraph_root.visible = false
	_wall_telegraph_root.z_as_relative = false
	_wall_telegraph_root.z_index = 9
	add_child(_wall_telegraph_root)
	for _i in 2:
		var wl := Line2D.new()
		wl.width = 8.0
		wl.default_color = Color(0.42, 1.0, 0.45, 0.65)
		wl.begin_cap_mode = Line2D.LINE_CAP_ROUND
		wl.end_cap_mode = Line2D.LINE_CAP_ROUND
		wl.visible = false
		_wall_telegraph_root.add_child(wl)
		_wall_telegraph_lines.append(wl)


# ---------------------------------------------------------------- Giảm tốc đạn drone trong trận Boss

func _attach_boss_room_drone_watcher() -> void:
	var parent := get_parent()
	if parent == null:
		return
	_watched_enemy_parent = parent
	for sibling in parent.get_children():
		_apply_boss_encounter_speed_mult(sibling)
	if not parent.child_entered_tree.is_connected(_on_boss_room_enemy_added):
		parent.child_entered_tree.connect(_on_boss_room_enemy_added)


func _detach_boss_room_drone_watcher() -> void:
	if _watched_enemy_parent != null and is_instance_valid(_watched_enemy_parent):
		if _watched_enemy_parent.child_entered_tree.is_connected(_on_boss_room_enemy_added):
			_watched_enemy_parent.child_entered_tree.disconnect(_on_boss_room_enemy_added)
	_watched_enemy_parent = null


func _on_boss_room_enemy_added(node: Node) -> void:
	if state == State.DEAD or _is_dying:
		return
	_apply_boss_encounter_speed_mult(node)


## Áp hệ số giảm tốc độ đạn cho drone hỗ trợ / drone triệu hồi trong trận Boss (không ảnh hưởng phòng thường).
func _apply_boss_encounter_speed_mult(node: Node) -> void:
	if node == null or node == self or not is_instance_valid(node):
		return
	if node.get_meta(&"boss_proj_speed_scaled", false):
		return
	var mult := clampf(boss_encounter_drone_speed_mult, 0.25, 1.0)
	var scaled := false
	if "projectile_speed" in node:
		var base_spd: float = float(node.get("projectile_speed"))
		node.set("projectile_speed", base_spd * mult)
		scaled = true
	if "core_burst_speed" in node:
		var base_burst: float = float(node.get("core_burst_speed"))
		node.set("core_burst_speed", base_burst * mult)
		scaled = true
	if scaled:
		node.set_meta(&"boss_proj_speed_scaled", true)
		node.set_meta(&"boss_proj_speed_mult", mult)


# ---------------------------------------------------------------- Hình học đấu trường phòng Boss

func _find_parent_room() -> Node2D:
	var cur := get_parent()
	while cur != null:
		if cur is Node2D and (cur.has_method("get_playable_inner_rect") or cur is RoomBase):
			return cur as Node2D
		cur = cur.get_parent()
	return null


## Trả về hình chữ nhật lòng phòng Boss (tọa độ thế giới) đã thu vào `margin` px từ tường.
func get_arena_bounds_world(margin: float = WALL_SPAWN_MARGIN) -> Rect2:
	var raw_rect: Rect2
	var room := _find_parent_room()
	if room != null:
		if room.has_method("get_playable_inner_rect"):
			var local_rect: Rect2 = room.call("get_playable_inner_rect")
			raw_rect = Rect2(room.global_position + local_rect.position, local_rect.size)
		else:
			raw_rect = Rect2(room.global_position + Vector2(-436.0, -224.0), Vector2(872.0, 480.0))
	else:
		var center := _arena_fallback_center if _arena_fallback_center != Vector2.ZERO else global_position
		raw_rect = Rect2(center - FALLBACK_ARENA_HALF, FALLBACK_ARENA_HALF * 2.0)

	var safe_m := clampf(margin, 0.0, minf(raw_rect.size.x, raw_rect.size.y) * 0.4)
	return raw_rect.grow(-safe_m)


func _get_raw_arena_world_rect() -> Rect2:
	return get_arena_bounds_world(0.0)


## Kẹp điểm an toàn bên trong lòng phòng Boss (kể cả né 4 góc vát 45° kích thước 32x32).
func _clamp_point_to_arena(pt: Vector2, margin: float = DASH_ARENA_MARGIN) -> Vector2:
	var safe := get_arena_bounds_world(margin)
	var out := Vector2(
		clampf(pt.x, safe.position.x, safe.end.x),
		clampf(pt.y, safe.position.y, safe.end.y)
	)
	var raw := _get_raw_arena_world_rect()
	var bevel := maxf(CORNER_CHAMFER_CLEARANCE, margin * 1.15)
	# Góc trên-trái: (out.x - raw.left) + (out.y - raw.top) >= bevel
	var d_tl := (out.x - raw.position.x) + (out.y - raw.position.y)
	if d_tl < bevel:
		var push := (bevel - d_tl) * 0.5 + 1.0
		out += Vector2(push, push)
	# Góc trên-phải
	var d_tr := (raw.end.x - out.x) + (out.y - raw.position.y)
	if d_tr < bevel:
		var push := (bevel - d_tr) * 0.5 + 1.0
		out += Vector2(-push, push)
	# Góc dưới-trái
	var d_bl := (out.x - raw.position.x) + (raw.end.y - out.y)
	if d_bl < bevel:
		var push := (bevel - d_bl) * 0.5 + 1.0
		out += Vector2(push, -push)
	# Góc dưới-phải
	var d_br := (raw.end.x - out.x) + (raw.end.y - out.y)
	if d_br < bevel:
		var push := (bevel - d_br) * 0.5 + 1.0
		out += Vector2(-push, -push)
	out.x = clampf(out.x, safe.position.x, safe.end.x)
	out.y = clampf(out.y, safe.position.y, safe.end.y)
	return out


func _is_point_clear_of_walls(pt: Vector2, margin: float = WALL_SPAWN_MARGIN) -> bool:
	var safe := get_arena_bounds_world(margin * 0.75)
	if not safe.has_point(pt):
		return false
	var raw := _get_raw_arena_world_rect()
	var bevel := CORNER_CHAMFER_CLEARANCE
	if (pt.x - raw.position.x) + (pt.y - raw.position.y) < bevel:
		return false
	if (raw.end.x - pt.x) + (pt.y - raw.position.y) < bevel:
		return false
	if (pt.x - raw.position.x) + (raw.end.y - pt.y) < bevel:
		return false
	if (raw.end.x - pt.x) + (raw.end.y - pt.y) < bevel:
		return false
	if is_inside_tree() and get_world_2d() != null:
		var q := PhysicsPointQueryParameters2D.new()
		q.position = pt
		q.collision_mask = LAYER_WORLD
		q.collide_with_bodies = true
		q.collide_with_areas = false
		if not get_world_2d().direct_space_state.intersect_point(q, 1).is_empty():
			return false
	return true


## Cắt đoạn thẳng [a, b] vào hình chữ nhật `rect` (thuật toán Liang-Barsky).
static func _clip_segment_to_rect(a: Vector2, b: Vector2, rect: Rect2) -> PackedVector2Array:
	var dx := b.x - a.x
	var dy := b.y - a.y
	var t0 := 0.0
	var t1 := 1.0
	var p_vals := PackedFloat32Array([-dx, dx, -dy, dy])
	var q_vals := PackedFloat32Array([
		a.x - rect.position.x,
		rect.end.x - a.x,
		a.y - rect.position.y,
		rect.end.y - a.y,
	])
	for i in 4:
		var p := p_vals[i]
		var q := q_vals[i]
		if absf(p) < 0.00001:
			if q < 0.0:
				return PackedVector2Array()
		else:
			var r := q / p
			if p < 0.0:
				if r > t1:
					return PackedVector2Array()
				if r > t0:
					t0 = r
			else:
				if r < t0:
					return PackedVector2Array()
				if r < t1:
					t1 = r
	if t1 <= t0:
		return PackedVector2Array()
	return PackedVector2Array([a.lerp(b, t0), a.lerp(b, t1)])


## Phản hồi dạng sóng tam giác giữ giá trị dịch khe gọn trong [min_v, max_v].
static func _ping_pong_range(val: float, min_v: float, max_v: float) -> float:
	var span := maxf(max_v - min_v, 0.001)
	var shifted := val - min_v
	var period := span * 2.0
	var m := fposmod(shifted, period)
	if m <= span:
		return min_v + m
	return max_v - (m - span)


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

## Cho phép gọi đích danh một mẫu đòn (dùng cho test headless hoặc debug).
func start_custom_pattern(pattern: Pattern, custom_cfg: Dictionary = {}) -> void:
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
	_pattern = pattern
	state = State.ATTACK
	_state_time = 0.0
	_dispatch_pattern_start(pattern, custom_cfg)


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

	_dispatch_pattern_start(_pattern, {})


func _dispatch_pattern_start(pattern: Pattern, custom_cfg: Dictionary) -> void:
	match pattern:
		Pattern.BH_RING:
			_start_bh_ring(custom_cfg)
		Pattern.BH_SPIRAL:
			_start_bh_spiral(custom_cfg)
		Pattern.BH_FAN:
			_start_bh_fan(custom_cfg)
		Pattern.BH_WALL:
			_start_bh_wall(custom_cfg)
		Pattern.DASH_PATTERN:
			_start_dash_pattern(custom_cfg)
		Pattern.P3_PORTAL_SUMMON:
			_start_p3_portal_summon()


func _pick_next_pattern() -> Pattern:
	if current_phase == 1:
		return _pick_bullet_hell_pattern()
	if current_phase == 2:
		var do_dash := randf() < (0.35 if _last_was_dash else 0.72)
		_last_was_dash = do_dash
		return Pattern.DASH_PATTERN if do_dash else _pick_bullet_hell_pattern()
	# Phase 3: triệu hồi drone không thường xuyên + kết hợp Bullet Hell P3 và Dash đa tuyến P3.
	if (
		_summon_cooldown_left <= 0.0
		and _p3_attacks_since_summon >= summon_min_turns_between
		and _alive_summoned_count() < max_summoned_drones
		and randf() < 0.45
	):
		return Pattern.P3_PORTAL_SUMMON
	var do_dash_p3 := randf() < (0.32 if _last_was_dash else 0.56)
	_last_was_dash = do_dash_p3
	if do_dash_p3:
		return Pattern.DASH_PATTERN
	return _pick_bullet_hell_pattern()


func _pick_bullet_hell_pattern() -> Pattern:
	if _bh_bag.is_empty():
		_bh_bag = [
			Pattern.BH_RING,
			Pattern.BH_SPIRAL,
			Pattern.BH_FAN,
			Pattern.BH_WALL,
		]
		_bh_bag.shuffle()
	return _bh_bag.pop_back()


func _pick_next_dash_layout() -> DashLayout:
	if _dash_layout_bag.is_empty():
		_dash_layout_bag = [
			DashLayout.X_SHAPE,
			DashLayout.PARALLEL,
			DashLayout.FAN,
			DashLayout.GRID,
			DashLayout.AIMED_OFFSET,
		]
		_dash_layout_bag.shuffle()
	return _dash_layout_bag.pop_back()


func _pick_next_dash_order() -> DashOrder:
	var orders: Array[DashOrder] = [DashOrder.SEQUENTIAL, DashOrder.OUTSIDE_IN, DashOrder.RANDOM]
	var chosen := orders[_dash_order_cursor % orders.size()]
	_dash_order_cursor += 1
	return chosen


func _process_attack() -> void:
	match _pattern:
		Pattern.BH_RING:
			_process_bh_ring()
		Pattern.BH_SPIRAL:
			_process_bh_spiral()
		Pattern.BH_FAN:
			_process_bh_fan()
		Pattern.BH_WALL:
			_process_bh_wall()
		Pattern.DASH_PATTERN:
			_process_dash_pattern()
		Pattern.P3_PORTAL_SUMMON:
			_process_p3_portal_summon()
	super()


func _update_visual() -> void:
	if state == State.ATTACK and _pattern == Pattern.DASH_PATTERN:
		return
	super()


func _restore_client_dash_visual_state() -> void:
	if _client_dash_dir.length_squared() > 0.0001:
		set_facing_dir(_client_dash_dir)
	if visual != null:
		var is_nw := (_directional_art and BaseEnemy._dir_suffix(_client_dash_dir) == "nw")
		visual.flip_h = (is_nw and visual.animation == StringName("%s_ne" % String(ANIM_DASH)))


func _play_anim(base_anim: StringName, from_start: bool = false) -> void:
	if _is_remote_client() and _client_dash_active:
		if state == State.ATTACK:
			_client_dash_saw_attack = true
		if state == State.DEAD or state == State.STUNNED:
			_clear_dash_trail(false)
		elif String(base_anim).begins_with(String(ANIM_DASH)):
			_restore_client_dash_visual_state()
			return
		elif state != State.ATTACK:
			if _client_dash_saw_attack:
				_clear_dash_trail(false)
			else:
				_restore_client_dash_visual_state()
				return
	super(base_anim, from_start)


# ---------------------------------------------------------------- Bộ cấu hình Bullet Hell (Ring / Spiral / Fan / Wall)

func _phase_value_f(phase: int, p1: float, p2: float, p3: float) -> float:
	if phase >= 3:
		return p3
	if phase == 2:
		return p2
	return p1


func _phase_value_i(phase: int, p1: int, p2: int, p3: int) -> int:
	if phase >= 3:
		return p3
	if phase == 2:
		return p2
	return p1


## Xây dựng cấu hình họ Ring (hỗ trợ bullet_count, gap_count, gap_positions, Rotating Gap, Double Offset, Alternating Speed).
func build_ring_config(phase: int, variant: RingVariant, base_angle: float = 0.0) -> Dictionary:
	var p := clampi(phase, 1, 3)
	var spin_dir := 1.0 if randf() < 0.5 else -1.0
	var bullet_count := _phase_value_i(p, 16, 20, 24)
	var gap_count := _phase_value_i(p, 3, 3, 2)
	var gap_width := _phase_value_f(p, 0.50, 0.43, 0.36)
	var wave_count := _phase_value_i(p, 4, 5, 6)
	var wave_interval := _phase_value_f(p, 0.48, 0.40, 0.34)
	var double_delay := _phase_value_f(p, 0.20, 0.17, 0.14)
	var rot_step := spin_dir * _phase_value_f(p, 0.28, 0.32, 0.36)

	match variant:
		RingVariant.ROTATING_GAP:
			bullet_count = _phase_value_i(p, 18, 22, 26)
			wave_count = _phase_value_i(p, 5, 6, 7)
			gap_count = _phase_value_i(p, 3, 3, 2)
		RingVariant.DOUBLE_OFFSET:
			bullet_count = _phase_value_i(p, 14, 18, 22)
			wave_count = _phase_value_i(p, 3, 4, 5)
			wave_interval = _phase_value_f(p, 0.66, 0.56, 0.48)
			gap_count = 2
		RingVariant.ALTERNATING_SPEED:
			bullet_count = _phase_value_i(p, 16, 20, 24)
			wave_count = _phase_value_i(p, 4, 5, 6)
			wave_interval = _phase_value_f(p, 0.58, 0.50, 0.42)
			gap_count = 2

	var gap_positions := PackedFloat32Array()
	if gap_count > 0:
		gap_positions.resize(gap_count)
		for g in gap_count:
			gap_positions[g] = wrapf(base_angle + TAU * float(g) / float(gap_count), -PI, PI)

	return {
		"variant": variant,
		"bullet_count": bullet_count,
		"gap_count": gap_count,
		"gap_positions": gap_positions,
		"gap_width_rad": gap_width,
		"wave_count": wave_count,
		"wave_interval": wave_interval,
		"double_ring_delay": double_delay,
		"gap_rotation_step": rot_step,
		"base_angle": base_angle,
		"base_speed": _phase_value_f(p, ring_bolt_speed_p1, ring_bolt_speed_p2, ring_bolt_speed_p3),
		"speed_slow": _phase_value_f(p, ring_alt_slow_p1, ring_alt_slow_p2, ring_alt_slow_p3),
		"speed_fast": _phase_value_f(p, ring_alt_fast_p1, ring_alt_fast_p2, ring_alt_fast_p3),
	}


## Tính danh sách góc, tốc độ và màu gợi ý cho một đợt vòng đạn Ring.
func compute_ring_wave(cfg: Dictionary, wave_idx: int, sub_ring: int = 0) -> Dictionary:
	var variant: RingVariant = int(cfg.get("variant", RingVariant.ROTATING_GAP)) as RingVariant
	var bullet_count: int = maxi(int(cfg.get("bullet_count", 16)), 4)
	var gap_count: int = maxi(int(cfg.get("gap_count", 0)), 0)
	var gap_width: float = maxf(float(cfg.get("gap_width_rad", 0.42)), 0.0)
	var base_angle: float = float(cfg.get("base_angle", 0.0))
	var rot_step: float = float(cfg.get("gap_rotation_step", 0.30))
	var base_speed: float = float(cfg.get("base_speed", ring_bolt_speed_p1))
	var speed_slow: float = float(cfg.get("speed_slow", ring_alt_slow_p1))
	var speed_fast: float = float(cfg.get("speed_fast", ring_alt_fast_p1))

	var gap_positions: PackedFloat32Array = cfg.get("gap_positions", PackedFloat32Array())
	if gap_positions.is_empty() and gap_count > 0:
		gap_positions = PackedFloat32Array()
		gap_positions.resize(gap_count)
		for g in gap_count:
			gap_positions[g] = wrapf(base_angle + TAU * float(g) / float(gap_count), -PI, PI)

	var half_step := (PI / float(bullet_count)) if (variant == RingVariant.DOUBLE_OFFSET and sub_ring == 1) else 0.0
	var gap_rot := (float(wave_idx) * rot_step) if (variant == RingVariant.ROTATING_GAP) else 0.0
	var half_gap := gap_width * 0.5

	var angles := PackedFloat32Array()
	var speeds := PackedFloat32Array()
	var tints := PackedColorArray()

	for i in bullet_count:
		var ang := base_angle + half_step + TAU * float(i) / float(bullet_count)
		var in_gap := false
		for g_idx in gap_positions.size():
			var g_ang := gap_positions[g_idx] + gap_rot
			if absf(angle_difference(ang, g_ang)) < half_gap:
				in_gap = true
				break
		if in_gap:
			continue
		angles.append(ang)
		if variant == RingVariant.ALTERNATING_SPEED:
			var is_fast := ((i + wave_idx) % 2 == 0)
			speeds.append(speed_fast if is_fast else speed_slow)
			tints.append(COLOR_BOLT_FAST if is_fast else COLOR_BOLT_SLOW)
		else:
			speeds.append(base_speed)
			tints.append(COLOR_BOLT_NORMAL)

	return {
		"angles": angles,
		"speeds": speeds,
		"tints": tints,
	}


## Xây dựng cấu hình họ Spiral (hỗ trợ arm_count, rotation_direction, rotation_speed, đảo chiều giữa chừng).
func build_spiral_config(phase: int, base_angle: float = 0.0, reverse_mid: bool = true) -> Dictionary:
	var p := clampi(phase, 1, 3)
	var steps_total := _phase_value_i(p, 18, 22, 26)
	return {
		"arm_count": _phase_value_i(p, 3, 4, 5),
		"rotation_direction": 1.0 if randf() < 0.5 else -1.0,
		"rotation_speed": _phase_value_f(p, 1.85, 2.20, 2.55),
		"step_interval": _phase_value_f(p, 0.115, 0.100, 0.088),
		"steps_total": steps_total,
		"reverse_mid_pattern": reverse_mid,
		"reverse_step": steps_total / 2,
		"reverse_pause": _phase_value_f(p, 0.26, 0.22, 0.18),
		"bolt_speed": _phase_value_f(p, spiral_bolt_speed_p1, spiral_bolt_speed_p2, spiral_bolt_speed_p3),
		"base_angle": base_angle,
	}


## Xây dựng cấu hình họ Fan (hỗ trợ bullet_count, spread_angle, AIMED / FIXED / SWEEPING).
func build_fan_config(phase: int, mode: FanMode, base_angle: float = 0.0) -> Dictionary:
	var p := clampi(phase, 1, 3)
	var is_sweep := (mode == FanMode.SWEEPING)
	return {
		"mode": mode,
		"bullet_count": _phase_value_i(p, 4, 5, 6) if is_sweep else _phase_value_i(p, 5, 7, 9),
		"spread_angle": _phase_value_f(p, 0.56, 0.68, 0.80) if is_sweep else _phase_value_f(p, 0.92, 1.14, 1.36),
		"wave_count": _phase_value_i(p, 9, 11, 13) if is_sweep else _phase_value_i(p, 5, 6, 7),
		"wave_interval": _phase_value_f(p, 0.18, 0.15, 0.13) if is_sweep else _phase_value_f(p, 0.34, 0.28, 0.24),
		"sweep_amplitude": _phase_value_f(p, 0.78, 0.86, 0.94),
		"sweep_cycles": 1.5,
		"sweep_sign": 1.0 if randf() < 0.5 else -1.0,
		"bolt_speed": _phase_value_f(p, fan_bolt_speed_p1, fan_bolt_speed_p2, fan_bolt_speed_p3),
		"base_angle": base_angle,
	}


## Xây dựng cấu hình họ Wall (ngang / dọc / chéo + khe né di chuyển qua từng đợt).
func build_wall_config(phase: int, orientation: WallOrientation) -> Dictionary:
	var p := clampi(phase, 1, 3)
	var arena := get_arena_bounds_world(WALL_SPAWN_MARGIN)
	var arena_center := arena.get_center()
	var player_pos := target.global_position if (target != null and is_instance_valid(target)) else arena_center

	# Chọn cạnh xuất phát xa người chơi hơn để luôn có thời gian đọc khe né.
	var travel_sign := 1
	if orientation == WallOrientation.HORIZONTAL:
		travel_sign = 1 if player_pos.y >= arena_center.y else -1
	elif orientation == WallOrientation.VERTICAL:
		travel_sign = 1 if player_pos.x >= arena_center.x else -1

	var diag_corner := 0
	if orientation == WallOrientation.DIAGONAL:
		var corners: Array[Vector2] = [
			arena.position,
			Vector2(arena.end.x, arena.position.y),
			Vector2(arena.position.x, arena.end.y),
			arena.end,
		]
		var best_dist := -1.0
		for c_idx in 4:
			var d := corners[c_idx].distance_to(player_pos)
			if d > best_dist:
				best_dist = d
				diag_corner = c_idx

	var init_gap_pos := randf_range(0.22, 0.78)
	# Luôn dịch khe về phía có nhiều khoảng trống hơn ở đợt đầu để độ lệch khe rõ nét.
	var shift_sign := -1.0 if init_gap_pos > 0.5 else 1.0
	return {
		"orientation": orientation,
		"gap_width": _phase_value_f(p, 116.0, 102.0, 90.0),
		"gap_position": init_gap_pos,
		"gap_shift_per_wave": shift_sign * _phase_value_f(p, 0.22, 0.25, 0.28),
		"bullet_spacing": _phase_value_f(p, 42.0, 36.0, 32.0),
		"wave_count": _phase_value_i(p, 3, 4, 5),
		"wave_interval": _phase_value_f(p, 0.78, 0.66, 0.56),
		"bolt_speed": _phase_value_f(p, wall_bolt_speed_p1, wall_bolt_speed_p2, wall_bolt_speed_p3),
		"travel_sign": travel_sign,
		"diag_corner": diag_corner,
	}


## Tính tọa độ và góc bắn cho một đợt tường đạn Wall (bảo đảm nằm gọn trong lòng phòng Boss).
func compute_wall_wave(cfg: Dictionary, wave_idx: int) -> Dictionary:
	var orientation: WallOrientation = int(cfg.get("orientation", WallOrientation.HORIZONTAL)) as WallOrientation
	var gap_width: float = maxf(float(cfg.get("gap_width", 104.0)), 48.0)
	var init_gap_pos: float = clampf(float(cfg.get("gap_position", 0.5)), 0.15, 0.85)
	var gap_shift: float = float(cfg.get("gap_shift_per_wave", 0.22))
	var spacing: float = maxf(float(cfg.get("bullet_spacing", 38.0)), 18.0)
	var speed: float = float(cfg.get("bolt_speed", wall_bolt_speed_p1))
	var travel_sign: int = int(cfg.get("travel_sign", 1))
	var diag_corner: int = clampi(int(cfg.get("diag_corner", 0)), 0, 3)

	var arena := get_arena_bounds_world(WALL_SPAWN_MARGIN)
	var line_a := arena.position
	var line_b := Vector2(arena.end.x, arena.position.y)
	var travel_dir := Vector2.DOWN

	match orientation:
		WallOrientation.HORIZONTAL:
			var y := arena.position.y if travel_sign >= 0 else arena.end.y
			line_a = Vector2(arena.position.x + 12.0, y)
			line_b = Vector2(arena.end.x - 12.0, y)
			travel_dir = Vector2.DOWN if travel_sign >= 0 else Vector2.UP
		WallOrientation.VERTICAL:
			var x := arena.position.x if travel_sign >= 0 else arena.end.x
			line_a = Vector2(x, arena.position.y + 12.0)
			line_b = Vector2(x, arena.end.y - 12.0)
			travel_dir = Vector2.RIGHT if travel_sign >= 0 else Vector2.LEFT
		WallOrientation.DIAGONAL:
			# 0: TL->BR, 1: TR->BL, 2: BL->TR, 3: BR->TL
			var diag_dirs: Array[Vector2] = [
				Vector2(1.0, 1.0).normalized(),
				Vector2(-1.0, 1.0).normalized(),
				Vector2(1.0, -1.0).normalized(),
				Vector2(-1.0, -1.0).normalized(),
			]
			travel_dir = diag_dirs[diag_corner]
			var tangent := travel_dir.orthogonal()
			var anchor := arena.get_center() - travel_dir * minf(arena.size.x, arena.size.y) * 0.34
			var clipped := _clip_segment_to_rect(anchor - tangent * 900.0, anchor + tangent * 900.0, arena.grow(-6.0))
			if clipped.size() == 2:
				line_a = _clamp_point_to_arena(clipped[0], WALL_SPAWN_MARGIN)
				line_b = _clamp_point_to_arena(clipped[1], WALL_SPAWN_MARGIN)
			else:
				line_a = _clamp_point_to_arena(anchor - tangent * 180.0, WALL_SPAWN_MARGIN)
				line_b = _clamp_point_to_arena(anchor + tangent * 180.0, WALL_SPAWN_MARGIN)

	var line_len := maxf(line_a.distance_to(line_b), 1.0)
	var cur_gap_pos := _ping_pong_range(init_gap_pos + float(wave_idx) * gap_shift, 0.18, 0.82)
	var gap_center_dist := cur_gap_pos * line_len
	var half_gap := gap_width * 0.5
	var gap_start_t := clampf((gap_center_dist - half_gap) / line_len, 0.0, 1.0)
	var gap_end_t := clampf((gap_center_dist + half_gap) / line_len, 0.0, 1.0)

	var travel_angle := travel_dir.angle()
	var origins := PackedVector2Array()
	var angles := PackedFloat32Array()
	var speeds := PackedFloat32Array()
	var tints := PackedColorArray()

	var count := maxi(int(floor(line_len / spacing)) + 1, 3)
	for i in count:
		var t := float(i) / float(maxi(count - 1, 1))
		var dist_along := t * line_len
		if absf(dist_along - gap_center_dist) < half_gap:
			continue
		var pt := line_a.lerp(line_b, t)
		if not _is_point_clear_of_walls(pt, WALL_SPAWN_MARGIN):
			continue
		origins.append(pt)
		angles.append(travel_angle)
		speeds.append(speed)
		tints.append(COLOR_BOLT_NORMAL)

	return {
		"origins": origins,
		"angles": angles,
		"speeds": speeds,
		"tints": tints,
		"line_a": line_a,
		"line_b": line_b,
		"gap_start_t": gap_start_t,
		"gap_end_t": gap_end_t,
		"gap_pos": cur_gap_pos,
		"travel_dir": travel_dir,
	}


# ---------------------------------------------------------------- Thực thi 4 họ đòn Bullet Hell

func _start_bh_ring(custom_cfg: Dictionary) -> void:
	if not custom_cfg.is_empty():
		_bh_cfg = custom_cfg.duplicate(true)
	else:
		var variants: Array[RingVariant] = [
			RingVariant.ROTATING_GAP,
			RingVariant.DOUBLE_OFFSET,
			RingVariant.ALTERNATING_SPEED,
		]
		var chosen := variants[_ring_variant_cursor % variants.size()]
		_ring_variant_cursor += 1
		_bh_cfg = build_ring_config(current_phase, chosen, _attack_dir.angle())

	var variant: RingVariant = int(_bh_cfg["variant"]) as RingVariant
	var wave_count: int = int(_bh_cfg["wave_count"])
	var wave_interval: float = float(_bh_cfg["wave_interval"])
	var double_delay: float = float(_bh_cfg["double_ring_delay"])

	_bh_charge_time = _phase_value_f(current_phase, 0.38, 0.34, 0.30)
	_bh_events_fired = 0
	_bh_events_total = (wave_count * 2) if (variant == RingVariant.DOUBLE_OFFSET) else wave_count
	var last_event_t := float(maxi(wave_count - 1, 0)) * wave_interval + (double_delay if variant == RingVariant.DOUBLE_OFFSET else 0.0)
	attack_duration = _bh_charge_time + last_event_t + 0.28
	_play_anim(ANIM_RING, true)


func _process_bh_ring() -> void:
	if _state_time < _bh_charge_time:
		return
	var elapsed := _state_time - _bh_charge_time
	var variant: RingVariant = int(_bh_cfg["variant"]) as RingVariant
	var wave_interval: float = float(_bh_cfg["wave_interval"])
	var double_delay: float = float(_bh_cfg["double_ring_delay"])

	while _bh_events_fired < _bh_events_total:
		var wave_idx: int = (_bh_events_fired / 2) if (variant == RingVariant.DOUBLE_OFFSET) else _bh_events_fired
		var sub_ring: int = (_bh_events_fired % 2) if (variant == RingVariant.DOUBLE_OFFSET) else 0
		var fire_t := float(wave_idx) * wave_interval + (double_delay if sub_ring == 1 else 0.0)
		if elapsed < fire_t:
			break
		var batch := compute_ring_wave(_bh_cfg, wave_idx, sub_ring)
		var angles: PackedFloat32Array = batch["angles"]
		var speeds: PackedFloat32Array = batch["speeds"]
		var tints: PackedColorArray = batch["tints"]
		var pitch := 0.70 + 0.04 * float(wave_idx) + (0.08 if sub_ring == 1 else 0.0)
		_fire_bolt_batch_ex(
			PackedVector2Array([global_position]),
			angles,
			speeds,
			tints,
			ring_damage_mult,
			BOSS_BOLT_DRAG_RATE,
			BOSS_BOLT_LIFETIME,
			true,
			pitch
		)
		_bh_events_fired += 1


func _start_bh_spiral(custom_cfg: Dictionary) -> void:
	if not custom_cfg.is_empty():
		_bh_cfg = custom_cfg.duplicate(true)
	else:
		_bh_cfg = build_spiral_config(current_phase, _attack_dir.angle(), true)

	_bh_charge_time = _phase_value_f(current_phase, 0.36, 0.32, 0.28)
	_bh_events_fired = 0
	_bh_events_total = int(_bh_cfg["steps_total"])
	_bh_spiral_angle = float(_bh_cfg["base_angle"])
	_bh_spiral_cur_dir = float(_bh_cfg["rotation_direction"])
	_bh_spiral_reversed_cue_done = false

	var step_interval: float = float(_bh_cfg["step_interval"])
	var rev_pause: float = float(_bh_cfg["reverse_pause"]) if bool(_bh_cfg["reverse_mid_pattern"]) else 0.0
	attack_duration = _bh_charge_time + float(maxi(_bh_events_total - 1, 0)) * step_interval + rev_pause + 0.26
	_play_anim(ANIM_RING, true)


func _process_bh_spiral() -> void:
	if _state_time < _bh_charge_time:
		return
	var elapsed := _state_time - _bh_charge_time
	var arm_count: int = maxi(int(_bh_cfg["arm_count"]), 1)
	var step_interval: float = float(_bh_cfg["step_interval"])
	var rot_speed: float = float(_bh_cfg["rotation_speed"])
	var bolt_speed: float = float(_bh_cfg["bolt_speed"])
	var reverse_mid: bool = bool(_bh_cfg["reverse_mid_pattern"])
	var reverse_step: int = int(_bh_cfg["reverse_step"])
	var reverse_pause: float = float(_bh_cfg["reverse_pause"]) if reverse_mid else 0.0

	# Nhịp nhá vòng cảnh báo khi xoắn ốc đảo chiều ở giữa chuỗi.
	if reverse_mid and _bh_events_fired == reverse_step:
		var pre_rev_t := float(reverse_step) * step_interval
		if elapsed >= pre_rev_t and elapsed < pre_rev_t + reverse_pause:
			if not _bh_spiral_reversed_cue_done:
				_bh_spiral_reversed_cue_done = true
				_bh_spiral_cur_dir = -float(_bh_cfg["rotation_direction"])
			if _telegraph_ring:
				var p := clampf((elapsed - pre_rev_t) / maxf(reverse_pause, 0.01), 0.0, 1.0)
				_telegraph_ring.texture = TELEGRAPH_RING_TEX
				_telegraph_ring.visible = true
				_telegraph_ring.scale = Vector2.ONE * lerpf(0.75, 1.25, p)
				_telegraph_ring.modulate = Color(0.55, 1.0, 0.72, lerpf(0.75, 0.15, p))
				_telegraph_ring.rotation = p * 2.4 * _bh_spiral_cur_dir
			return
		elif _telegraph_ring and _telegraph_ring.visible:
			_telegraph_ring.visible = false

	while _bh_events_fired < _bh_events_total:
		var extra_pause := reverse_pause if (reverse_mid and _bh_events_fired >= reverse_step) else 0.0
		var fire_t := float(_bh_events_fired) * step_interval + extra_pause
		if elapsed < fire_t:
			break
		if reverse_mid and _bh_events_fired >= reverse_step and not _bh_spiral_reversed_cue_done:
			_bh_spiral_reversed_cue_done = true
			_bh_spiral_cur_dir = -float(_bh_cfg["rotation_direction"])

		var angles := PackedFloat32Array()
		angles.resize(arm_count)
		for a in arm_count:
			angles[a] = _bh_spiral_angle + TAU * float(a) / float(arm_count)
		var play_sfx := (_bh_events_fired % 3 == 0)
		_fire_bolt_batch_ex(
			PackedVector2Array([global_position]),
			angles,
			PackedFloat32Array([bolt_speed]),
			PackedColorArray(),
			ring_damage_mult,
			BOSS_BOLT_DRAG_RATE,
			BOSS_BOLT_LIFETIME,
			play_sfx,
			randf_range(0.76, 0.90)
		)
		_bh_spiral_angle += _bh_spiral_cur_dir * rot_speed * step_interval
		_bh_events_fired += 1


func _start_bh_fan(custom_cfg: Dictionary) -> void:
	if not custom_cfg.is_empty():
		_bh_cfg = custom_cfg.duplicate(true)
	else:
		var modes: Array[FanMode] = [FanMode.SWEEPING, FanMode.AIMED, FanMode.FIXED]
		var chosen := modes[_fan_mode_cursor % modes.size()]
		_fan_mode_cursor += 1
		_bh_cfg = build_fan_config(current_phase, chosen, _attack_dir.angle())

	_bh_charge_time = _phase_value_f(current_phase, 0.38, 0.34, 0.30)
	_bh_events_fired = 0
	_bh_events_total = int(_bh_cfg["wave_count"])
	var wave_interval: float = float(_bh_cfg["wave_interval"])
	attack_duration = _bh_charge_time + float(maxi(_bh_events_total - 1, 0)) * wave_interval + 0.28
	_play_anim(ANIM_RING, true)


func _process_bh_fan() -> void:
	var mode: FanMode = int(_bh_cfg["mode"]) as FanMode
	if _state_time < _bh_charge_time:
		var t := clampf(_state_time / maxf(_bh_charge_time, 0.001), 0.0, 1.0)
		# Ở chế độ FIXED, khóa hướng sau 65% pha tụ lực để người chơi kịp định vị góc né.
		if (mode == FanMode.AIMED or (mode == FanMode.FIXED and t < 0.65)) and target != null and is_instance_valid(target):
			var to_t := target.global_position - global_position
			if to_t.length_squared() > 0.001:
				_attack_dir = to_t.normalized()
				_bh_cfg["base_angle"] = _attack_dir.angle()
				set_facing_dir(_attack_dir)
		return

	var elapsed := _state_time - _bh_charge_time
	var bullet_count: int = maxi(int(_bh_cfg["bullet_count"]), 1)
	var spread_angle: float = float(_bh_cfg["spread_angle"])
	var wave_interval: float = float(_bh_cfg["wave_interval"])
	var bolt_speed: float = float(_bh_cfg["bolt_speed"])
	var sweep_amp: float = float(_bh_cfg["sweep_amplitude"])
	var sweep_cycles: float = float(_bh_cfg["sweep_cycles"])
	var sweep_sign: float = float(_bh_cfg["sweep_sign"])

	while _bh_events_fired < _bh_events_total and elapsed >= float(_bh_events_fired) * wave_interval:
		var center_ang: float = float(_bh_cfg["base_angle"])
		if mode == FanMode.AIMED and target != null and is_instance_valid(target):
			var to_t := target.global_position - global_position
			if to_t.length_squared() > 0.001:
				_attack_dir = to_t.normalized()
				center_ang = _attack_dir.angle()
				set_facing_dir(_attack_dir)
		elif mode == FanMode.SWEEPING:
			var frac := float(_bh_events_fired) / float(maxi(_bh_events_total - 1, 1))
			center_ang = float(_bh_cfg["base_angle"]) + sin(frac * TAU * sweep_cycles) * sweep_amp * sweep_sign
			set_facing_dir(Vector2(cos(center_ang), sin(center_ang)))

		var angles := PackedFloat32Array()
		angles.resize(bullet_count)
		if bullet_count == 1:
			angles[0] = center_ang
		else:
			var step := spread_angle / float(bullet_count - 1)
			var start_ang := center_ang - spread_angle * 0.5
			for i in bullet_count:
				angles[i] = start_ang + float(i) * step
		var play_sfx := (_bh_events_fired % 2 == 0)
		_fire_bolt_batch_ex(
			PackedVector2Array([global_position]),
			angles,
			PackedFloat32Array([bolt_speed]),
			PackedColorArray(),
			stream_damage_mult,
			BOSS_BOLT_DRAG_RATE,
			BOSS_BOLT_LIFETIME,
			play_sfx,
			randf_range(0.88, 1.02)
		)
		_bh_events_fired += 1


func _start_bh_wall(custom_cfg: Dictionary) -> void:
	if not custom_cfg.is_empty():
		_bh_cfg = custom_cfg.duplicate(true)
	else:
		var orientations: Array[WallOrientation] = [
			WallOrientation.HORIZONTAL,
			WallOrientation.VERTICAL,
			WallOrientation.DIAGONAL,
		]
		var chosen := orientations[_wall_orient_cursor % orientations.size()]
		_wall_orient_cursor += 1
		_bh_cfg = build_wall_config(current_phase, chosen)

	_bh_charge_time = _phase_value_f(current_phase, 0.48, 0.42, 0.36)
	_bh_events_fired = 0
	_bh_events_total = int(_bh_cfg["wave_count"])
	_bh_wall_preview_shown_for = -1
	var wave_interval: float = float(_bh_cfg["wave_interval"])
	attack_duration = _bh_charge_time + float(maxi(_bh_events_total - 1, 0)) * wave_interval + 0.35
	_play_anim(ANIM_RING, true)
	# Cảnh báo đợt tường đầu tiên ngay khi bắt đầu tụ lực.
	_preview_wall_wave(0, _bh_charge_time)


func _process_bh_wall() -> void:
	var wave_interval: float = float(_bh_cfg["wave_interval"])
	var preview_lead := minf(0.32, wave_interval * 0.45)

	if _bh_events_fired < _bh_events_total:
		var next_fire_time := _bh_charge_time + float(_bh_events_fired) * wave_interval
		if _bh_wall_preview_shown_for != _bh_events_fired and _state_time >= next_fire_time - preview_lead:
			_preview_wall_wave(_bh_events_fired, preview_lead)

	if _state_time < _bh_charge_time:
		return

	var elapsed := _state_time - _bh_charge_time
	while _bh_events_fired < _bh_events_total and elapsed >= float(_bh_events_fired) * wave_interval:
		var wall := compute_wall_wave(_bh_cfg, _bh_events_fired)
		var origins: PackedVector2Array = wall["origins"]
		var angles: PackedFloat32Array = wall["angles"]
		var speeds: PackedFloat32Array = wall["speeds"]
		var tints: PackedColorArray = wall["tints"]
		_fire_bolt_batch_ex(
			origins,
			angles,
			speeds,
			tints,
			wall_damage_mult,
			BOSS_BOLT_DRAG_RATE,
			WALL_BOLT_LIFETIME,
			true,
			0.68 + 0.05 * float(_bh_events_fired)
		)
		_bh_events_fired += 1


func _preview_wall_wave(wave_idx: int, duration: float) -> void:
	_bh_wall_preview_shown_for = wave_idx
	var wall := compute_wall_wave(_bh_cfg, wave_idx)
	var line_a: Vector2 = wall["line_a"]
	var line_b: Vector2 = wall["line_b"]
	var gap_start_t: float = float(wall["gap_start_t"])
	var gap_end_t: float = float(wall["gap_end_t"])
	_show_wall_telegraph(line_a, line_b, gap_start_t, gap_end_t, duration)
	if _is_online_host():
		rpc("_rpc_show_wall_telegraph", line_a, line_b, gap_start_t, gap_end_t, duration)


func _show_wall_telegraph(line_a: Vector2, line_b: Vector2, gap_start_t: float, gap_end_t: float, duration: float) -> void:
	if _wall_telegraph_root == null or _wall_telegraph_lines.size() < 2:
		return
	_wall_telegraph_root.global_position = Vector2.ZERO
	_wall_telegraph_root.visible = true
	_wall_telegraph_duration = maxf(duration, 0.12)
	_wall_telegraph_timer = _wall_telegraph_duration

	var seg0_end := line_a.lerp(line_b, clampf(gap_start_t, 0.0, 1.0))
	var seg1_start := line_a.lerp(line_b, clampf(gap_end_t, 0.0, 1.0))

	_wall_telegraph_lines[0].visible = gap_start_t > 0.02
	_wall_telegraph_lines[0].points = PackedVector2Array([line_a, seg0_end])
	_wall_telegraph_lines[1].visible = gap_end_t < 0.98
	_wall_telegraph_lines[1].points = PackedVector2Array([seg1_start, line_b])


func _update_wall_telegraph(delta: float) -> void:
	if _wall_telegraph_timer <= 0.0:
		return
	_wall_telegraph_timer = maxf(_wall_telegraph_timer - delta, 0.0)
	if _wall_telegraph_timer <= 0.0:
		_hide_wall_telegraph()
		return
	var ratio := clampf(_wall_telegraph_timer / maxf(_wall_telegraph_duration, 0.01), 0.0, 1.0)
	var pulse := 0.55 + 0.45 * sin((1.0 - ratio) * PI * 4.0)
	for wl in _wall_telegraph_lines:
		wl.default_color = Color(0.45, 1.0, 0.52, lerpf(0.25, 0.82, pulse))
		wl.width = lerpf(4.0, 9.0, pulse)


func _hide_wall_telegraph() -> void:
	_wall_telegraph_timer = 0.0
	if _wall_telegraph_root:
		_wall_telegraph_root.visible = false
	for wl in _wall_telegraph_lines:
		wl.visible = false
		wl.points = PackedVector2Array()


@rpc("authority", "call_remote", "reliable")
func _rpc_show_wall_telegraph(line_a: Vector2, line_b: Vector2, gap_start_t: float, gap_end_t: float, duration: float) -> void:
	_show_wall_telegraph(line_a, line_b, gap_start_t, gap_end_t, duration)


# ---------------------------------------------------------------- Sinh đạn & đồng bộ Co-op RPC

func _fire_bolt_batch_ex(
	origins: PackedVector2Array,
	angles: PackedFloat32Array,
	speeds: PackedFloat32Array,
	tints: PackedColorArray,
	dmg_mult: float,
	drag_rate: float,
	lifetime: float,
	play_sfx: bool,
	pitch: float
) -> void:
	if projectile_scene == null or angles.is_empty() or origins.is_empty() or speeds.is_empty():
		return
	var dmg := maxf(1.0, get_attack_damage() * dmg_mult)
	var base_hit_id := BaseEnemy.next_hit_id()
	for _i in range(angles.size() - 1):
		BaseEnemy.next_hit_id()
	_spawn_bolts_ex(origins, angles, speeds, tints, dmg, base_hit_id, drag_rate, lifetime, play_sfx, pitch, false)
	if _is_online_host():
		rpc("_rpc_spawn_bolts_ex", origins, angles, speeds, tints, dmg, base_hit_id, drag_rate, lifetime, play_sfx, pitch)


@rpc("authority", "call_remote", "reliable")
func _rpc_spawn_bolts_ex(
	origins: PackedVector2Array,
	angles: PackedFloat32Array,
	speeds: PackedFloat32Array,
	tints: PackedColorArray,
	dmg: float,
	base_hit_id: int,
	drag_rate: float,
	lifetime: float,
	play_sfx: bool,
	pitch: float
) -> void:
	if projectile_scene == null:
		return
	_spawn_bolts_ex(origins, angles, speeds, tints, dmg, base_hit_id, drag_rate, lifetime, play_sfx, pitch, true)


## Giữ tương thích RPC cũ cho các đòn chung gốc & tốc độ.
@rpc("authority", "call_remote", "reliable")
func _rpc_spawn_bolts(origin: Vector2, angles: PackedFloat32Array, speed: float, dmg: float, base_hit_id: int, play_sfx: bool, pitch: float) -> void:
	if projectile_scene == null:
		return
	_spawn_bolts_ex(
		PackedVector2Array([origin]),
		angles,
		PackedFloat32Array([speed]),
		PackedColorArray(),
		dmg,
		base_hit_id,
		BOSS_BOLT_DRAG_RATE,
		BOSS_BOLT_LIFETIME,
		play_sfx,
		pitch,
		true
	)


func _spawn_bolts_ex(
	origins: PackedVector2Array,
	angles: PackedFloat32Array,
	speeds: PackedFloat32Array,
	tints: PackedColorArray,
	dmg: float,
	base_hit_id: int,
	drag_rate: float,
	lifetime: float,
	play_sfx: bool,
	pitch: float,
	is_visual_only: bool
) -> void:
	var holder: Node = get_tree().current_scene if (get_tree() != null and get_tree().current_scene != null) else get_parent()
	if holder == null:
		return
	if play_sfx:
		var audio_mgr := get_node_or_null("/root/AudioManager")
		if audio_mgr != null:
			audio_mgr.play_sfx("gun_shot", -3.5, pitch)

	var per_bolt_origin := (origins.size() == angles.size() and origins.size() > 1)
	var per_bolt_speed := (speeds.size() == angles.size())
	var per_bolt_tint := (tints.size() == angles.size())

	for i in angles.size():
		var bolt := projectile_scene.instantiate() as Projectile
		if bolt == null:
			continue
		var angle := angles[i]
		var dir := Vector2(cos(angle), sin(angle))
		var spd := speeds[i] if per_bolt_speed else speeds[0]
		var spawn_pos := origins[i] if per_bolt_origin else (origins[0] + dir * 28.0)

		bolt.visual_only = is_visual_only
		bolt.hit_id = base_hit_id + i
		bolt.max_lifetime = lifetime
		if bolt is EnemyBolt:
			(bolt as EnemyBolt).drag_rate = drag_rate
		if per_bolt_tint and tints[i] != COLOR_BOLT_NORMAL:
			bolt.modulate = tints[i]
		holder.add_child(bolt)
		bolt.setup(spawn_pos, dir, spd, dmg, &"enemy")


# ---------------------------------------------------------------- Biến thể Dash đa tuyến (X, Parallel, Fan, Grid, Aimed Offset)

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
	if visual != null:
		visual.modulate.a = 1.0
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


## Xây dựng cấu hình biến thể Dash (tốc độ, thời gian nghỉ giữa các lượt, layout, thứ tự chạy, số đường và góc).
func build_dash_config(phase: int, layout: DashLayout, order: DashOrder) -> Dictionary:
	var p := clampi(phase, 1, 3)
	var line_count := _phase_value_i(p, 3, 4, 5)
	var angles := PackedFloat32Array()

	match layout:
		DashLayout.X_SHAPE:
			line_count = 4 if p >= 3 else 2
			var tilt := randf_range(-0.16, 0.16)
			angles = PackedFloat32Array([PI * 0.25 + tilt, -PI * 0.25 + tilt])
			if line_count >= 4:
				angles.append(PI * 0.25 + tilt + 0.18)
				angles.append(-PI * 0.25 + tilt - 0.18)
		DashLayout.PARALLEL:
			line_count = _phase_value_i(p, 3, 4, 5)
			var sweep_choices := PackedFloat32Array([0.0, PI * 0.5, PI * 0.18, -PI * 0.18])
			var base_ang := sweep_choices[randi() % sweep_choices.size()]
			angles.resize(line_count)
			for i in line_count:
				angles[i] = base_ang
		DashLayout.FAN:
			line_count = _phase_value_i(p, 3, 4, 5)
			var spread := _phase_value_f(p, 1.25, 1.48, 1.68)
			var half_s := spread * 0.5
			angles.resize(line_count)
			for i in line_count:
				var frac := float(i) / float(maxi(line_count - 1, 1))
				angles[i] = -half_s + frac * spread
		DashLayout.GRID:
			line_count = 6 if p >= 3 else 4
			var half_n := line_count / 2
			for _h in half_n:
				angles.append(0.0)
			for _v in (line_count - half_n):
				angles.append(PI * 0.5)
		DashLayout.AIMED_OFFSET:
			line_count = _phase_value_i(p, 3, 4, 5)
			var aim_ang := _attack_dir.angle()
			angles.resize(line_count)
			for i in line_count:
				angles[i] = aim_ang

	return {
		"layout": layout,
		"order": order,
		"line_count": line_count,
		"angles": angles,
		"dash_speed": _phase_value_f(p, dash_speed_p1, dash_speed_p2, dash_speed_p3),
		"gap_time": _phase_value_f(p, dash_gap_p1, dash_gap_p2, dash_gap_p3),
		"grow_time": _phase_value_f(p, dash_trail_grow_time + 0.08, dash_trail_grow_time, maxf(dash_trail_grow_time - 0.10, 0.35)),
		"hold_time": _phase_value_f(p, dash_trail_hold_time + 0.08, dash_trail_hold_time, maxf(dash_trail_hold_time - 0.10, 0.34)),
	}


## Sinh danh sách các đoạn Dash {start, end, angle, outer_rank} kẹp an toàn trong đấu trường và sắp theo thứ tự yêu cầu.
func build_dash_segments(cfg: Dictionary) -> Array[Dictionary]:
	var layout: DashLayout = int(cfg.get("layout", DashLayout.X_SHAPE)) as DashLayout
	var order: DashOrder = int(cfg.get("order", DashOrder.SEQUENTIAL)) as DashOrder
	var line_count: int = maxi(int(cfg.get("line_count", 3)), 2)
	var angles: PackedFloat32Array = cfg.get("angles", PackedFloat32Array())

	var safe := get_arena_bounds_world(DASH_ARENA_MARGIN)
	var arena_center := safe.get_center()
	var anchor := _clamp_point_to_arena(
		target.global_position if (target != null and is_instance_valid(target)) else arena_center,
		DASH_ARENA_MARGIN + 24.0
	)

	var raw_segments: Array[Dictionary] = []

	match layout:
		DashLayout.X_SHAPE:
			for i in line_count:
				var ang: float = angles[i] if i < angles.size() else (PI * 0.25 if i % 2 == 0 else -PI * 0.25)
				var dir := Vector2(cos(ang), sin(ang))
				var perp := dir.orthogonal()
				# Nếu là X kép (4 đường), đẩy cặp đường ngoài lệch ra hai bên để tạo khung bao dễ né.
				var lat_offset := 0.0
				if i >= 2:
					lat_offset = 86.0 if (i % 2 == 0) else -86.0
				var center_pt := _clamp_point_to_arena(anchor + perp * lat_offset, DASH_ARENA_MARGIN + 20.0)
				var seg := _make_clipped_dash_segment(center_pt, dir, safe, absf(lat_offset) + (10.0 if i >= 2 else 0.0))
				if not seg.is_empty():
					raw_segments.append(seg)

		DashLayout.PARALLEL:
			var base_ang: float = angles[0] if not angles.is_empty() else 0.0
			var dir := Vector2(cos(base_ang), sin(base_ang))
			var perp := dir.orthogonal()
			var span := absf(perp.x) * safe.size.x * 0.80 + absf(perp.y) * safe.size.y * 0.80
			for i in line_count:
				var frac := (float(i) / float(maxi(line_count - 1, 1))) - 0.5
				var offset := frac * span
				var center_pt := arena_center + perp * offset
				var lane_dir := dir if (i % 2 == 0) else -dir
				var seg := _make_clipped_dash_segment(center_pt, lane_dir, safe, absf(offset))
				if not seg.is_empty():
					raw_segments.append(seg)

		DashLayout.FAN:
			# Đặt gốc quạt ở cạnh đấu trường đối diện người chơi (hoặc gần tâm nếu đứng giữa) để quạt mở rộng rõ nét.
			var to_player := anchor - arena_center
			var origin_dir := -to_player.normalized() if to_player.length_squared() > 64.0 else Vector2.UP
			var fan_origin := _clamp_point_to_arena(
				arena_center + Vector2(origin_dir.x * safe.size.x * 0.44, origin_dir.y * safe.size.y * 0.44),
				DASH_ARENA_MARGIN
			)
			var base_dir := (anchor - fan_origin).normalized()
			if base_dir.length_squared() < 0.001:
				base_dir = Vector2.DOWN
			var base_ang := base_dir.angle()
			for i in line_count:
				var rel_ang: float
				if i < angles.size():
					rel_ang = angles[i]
				else:
					var frac := float(i) / float(maxi(line_count - 1, 1)) - 0.5
					rel_ang = frac * 1.4
				var ray_ang := base_ang + rel_ang
				var ray_dir := Vector2(cos(ray_ang), sin(ray_ang))
				var clipped := _clip_segment_to_rect(fan_origin, fan_origin + ray_dir * 1200.0, safe)
				if clipped.size() == 2:
					var s_pt := _clamp_point_to_arena(clipped[0], DASH_ARENA_MARGIN)
					var e_pt := _clamp_point_to_arena(clipped[1], DASH_ARENA_MARGIN)
					var validated := _validate_dash_segment(s_pt, e_pt, absf(rel_ang))
					if not validated.is_empty():
						raw_segments.append(validated)

		DashLayout.GRID:
			var h_count := maxi(line_count / 2, 1)
			var v_count := maxi(line_count - h_count, 1)
			for hi in h_count:
				var frac_y := (float(hi) / float(maxi(h_count - 1, 1))) - 0.5 if h_count > 1 else 0.0
				var y := arena_center.y + frac_y * safe.size.y * 0.78
				var s_pt := Vector2(safe.position.x, y) if (hi % 2 == 0) else Vector2(safe.end.x, y)
				var e_pt := Vector2(safe.end.x, y) if (hi % 2 == 0) else Vector2(safe.position.x, y)
				var validated := _validate_dash_segment(
					_clamp_point_to_arena(s_pt, DASH_ARENA_MARGIN),
					_clamp_point_to_arena(e_pt, DASH_ARENA_MARGIN),
					absf(frac_y) * 2.0
				)
				if not validated.is_empty():
					raw_segments.append(validated)
			for vi in v_count:
				var frac_x := (float(vi) / float(maxi(v_count - 1, 1))) - 0.5 if v_count > 1 else 0.0
				var x := arena_center.x + frac_x * safe.size.x * 0.78
				var s_pt := Vector2(x, safe.position.y) if (vi % 2 == 0) else Vector2(x, safe.end.y)
				var e_pt := Vector2(x, safe.end.y) if (vi % 2 == 0) else Vector2(x, safe.position.y)
				var validated := _validate_dash_segment(
					_clamp_point_to_arena(s_pt, DASH_ARENA_MARGIN),
					_clamp_point_to_arena(e_pt, DASH_ARENA_MARGIN),
					absf(frac_x) * 2.0 + 0.01
				)
				if not validated.is_empty():
					raw_segments.append(validated)

		DashLayout.AIMED_OFFSET:
			var aim_ang: float = angles[0] if not angles.is_empty() else _attack_dir.angle()
			var aim_dir := Vector2(cos(aim_ang), sin(aim_ang))
			var perp := aim_dir.orthogonal()
			# Tạo các làn lệch trái/phải có chủ đích quanh người chơi để ép góc mà vẫn chừa khe né công bằng.
			var max_lat := 120.0
			for i in line_count:
				var frac := (float(i) / float(maxi(line_count - 1, 1))) - 0.5 if line_count > 1 else 0.0
				var lat := frac * 2.0 * max_lat
				# Đẩy nhẹ góc cho các đường biên để tạo cảm giác khép gọng kìm.
				var ang_bias := -frac * 0.24
				var d := aim_dir.rotated(ang_bias)
				var mid := _clamp_point_to_arena(anchor + perp * lat, DASH_ARENA_MARGIN + 12.0)
				var seg := _make_clipped_dash_segment(mid, d, safe, absf(lat))
				if not seg.is_empty():
					raw_segments.append(seg)

	return _order_dash_segments(raw_segments, order)


func _make_clipped_dash_segment(center_pt: Vector2, dir: Vector2, safe: Rect2, outer_rank: float) -> Dictionary:
	var unit := dir.normalized()
	if unit.length_squared() < 0.0001:
		return {}
	var clipped := _clip_segment_to_rect(center_pt - unit * 1100.0, center_pt + unit * 1100.0, safe)
	if clipped.size() != 2:
		return {}
	var s_pt := _clamp_point_to_arena(clipped[0], DASH_ARENA_MARGIN)
	var e_pt := _clamp_point_to_arena(clipped[1], DASH_ARENA_MARGIN)
	return _validate_dash_segment(s_pt, e_pt, outer_rank)


func _validate_dash_segment(start_pt: Vector2, end_pt: Vector2, outer_rank: float) -> Dictionary:
	var diff := end_pt - start_pt
	var raw_len := diff.length()
	if raw_len < 96.0:
		return {}
	var unit := diff / raw_len
	var final_end := end_pt
	if is_inside_tree() and get_world_2d() != null:
		var safe_len := _sweep_dash_dist(start_pt, unit, raw_len)
		if safe_len >= 96.0:
			final_end = start_pt + unit * safe_len
	return {
		"start": start_pt,
		"end": final_end,
		"angle": unit.angle(),
		"outer_rank": outer_rank,
	}


func _order_dash_segments(segments: Array[Dictionary], order: DashOrder) -> Array[Dictionary]:
	var ordered: Array[Dictionary] = segments.duplicate()
	match order:
		DashOrder.SEQUENTIAL:
			pass
		DashOrder.RANDOM:
			ordered.shuffle()
		DashOrder.OUTSIDE_IN:
			# Sắp giảm dần theo outer_rank để các đường ngoài cùng lao trước, khép dần vào tâm.
			ordered.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
				return float(a.get("outer_rank", 0.0)) > float(b.get("outer_rank", 0.0))
			)
	return ordered


func _start_dash_pattern(custom_cfg: Dictionary) -> void:
	_knockback = Vector2.ZERO
	if not custom_cfg.is_empty():
		_dash_cfg = custom_cfg.duplicate(true)
	else:
		var layout := _pick_next_dash_layout()
		var order := _pick_next_dash_order()
		_dash_cfg = build_dash_config(current_phase, layout, order)

	_dash_segments = build_dash_segments(_dash_cfg)
	_dash_speed_active = float(_dash_cfg.get("dash_speed", dash_speed_p2))
	_dash_gap_active = float(_dash_cfg.get("gap_time", dash_gap_p2))
	_dash_grow_active = float(_dash_cfg.get("grow_time", dash_trail_grow_time))
	_dash_hold_active = float(_dash_cfg.get("hold_time", dash_trail_hold_time))
	_dash_launch_time = _dash_grow_active + _dash_hold_active

	_dash_seg_index = 0
	_dash_in_gap = false
	_dash_gap_elapsed = 0.0
	_dash_gap_duration = _dash_gap_active
	_dash_gap_from = global_position
	_dash_seg_elapsed = 0.0
	_dash_started_exec = false
	_dash_arrived = _dash_segments.is_empty()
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

	var seg0: Dictionary = _dash_segments[0]
	var dir0: Vector2 = (seg0["end"] as Vector2) - (seg0["start"] as Vector2)
	if dir0.length_squared() > 0.0001:
		_attack_dir = dir0.normalized()

	var total_travel := 0.0
	for s in _dash_segments:
		total_travel += (s["start"] as Vector2).distance_to(s["end"] as Vector2) / maxf(_dash_speed_active, 200.0)
	_dash_max_duration = _dash_launch_time + total_travel + float(_dash_segments.size()) * (_dash_gap_active + 0.25) + DASH_RECOVERY_TIME + 0.5
	attack_duration = _dash_max_duration

	_rebuild_dash_telegraph_nodes(_dash_segments)
	_render_dash_telegraphs(_dash_segments, 0, false, 0.0, 0.0)

	if _is_online_host():
		var starts := PackedVector2Array()
		var ends := PackedVector2Array()
		starts.resize(_dash_segments.size())
		ends.resize(_dash_segments.size())
		for i in _dash_segments.size():
			starts[i] = _dash_segments[i]["start"] as Vector2
			ends[i] = _dash_segments[i]["end"] as Vector2
		rpc("_rpc_start_dash_pattern", starts, ends, _dash_grow_active, _dash_hold_active, _dash_gap_active, _dash_speed_active)

	_apply_dash_pose(_attack_dir, 0)


func _get_dash_body_radius() -> float:
	var col := get_node_or_null("CollisionShape2D") as CollisionShape2D
	if col != null and col.shape is CircleShape2D:
		var circle := col.shape as CircleShape2D
		var scale_factor := maxf(absf(col.global_scale.x), absf(col.global_scale.y))
		return circle.radius * maxf(scale_factor, 0.01)
	return 28.0


## Quét hình khối va chạm thực của Boss theo hướng `dir` để đường lao luôn khớp hành lang đi được.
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


func _process_dash_pattern() -> void:
	_knockback = Vector2.ZERO

	# Pha 1: Vẽ dần toàn bộ các tuyến dash theo thứ tự chạy, rồi giữ cảnh báo nổi bật tuyến 0.
	if _state_time < _dash_launch_time:
		var grow_t := clampf(_state_time / maxf(_dash_grow_active, 0.01), 0.0, 1.0)
		var hold_t := clampf((_state_time - _dash_grow_active) / maxf(_dash_hold_active, 0.01), 0.0, 1.0)
		_render_dash_telegraphs(_dash_segments, 0, false, grow_t, hold_t)
		var telegraph_frame := mini(int(grow_t * 4.0), DASH_TELEGRAPH_LAST_FRAME)
		_apply_dash_pose(_attack_dir, telegraph_frame)
		return

	if _dash_arrived or _dash_seg_index >= _dash_segments.size():
		velocity = Vector2.ZERO
		if hitbox:
			hitbox.monitoring = false
		_hide_speed_streak()
		_hide_dash_telegraph_only()
		_play_dash_recovery()
		return

	# Chặn BaseEnemy._process_attack() cắt ngang sang State.RECOVER khi chuỗi dash chưa xong.
	if _state_time < _dash_max_duration:
		attack_duration = maxf(attack_duration, _state_time + DASH_RECOVERY_TIME)

	var dt := maxf(get_physics_process_delta_time(), 0.001)
	var seg: Dictionary = _dash_segments[_dash_seg_index]
	var seg_start: Vector2 = seg["start"] as Vector2
	var seg_end: Vector2 = seg["end"] as Vector2

	# Bước khởi đầu chuỗi thực thi: dịch nhanh về điểm đầu tuyến 0 nếu Boss đang đứng xa.
	if not _dash_started_exec:
		_dash_started_exec = true
		if global_position.distance_to(seg_start) > 20.0:
			_begin_dash_gap(_dash_seg_index, minf(0.20, _dash_gap_active))
		else:
			_begin_dash_segment(_dash_seg_index)

	# Pha nghỉ / dịch chuyển vào vị trí đầu tuyến kế tiếp (hiển thị nổi bật đường sắp lao).
	if _dash_in_gap:
		_dash_gap_elapsed += dt
		var t := clampf(_dash_gap_elapsed / maxf(_dash_gap_duration, 0.01), 0.0, 1.0)
		# Dịch chuyển tức thời mượt (rift-blink) từ vị trí cũ sang điểm đầu tuyến mới, không gây sát thương.
		var eased := t * t * (3.0 - 2.0 * t)
		global_position = _dash_gap_from.lerp(seg_start, eased)
		velocity = Vector2.ZERO
		if hitbox:
			hitbox.monitoring = false
		_hide_speed_streak()
		if visual != null:
			# Mờ nhẹ giữa pha dịch chuyển để tạo cảm giác Rift Blink rõ ràng.
			visual.modulate.a = lerpf(0.32, 1.0, absf(t * 2.0 - 1.0))
		var seg_vec := seg_end - seg_start
		if seg_vec.length_squared() > 0.0001:
			_attack_dir = seg_vec.normalized()
		_apply_dash_pose(_attack_dir, DASH_TELEGRAPH_LAST_FRAME)
		_render_dash_telegraphs(_dash_segments, _dash_seg_index, false, 1.0, t)
		if _dash_gap_elapsed >= _dash_gap_duration:
			global_position = seg_start
			if visual != null:
				visual.modulate.a = 1.0
			_begin_dash_segment(_dash_seg_index)
		return

	# Pha lao siêu tốc dọc tuyến hiện tại.
	var to_end := seg_end - global_position
	var dist_left := to_end.length()
	_dash_seg_elapsed += dt

	var expected_seg_time := seg_start.distance_to(seg_end) / maxf(_dash_speed_active, 200.0)
	if dist_left <= _dash_speed_active * dt * 1.15 or _dash_seg_elapsed > expected_seg_time + 0.16:
		if dist_left > 1.0 and _dash_seg_elapsed <= expected_seg_time + 0.16:
			_attack_dir = to_end / dist_left
			velocity = to_end / dt
		else:
			velocity = Vector2.ZERO
		_dash_seg_index += 1
		_dash_seg_elapsed = 0.0
		_dash_hit_id = BaseEnemy.next_hit_id()
		_dash_has_hit = false
		if hitbox:
			hitbox.monitoring = false
		_hide_speed_streak()
		if _dash_seg_index >= _dash_segments.size():
			_dash_arrived = true
			attack_duration = _state_time + DASH_RECOVERY_TIME
			_hide_dash_telegraph_only()
			_play_dash_recovery()
			if _is_online_host():
				rpc("_rpc_dash_step", _dash_seg_index, false)
			return
		_begin_dash_gap(_dash_seg_index, _dash_gap_active)
		return

	_attack_dir = to_end / dist_left
	velocity = _attack_dir * _dash_speed_active
	_apply_dash_pose(_attack_dir, DASH_HOLD_FRAME)
	if hitbox:
		hitbox.monitoring = true
	_try_dash_hit()
	_update_speed_streak(global_position + FEET_OFFSET)
	_render_dash_telegraphs(_dash_segments, _dash_seg_index, true, 1.0, 1.0)


func _begin_dash_gap(seg_idx: int, duration: float) -> void:
	_dash_in_gap = true
	_dash_gap_elapsed = 0.0
	_dash_gap_duration = maxf(duration, 0.08)
	_dash_gap_from = global_position
	if hitbox:
		hitbox.monitoring = false
	_hide_speed_streak()
	_render_dash_telegraphs(_dash_segments, seg_idx, false, 1.0, 0.0)
	if _is_online_host():
		rpc("_rpc_dash_step", seg_idx, false)


func _begin_dash_segment(seg_idx: int) -> void:
	_dash_in_gap = false
	_dash_seg_elapsed = 0.0
	_dash_hit_id = BaseEnemy.next_hit_id()
	_dash_has_hit = false
	var seg: Dictionary = _dash_segments[seg_idx]
	var vec := (seg["end"] as Vector2) - (seg["start"] as Vector2)
	if vec.length_squared() > 0.0001:
		_attack_dir = vec.normalized()
	_streak_points = [global_position + FEET_OFFSET]
	_apply_dash_pose(_attack_dir, DASH_HOLD_FRAME)
	_render_dash_telegraphs(_dash_segments, seg_idx, true, 1.0, 1.0)
	if _is_online_host():
		rpc("_rpc_dash_step", seg_idx, true)


# ---------------------------------------------------------------- Vẽ cảnh báo đa tuyến Dash & đồng bộ Client

func _rebuild_dash_telegraph_nodes(segments: Array[Dictionary]) -> void:
	for n in _dash_line_outers:
		if is_instance_valid(n):
			n.queue_free()
	for n in _dash_line_inners:
		if is_instance_valid(n):
			n.queue_free()
	for m in _dash_start_markers:
		if is_instance_valid(m):
			m.queue_free()
	for m in _dash_end_markers:
		if is_instance_valid(m):
			m.queue_free()
	_dash_line_outers.clear()
	_dash_line_inners.clear()
	_dash_start_markers.clear()
	_dash_end_markers.clear()

	if _dash_trail_root == null:
		return

	for i in segments.size():
		var outer := Line2D.new()
		outer.width = dash_trail_width
		outer.default_color = Color(1.0, 0.14, 0.2, 0.55)
		outer.joint_mode = Line2D.LINE_JOINT_ROUND
		outer.begin_cap_mode = Line2D.LINE_CAP_ROUND
		outer.end_cap_mode = Line2D.LINE_CAP_ROUND
		outer.visible = false
		_dash_trail_root.add_child(outer)
		_dash_line_outers.append(outer)

		var inner := Line2D.new()
		inner.width = 5.0
		inner.default_color = Color(1.0, 0.78, 0.72, 0.85)
		inner.joint_mode = Line2D.LINE_JOINT_ROUND
		inner.begin_cap_mode = Line2D.LINE_CAP_ROUND
		inner.end_cap_mode = Line2D.LINE_CAP_ROUND
		inner.visible = false
		_dash_trail_root.add_child(inner)
		_dash_line_inners.append(inner)

		var s_marker := Sprite2D.new()
		s_marker.texture = TELEGRAPH_RING_TEX
		s_marker.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		s_marker.position = (segments[i]["start"] as Vector2) + FEET_OFFSET
		s_marker.scale = Vector2(0.4, 0.4)
		s_marker.visible = false
		_dash_trail_root.add_child(s_marker)
		_dash_start_markers.append(s_marker)

		var e_marker := Sprite2D.new()
		e_marker.texture = TELEGRAPH_RING_TEX
		e_marker.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		e_marker.position = (segments[i]["end"] as Vector2) + FEET_OFFSET
		e_marker.scale = Vector2(0.45, 0.45)
		e_marker.visible = false
		_dash_trail_root.add_child(e_marker)
		_dash_end_markers.append(e_marker)


func _render_dash_telegraphs(segments: Array[Dictionary], active_idx: int, active_is_dashing: bool, grow_t: float, pulse_t: float) -> void:
	if _dash_trail_root == null or segments.is_empty():
		return
	_dash_trail_root.global_position = Vector2.ZERO
	_dash_trail_root.visible = true

	var count := segments.size()
	var pulse := 0.5 + 0.5 * sin(pulse_t * PI * 6.0)

	for i in count:
		if i >= _dash_line_outers.size():
			break
		var outer := _dash_line_outers[i]
		var inner := _dash_line_inners[i]
		var sm := _dash_start_markers[i]
		var em := _dash_end_markers[i]

		# Tuyến đã lao xong hoặc tuyến đang lao hiện tại -> tắt cảnh báo.
		if i < active_idx or (i == active_idx and active_is_dashing):
			outer.visible = false
			inner.visible = false
			sm.visible = false
			em.visible = false
			continue

		# Trong pha grow ban đầu, lần lượt vẽ từng đường theo đúng thứ tự thực thi.
		var seg_grow := 1.0
		if grow_t < 1.0:
			var slice := 1.0 / float(count)
			seg_grow = clampf((grow_t - float(i) * slice) / maxf(slice, 0.01), 0.0, 1.0)
			if seg_grow <= 0.0:
				outer.visible = false
				inner.visible = false
				sm.visible = false
				em.visible = false
				continue

		var p0 := (segments[i]["start"] as Vector2) + FEET_OFFSET
		var p1 := (segments[i]["end"] as Vector2) + FEET_OFFSET
		var cur_end := p0.lerp(p1, seg_grow)
		var pts := PackedVector2Array([p0, cur_end])
		outer.points = pts
		inner.points = pts
		outer.visible = true
		inner.visible = true

		var is_next := (i == active_idx)
		if is_next:
			# Tuyến chuẩn bị lao kế tiếp nháy sáng mạnh để người chơi đọc rõ thứ tự thực thi.
			outer.width = dash_trail_width * lerpf(1.0, 1.24, pulse)
			outer.default_color = Color(1.0, 0.14, 0.18, lerpf(0.75, 0.94, pulse))
			inner.width = lerpf(6.0, 8.5, pulse)
			inner.default_color = Color(1.0, 0.96, 0.70, 0.98)
			sm.visible = true
			sm.scale = Vector2.ONE * lerpf(0.50, 0.72, pulse)
			sm.modulate = Color(1.0, 0.88, 0.35, 0.95)
			sm.rotation = pulse_t * 3.2
			em.visible = seg_grow >= 0.95
			em.scale = Vector2.ONE * lerpf(0.55, 0.80, pulse)
			em.modulate = Color(1.0, 0.26, 0.28, 0.92)
			em.rotation = -pulse_t * 2.8
		else:
			# Các tuyến sau đó hiển thị đỏ mờ để báo trước bố cục toàn đấu trường.
			outer.width = dash_trail_width * 0.78
			outer.default_color = Color(1.0, 0.14, 0.22, 0.34)
			inner.width = 3.5
			inner.default_color = Color(1.0, 0.65, 0.65, 0.45)
			sm.visible = true
			sm.scale = Vector2(0.32, 0.32)
			sm.modulate = Color(1.0, 0.28, 0.32, 0.45)
			em.visible = seg_grow >= 0.95
			em.scale = Vector2(0.36, 0.36)
			em.modulate = Color(1.0, 0.28, 0.32, 0.45)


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
	for l in _dash_line_outers:
		if is_instance_valid(l):
			l.visible = false
	for l in _dash_line_inners:
		if is_instance_valid(l):
			l.visible = false
	for m in _dash_start_markers:
		if is_instance_valid(m):
			m.visible = false
	for m in _dash_end_markers:
		if is_instance_valid(m):
			m.visible = false


func _clear_dash_trail(broadcast: bool) -> void:
	_client_dash_active = false
	_client_dash_saw_attack = false
	_client_dash_in_dash = false
	_hide_dash_telegraph_only()
	_hide_speed_streak()
	if visual:
		visual.flip_h = false
		visual.modulate.a = 1.0
	if broadcast and _is_online_host():
		rpc("_rpc_clear_dash_trail")


@rpc("authority", "call_remote", "reliable")
func _rpc_start_dash_pattern(starts: PackedVector2Array, ends: PackedVector2Array, grow_time: float, hold_time: float, gap_time: float, _dash_speed: float) -> void:
	_client_dash_segments.clear()
	var n := mini(starts.size(), ends.size())
	for i in n:
		_client_dash_segments.append({
			"start": starts[i],
			"end": ends[i],
		})
	_client_dash_grow = maxf(grow_time, 0.01)
	_client_dash_hold = maxf(hold_time, 0.01)
	_client_dash_gap = maxf(gap_time, 0.01)
	_client_dash_time = 0.0
	_client_dash_seg_idx = 0
	_client_dash_in_dash = false
	_client_dash_active = not _client_dash_segments.is_empty()
	_client_dash_saw_attack = false
	_client_last_pos = global_position
	_streak_points.clear()
	_rebuild_dash_telegraph_nodes(_client_dash_segments)
	if _client_dash_active:
		var seg0: Dictionary = _client_dash_segments[0]
		var vec := (seg0["end"] as Vector2) - (seg0["start"] as Vector2)
		_client_dash_dir = vec.normalized() if vec.length_squared() > 0.0001 else _facing_dir
		_apply_dash_pose(_client_dash_dir, 0)
		_render_dash_telegraphs(_client_dash_segments, 0, false, 0.0, 0.0)


@rpc("authority", "call_remote", "reliable")
func _rpc_dash_step(seg_idx: int, is_dashing: bool) -> void:
	if not _client_dash_active:
		return
	_client_dash_seg_idx = seg_idx
	_client_dash_in_dash = is_dashing
	if seg_idx >= _client_dash_segments.size():
		_hide_dash_telegraph_only()
		_hide_speed_streak()
		return
	var seg: Dictionary = _client_dash_segments[seg_idx]
	var vec := (seg["end"] as Vector2) - (seg["start"] as Vector2)
	if vec.length_squared() > 0.0001:
		_client_dash_dir = vec.normalized()
	if is_dashing:
		_streak_points = [global_position + FEET_OFFSET]
		_apply_dash_pose(_client_dash_dir, DASH_HOLD_FRAME)
	else:
		_hide_speed_streak()
		_apply_dash_pose(_client_dash_dir, DASH_TELEGRAPH_LAST_FRAME)
	_render_dash_telegraphs(_client_dash_segments, seg_idx, is_dashing, 1.0, 0.5)


@rpc("authority", "call_remote", "reliable")
func _rpc_clear_dash_trail() -> void:
	_clear_dash_trail(false)


func _update_client_dash_pattern(delta: float) -> void:
	if state == State.ATTACK:
		_client_dash_saw_attack = true
	_client_dash_time += delta
	var launch_t := _client_dash_grow + _client_dash_hold
	if _client_dash_time < launch_t and not _client_dash_in_dash and _client_dash_seg_idx == 0:
		var grow_t := clampf(_client_dash_time / _client_dash_grow, 0.0, 1.0)
		var hold_t := clampf((_client_dash_time - _client_dash_grow) / _client_dash_hold, 0.0, 1.0)
		_render_dash_telegraphs(_client_dash_segments, 0, false, grow_t, hold_t)
		var tf := mini(int(grow_t * 4.0), DASH_TELEGRAPH_LAST_FRAME)
		_apply_dash_pose(_client_dash_dir, tf)
		_client_last_pos = global_position
		return

	if _client_dash_seg_idx >= _client_dash_segments.size():
		_hide_dash_telegraph_only()
		_hide_speed_streak()
		return

	_render_dash_telegraphs(_client_dash_segments, _client_dash_seg_idx, _client_dash_in_dash, 1.0, _client_dash_time)
	if _client_dash_in_dash:
		_update_speed_streak(global_position + FEET_OFFSET)
		var net_delta := _net_target_pos - global_position
		var step_delta := global_position - _client_last_pos
		if net_delta.length_squared() > 16.0:
			_client_dash_dir = net_delta.normalized()
		elif step_delta.length_squared() > 1.0:
			_client_dash_dir = step_delta.normalized()
		_apply_dash_pose(_client_dash_dir, DASH_HOLD_FRAME)
	else:
		_hide_speed_streak()
		_apply_dash_pose(_client_dash_dir, DASH_TELEGRAPH_LAST_FRAME)

	_client_last_pos = global_position
	if _client_dash_time > launch_t + 6.5:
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
		_pending_portal_positions.append(_clamp_point_to_arena(global_position + dir * dist, WALL_SPAWN_MARGIN))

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
		var existing := parent.get_node(NodePath(node_name))
		_apply_boss_encounter_speed_mult(existing)
		return existing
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
	_apply_boss_encounter_speed_mult(drone)
	return drone


func register_restored_guard(guard: Node) -> void:
	if not _summoned_drones.has(guard):
		_summoned_drones.append(guard)
	_apply_boss_encounter_speed_mult(guard)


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
	_hide_wall_telegraph()


func _on_state_entered(new_state: State, old_state: State) -> void:
	super(new_state, old_state)
	if new_state != State.ATTACK:
		_hide_telegraphs()
		_clear_dash_trail(true)
		_clear_summon_portals()
		if visual:
			visual.flip_h = false
			visual.modulate.a = 1.0
		if hitbox:
			hitbox.set_deferred("monitoring", false)


# ---------------------------------------------------------------- Chết & boss_defeated

func die() -> void:
	if state == State.DEAD:
		return
	_detach_boss_room_drone_watcher()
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
	_detach_boss_room_drone_watcher()
	_hide_telegraphs()
	_clear_dash_trail(false)
	_clear_summon_portals()
	if not _boss_defeated_emitted:
		_boss_defeated_emitted = true
		boss_defeated.emit()
