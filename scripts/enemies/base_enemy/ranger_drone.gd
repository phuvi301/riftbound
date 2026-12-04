extends BaseEnemy
class_name RangerDrone
## Ranger Drone: giữ khoảng cách với mục tiêu, bắn loạt đạn rồi nghỉ.
## - dist < min_range: lùi ra xa.
## - dist > max_range: tiến lại gần (theo navmesh).
## - trong khoảng giữa: đi ngang (strafe), bắn khi hết cooldown.

@export_group("Ranger")
@export var min_range: float = 130.0
@export var max_range: float = 210.0
## Thời gian ngắm trước khi bắn (khớp phase windup frame 1-2 của ranger_attack.png).
@export var windup_time: float = 0.2
@export var burst_count: int = 3
@export var burst_interval: float = 0.1333
## Tốc độ phát animation bắn 8 khung (10 FPS => windup 0.2s, burst frame 3-6 = 0.4s, recovery 0.2s).
@export var attack_anim_fps: float = 10.0
@export var projectile_scene: PackedScene = preload("res://scenes/enemies/projectiles/enemy_bolt.tscn")
@export var projectile_speed: float = 260.0
@export var strafe_speed_factor: float = 0.6
@export var strafe_flip_time: float = 1.6

var _shots_fired: int = 0
var _burst_direction := Vector2.RIGHT
var _strafe_sign: float = 1.0
var _strafe_timer: float = 0.0


func _get_redrawn_fps_overrides() -> Dictionary:
	return {"attack": attack_anim_fps}


func _ready() -> void:
	super()
	attack_range = max_range + 20.0
	if uses_redrawn_sprites():
		var burst_phase := get_redrawn_phase_window("attack", "burst")
		if not burst_phase.is_empty():
			windup_time = float(burst_phase["start_time"])
			burst_interval = 1.0 / maxf(attack_anim_fps, 0.01)
			burst_count = 3
		var dur := get_redrawn_state_duration("attack")
		if dur > 0.0:
			attack_duration = dur
	else:
		attack_duration = windup_time + burst_interval * float(burst_count) + 0.15
	_strafe_sign = 1.0 if randf() < 0.5 else -1.0


func _process_chase(delta: float) -> void:
	if not _is_target_valid(target) or global_position.distance_to(target.global_position) > lose_range:
		target = null
		change_state(State.IDLE)
		return

	var to_target := target.global_position - global_position
	var dist := to_target.length()
	var dir := to_target / maxf(dist, 0.001)

	# Bắn khi trong tầm, hết cooldown và không bị tường chắn.
	if dist <= attack_range and _cooldown_left <= 0.0 and (not require_line_of_sight or _has_line_of_sight(target)):
		change_state(State.ATTACK)
		return

	if dist < min_range:
		velocity = -dir * move_speed
	elif dist > max_range:
		_path_timer -= delta
		if _path_timer <= 0.0:
			_path_timer = path_update_interval
			if nav_agent:
				nav_agent.target_position = target.global_position
		velocity = _get_move_direction() * move_speed
	else:
		_strafe_timer -= delta
		if _strafe_timer <= 0.0:
			_strafe_timer = strafe_flip_time
			_strafe_sign = -_strafe_sign
		velocity = dir.orthogonal() * _strafe_sign * move_speed * strafe_speed_factor


func _perform_attack() -> void:
	_shots_fired = 0
	_burst_direction = get_facing_dir()


func _process_attack() -> void:
	# Đứng yên khi bắn; chỉ bắn đều trong cửa sổ burst (frame 3-6), không bắn ở windup (frame 1-2).
	if uses_redrawn_sprites() or is_instance_valid(target):
		var burst_elapsed := _state_time - windup_time
		if burst_elapsed >= 0.0:
			while _shots_fired < burst_count and burst_elapsed >= float(_shots_fired) * burst_interval:
				_fire_at(global_position + _burst_direction if uses_redrawn_sprites() else target.global_position)
				_shots_fired += 1
	super()


func _fire_at(pos: Vector2) -> void:
	if projectile_scene == null:
		return
	var dir := global_position.direction_to(pos)
	if dir == Vector2.ZERO:
		dir = Vector2.RIGHT
	var spawn_pos := global_position + dir * 16.0
	if uses_redrawn_sprites():
		spawn_pos += dir.orthogonal() * (8.0 if _shots_fired % 2 == 0 else -8.0)
	var dmg := get_attack_damage()
	var hit_id := BaseEnemy.next_hit_id()
	_spawn_bolt(spawn_pos, dir, projectile_speed, dmg, hit_id, false)
	if _is_online_host():
		rpc("_rpc_spawn_bolt", spawn_pos, dir, projectile_speed, dmg, hit_id)


@rpc("authority", "call_remote", "reliable")
func _rpc_spawn_bolt(spawn_pos: Vector2, dir: Vector2, speed: float, dmg: float, hit_id: int) -> void:
	if projectile_scene == null:
		return
	# Client chỉ hiển thị đạn (visual_only = true); chỉ Host áp sát thương chuẩn.
	_spawn_bolt(spawn_pos, dir, speed, dmg, hit_id, true)


func _spawn_bolt(spawn_pos: Vector2, dir: Vector2, speed: float, dmg: float, hit_id: int, is_visual_only: bool) -> void:
	var bolt := projectile_scene.instantiate() as Projectile
	if bolt == null:
		return
	var audio_mgr := get_node_or_null("/root/AudioManager")
	if audio_mgr != null:
		audio_mgr.play_sfx("gun_shot", -5.0, randf_range(0.82, 0.92))
	bolt.visual_only = is_visual_only
	bolt.hit_id = hit_id
	# Gắn vào scene đang chạy; nếu chưa có (vd. scene được nhúng) thì gắn cạnh enemy.
	var holder: Node = get_tree().current_scene if get_tree().current_scene != null else get_parent()
	holder.add_child(bolt)
	bolt.setup(spawn_pos, dir, speed, dmg, &"enemy")
