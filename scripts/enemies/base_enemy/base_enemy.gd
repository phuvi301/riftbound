extends CharacterBody2D
class_name BaseEnemy
## Enemy cơ sở: máu (qua Damageable của A) + FSM + đuổi mục tiêu bằng NavigationAgent2D.
## Enemy cụ thể (MeleeDrone, RangerDrone...) kế thừa và ghi đè các hook ở cuối file.

signal died(enemy)
signal health_changed(current_hp, max_hp)
signal state_changed(old_state, new_state)

enum State { IDLE, CHASE, ATTACK, RECOVER, STUNNED, DEAD }

const LAYER_WORLD := 1    # Environment
const LAYER_PLAYER := 2   # Player
const KNOCKBACK_DECAY := 8.0

@export_group("Visual")
## Khóa enemy trong `assets/sprites/enemies/sheet-index.json` (ưu tiên nếu khác rỗng).
@export var redrawn_enemy_key: String = ""
## Tương thích ngược với các scene cũ dùng thuộc tính `redrawn_art`.
@export_enum("legacy", "melee", "ranger", "golem", "elite", "boss") var redrawn_art: String = "legacy"
## Bật thanh máu tối giản trên đầu (tự ẩn với nhóm "bosses").
@export var show_overhead_hp_bar: bool = true
@export var hp_bar_offset: Vector2 = Vector2(0, -28)
@export var hp_bar_size: Vector2 = Vector2(26, 3)

@export_group("Stats")
## Resource chỉ số dùng chung (nếu gán sẽ ghi đè các chỉ số bên dưới trong _ready).
@export var stats: EnemyStats
@export var max_health: float = 100.0
@export var armor: float = 0.0
@export var move_speed: float = 100.0

@export_group("AI")
## Bán kính phát hiện mục tiêu khi đang IDLE.
@export var detect_range: float = 250.0
## Đang đuổi mà mục tiêu ra xa quá mức này thì bỏ cuộc (lớn hơn detect_range để tránh nhấp nháy).
@export var lose_range: float = 350.0
@export var attack_range: float = 30.0
@export var attack_cooldown: float = 1.0
## Thời gian ở trạng thái ATTACK (đòn đánh diễn ra).
@export var attack_duration: float = 0.3
## Thời gian đứng yên sau đòn đánh.
@export var recover_time: float = 0.4
@export var require_line_of_sight: bool = true
@export var path_update_interval: float = 0.25

@export_group("Combat")
## Sát thương mỗi đòn (chưa nhân hệ số Elite). Dùng qua get_attack_damage().
@export var attack_damage: float = 10.0

@export_group("Elite")
## Elite không phải lớp mới: chỉ là cờ nhân chỉ số + đổi màu.
@export var is_elite: bool = false
@export var elite_health_mult: float = 1.75
@export var elite_damage_mult: float = 1.5
@export var elite_speed_mult: float = 1.15
@export var elite_tint: Color = Color(1.0, 0.72, 0.35)
@export var elite_scale: float = 1.15

var state: State = State.IDLE
var target: Node2D = null
var damageable: Damageable
## AnimatedSprite2D tên "Visual" (nếu scene có). Cần các animation: idle, move, attack, death.
var visual: AnimatedSprite2D
var _directional_art: bool = false
var _facing_dir: Vector2 = Vector2.DOWN
var _facing: StringName = &"s"
var _redrawn_meta: Dictionary = {}

const NET_SYNC_INTERVAL: float = 0.05
const NET_INTERP_SPEED: float = 16.0
const NET_SNAP_DISTANCE: float = 160.0
const _DIR_SECTORS: PackedStringArray = ["e", "se", "s", "sw", "w", "nw", "n", "ne"]
const HP_BAR_BORDER_COLOR := Color(0.043, 0.059, 0.078, 0.95)
const HP_BAR_BG_COLOR := Color(0.082, 0.106, 0.141, 0.92)
const HP_BAR_FILL_NORMAL := Color(0.902, 0.224, 0.275, 1.0)
const HP_BAR_FILL_ELITE := Color(1.0, 0.667, 0.2, 1.0)

var _hp_bar_root: Node2D = null
var _hp_bar_fill: ColorRect = null
var _hp_bar_width: float = 26.0

var _state_time: float = 0.0
var _cooldown_left: float = 0.0
var _path_timer: float = 0.0
var _scan_timer: float = 0.0
var _stun_duration: float = 0.0
var _knockback: Vector2 = Vector2.ZERO
var _detect_shape := CircleShape2D.new()
var _net_sync_timer: float = 0.0
var _net_target_pos: Vector2 = Vector2.ZERO
var _has_net_target_pos: bool = false
var _synced_hp: float = 0.0
var _is_dying: bool = false

@onready var nav_agent: NavigationAgent2D = get_node_or_null("NavigationAgent2D")

static var _hit_counter: int = 1


## Mã hit_id mới cho mỗi đòn của enemy (chống hit trùng, theo contract của A).
static func next_hit_id() -> int:
	_hit_counter += 1
	return _hit_counter


func _ready() -> void:
	add_to_group("enemies")
	_apply_stats()
	if is_elite:
		_apply_elite()
	if nav_agent:
		nav_agent.max_speed = move_speed
		if is_elite:
			nav_agent.radius *= elite_scale
		if not nav_agent.velocity_computed.is_connected(_on_velocity_computed):
			nav_agent.velocity_computed.connect(_on_velocity_computed)
	visual = get_node_or_null("Visual") as AnimatedSprite2D
	if visual:
		_configure_redrawn_art()
		# Có sprite thật thì ẩn placeholder.
		var placeholder := get_node_or_null("Sprite2D") as CanvasItem
		if placeholder:
			placeholder.visible = false
		_play_anim(&"idle")
	damageable = get_node_or_null("Damageable") as Damageable
	if damageable == null:
		damageable = Damageable.new()
		damageable.name = "Damageable"
		add_child(damageable)
	damageable.max_hp = max_health
	damageable.max_armor = armor
	damageable.armor = armor
	damageable.team = &"enemy"
	damageable.current_hp = max_health
	_synced_hp = damageable.current_hp
	_net_target_pos = global_position
	damageable.hp_changed.connect(func(cur, mx): health_changed.emit(cur, mx))
	damageable.hp_changed.connect(func(_cur, _mx): _update_hp_bar())
	damageable.damaged.connect(_on_damaged)
	damageable.died.connect(_on_damageable_died)
	_setup_hp_bar()
	_update_hp_bar()


## Cập nhật mốc HP đồng bộ (gọi sau khi EnemyScaler đổi max_hp/current_hp).
func sync_hp_cache() -> void:
	if damageable:
		_synced_hp = damageable.current_hp
		_update_hp_bar()


func _is_online_host() -> bool:
	return NetworkManager.is_host and NetworkManager.connection_state != NetworkManager.ConnectionState.DISCONNECTED and multiplayer.multiplayer_peer != null


func _is_remote_client() -> bool:
	return not NetworkManager.is_host and NetworkManager.connection_state != NetworkManager.ConnectionState.DISCONNECTED


func _physics_process(delta: float) -> void:
	if state == State.DEAD or _is_dying:
		return

	if _is_remote_client():
		# Client chỉ nội suy vị trí mượt theo gói đồng bộ từ Host, không chạy AI.
		if _has_net_target_pos:
			if global_position.distance_to(_net_target_pos) > NET_SNAP_DISTANCE:
				global_position = _net_target_pos
			else:
				global_position = global_position.lerp(_net_target_pos, clampf(NET_INTERP_SPEED * delta, 0.0, 1.0))
		return

	_state_time += delta
	_cooldown_left = maxf(_cooldown_left - delta, 0.0)
	_knockback = _knockback.move_toward(Vector2.ZERO, _knockback.length() * KNOCKBACK_DECAY * delta + 1.0)

	velocity = Vector2.ZERO
	match state:
		State.IDLE:
			_process_idle(delta)
		State.CHASE:
			_process_chase(delta)
		State.ATTACK:
			_process_attack()
		State.RECOVER:
			_process_recover()
		State.STUNNED:
			_process_stunned()

	if nav_agent and nav_agent.avoidance_enabled and state == State.CHASE:
		nav_agent.set_velocity(velocity)
	else:
		if nav_agent and nav_agent.avoidance_enabled:
			nav_agent.set_velocity(Vector2.ZERO)
		velocity += _knockback
		move_and_slide()
		_update_visual()

	if _is_online_host():
		_net_sync_timer += delta
		if _net_sync_timer >= NET_SYNC_INTERVAL:
			_net_sync_timer = 0.0
			_broadcast_enemy_state()


func _broadcast_enemy_state() -> void:
	if not is_inside_tree():
		return
	var flip_val: bool = visual.flip_h if visual else false
	var anim_val: StringName = visual.animation if visual else &"idle"
	var hp_val: float = damageable.current_hp if damageable else 0.0
	rpc("_rpc_sync_enemy_state", int(state), global_position, hp_val, flip_val, anim_val)


@rpc("authority", "call_remote", "unreliable_ordered")
func _rpc_sync_enemy_state(synced_state: int, pos: Vector2, hp: float, flip_h: bool, anim_name: StringName) -> void:
	if state == State.DEAD or _is_dying:
		return
	if synced_state == State.DEAD:
		die()
		return
	if synced_state != int(state) and synced_state >= 0 and synced_state < State.size():
		var old_state: State = state
		state = synced_state as State
		_state_time = 0.0
		state_changed.emit(old_state, state)
	if not _has_net_target_pos:
		global_position = pos
		_has_net_target_pos = true
	_net_target_pos = pos
	_synced_hp = hp
	if damageable:
		var prev_hp: float = damageable.current_hp
		damageable.current_hp = hp
		if not is_equal_approx(prev_hp, hp):
			health_changed.emit(hp, damageable.max_hp)
		_update_hp_bar()
	if visual:
		visual.flip_h = false if _directional_art else flip_h
		if _directional_art:
			var suffix := String(anim_name).get_slice("_", String(anim_name).get_slice_count("_") - 1)
			if suffix in _DIR_SECTORS:
				_facing = StringName(suffix)
		_play_anim(anim_name)


# ---------------------------------------------------------------- Elite / chỉ số

func _apply_stats() -> void:
	if stats == null:
		return
	max_health = stats.max_health
	armor = stats.armor
	move_speed = stats.move_speed
	detect_range = stats.detect_range
	lose_range = stats.lose_range
	attack_range = stats.attack_range
	attack_cooldown = stats.attack_cooldown
	attack_duration = stats.attack_duration
	recover_time = stats.recover_time
	require_line_of_sight = stats.require_line_of_sight
	attack_damage = stats.attack_damage
	if nav_agent:
		nav_agent.radius = stats.avoidance_radius


func _apply_elite() -> void:
	max_health *= elite_health_mult
	attack_damage *= elite_damage_mult
	move_speed *= elite_speed_mult
	scale *= elite_scale
	modulate = elite_tint


## Sát thương một đòn của enemy này (đã gồm hệ số Elite).
func get_attack_damage() -> float:
	return attack_damage


## Tạo hit_info đúng contract của A cho một đòn của enemy.
func make_hit_info(amount: float, knockback: Vector2 = Vector2.ZERO, hit_id: int = 0) -> Dictionary:
	return {
		"amount": amount,
		"team": &"enemy",
		"is_crit": false,
		"hit_id": hit_id if hit_id != 0 else next_hit_id(),
		"knockback": knockback,
	}


# ---------------------------------------------------------------- Hình ảnh

func _get_effective_redrawn_key() -> String:
	if not redrawn_enemy_key.is_empty():
		return redrawn_enemy_key
	if redrawn_art != "legacy" and not redrawn_art.is_empty():
		return redrawn_art
	return ""


## Kiểm tra enemy này có đang dùng spritesheet 8 hướng hay không.
func uses_redrawn_sprites() -> bool:
	return _directional_art and not _redrawn_meta.is_empty()


## Khóa/đổi hướng mặt 8 chiều hiện tại (dùng khi bắt đầu đòn đánh).
func set_facing_dir(dir: Vector2) -> void:
	if dir.length_squared() > 0.0001:
		_facing_dir = dir.normalized()
		_facing = StringName(_dir_suffix(_facing_dir))


func get_facing_dir() -> Vector2:
	return _facing_dir


## Chuyển vector hướng 2D sang hậu tố 8 hướng (`s`, `sw`, `w`, `nw`, `n`, `ne`, `e`, `se`).
static func _dir_suffix(dir: Vector2) -> String:
	if dir.length_squared() < 0.0001:
		return "s"
	var idx: int = posmod(int(round(dir.angle() / (PI * 0.25))), 8)
	return _DIR_SECTORS[idx]


## Tính thời lượng (giây) của `frame_count` khung hình ở tốc độ `anim_fps`.
static func get_anim_phase_time(anim_fps: float, frame_count: int) -> float:
	return float(frame_count) / maxf(anim_fps, 0.001)


## Lấy cửa sổ thời gian của một phase (`first_frame`, `last_frame`, `start_time`, `end_time`).
func get_redrawn_phase_window(state_name: String, phase_name: String) -> Dictionary:
	return RedrawnSpriteLoader.get_phase_window(_redrawn_meta, state_name, phase_name)


## Lấy tổng thời lượng (giây) của một animation state từ sheet-index.json.
func get_redrawn_state_duration(state_name: String) -> float:
	return RedrawnSpriteLoader.get_state_duration(_redrawn_meta, state_name)


func _configure_redrawn_art() -> void:
	var key := _get_effective_redrawn_key()
	if key.is_empty():
		return
	_redrawn_meta = RedrawnSpriteLoader.apply_to_visual(visual, key, _get_redrawn_fps_overrides())
	if _redrawn_meta.is_empty():
		return
	_directional_art = true
	if key in ["elite", "boss"]:
		modulate = Color.WHITE


func _resolve_anim_name(base_anim: StringName) -> StringName:
	if visual == null or visual.sprite_frames == null:
		return &""
	if visual.sprite_frames.has_animation(base_anim):
		return base_anim
	if _directional_art:
		var directional := StringName("%s_%s" % [String(base_anim), String(_facing)])
		if visual.sprite_frames.has_animation(directional):
			return directional
	return &""


func _play_anim(base_anim: StringName, from_start: bool = false) -> void:
	if visual == null or visual.sprite_frames == null:
		return
	var resolved := _resolve_anim_name(base_anim)
	if resolved == &"":
		return
	if _directional_art:
		visual.flip_h = false
		RedrawnSpriteLoader.apply_state_transform(visual, _redrawn_meta, resolved)
	if visual.animation != resolved or from_start or not visual.is_playing():
		# Giữ nguyên khung hiện tại khi đổi hướng giữa vòng lặp (vd. move_e -> move_se).
		var keep_frame: bool = (
			_directional_art
			and not from_start
			and visual.is_playing()
			and String(visual.animation).begins_with(String(base_anim) + "_")
		)
		var prev_frame: int = visual.frame
		var prev_progress: float = visual.frame_progress
		visual.play(resolved)
		if from_start:
			visual.set_frame_and_progress(0, 0.0)
		elif keep_frame:
			var max_f: int = visual.sprite_frames.get_frame_count(resolved)
			if max_f > 0:
				visual.set_frame_and_progress(mini(prev_frame, max_f - 1), prev_progress)


## Chọn animation theo trạng thái và quay mặt theo hướng mục tiêu / hướng đi.
func _update_visual() -> void:
	if visual == null:
		return
	var face_vec := velocity
	if target != null and is_instance_valid(target):
		if not _directional_art or _get_effective_redrawn_key() == "ranger" or velocity.length_squared() <= 25.0:
			face_vec = target.global_position - global_position
	if _directional_art:
		visual.flip_h = false
		if state != State.ATTACK and face_vec.length_squared() > 1.0:
			set_facing_dir(face_vec)
		if state == State.CHASE:
			_play_anim(&"move" if velocity.length() > 5.0 else &"idle")
		elif state == State.IDLE or state == State.RECOVER or state == State.STUNNED:
			_play_anim(&"idle")
		return
	if absf(face_vec.x) > 1.0:
		visual.flip_h = face_vec.x < 0.0
	if state == State.CHASE:
		_play_anim(&"move" if velocity.length() > 5.0 else &"idle")


# ---------------------------------------------------------------- Trạng thái

func change_state(new_state: State) -> void:
	if new_state == state or state == State.DEAD:
		return
	var old := state
	state = new_state
	_state_time = 0.0
	_path_timer = 0.0
	match new_state:
		State.IDLE, State.RECOVER, State.STUNNED:
			_play_anim(&"idle")
		State.ATTACK:
			if _directional_art and target != null and is_instance_valid(target):
				set_facing_dir(target.global_position - global_position)
			_play_anim(&"attack", true)
	state_changed.emit(old, new_state)
	_on_state_entered(new_state, old)
	if new_state != State.DEAD and _is_online_host():
		_net_sync_timer = 0.0
		_broadcast_enemy_state()


func _process_idle(delta: float) -> void:
	_scan_timer -= delta
	if _scan_timer > 0.0:
		return
	_scan_timer = 0.2
	target = _find_target()
	if target != null:
		change_state(State.CHASE)


func _process_chase(delta: float) -> void:
	if not _is_target_valid(target) or global_position.distance_to(target.global_position) > lose_range:
		target = null
		change_state(State.IDLE)
		return

	var dist := global_position.distance_to(target.global_position)
	if dist <= attack_range:
		if _cooldown_left <= 0.0 and (not require_line_of_sight or _has_line_of_sight(target)):
			change_state(State.ATTACK)
		return   # trong tầm đánh thì đứng yên, chờ cooldown

	_path_timer -= delta
	if _path_timer <= 0.0:
		_path_timer = path_update_interval
		if nav_agent:
			nav_agent.target_position = target.global_position
	velocity = _get_move_direction() * move_speed


func _process_attack() -> void:
	if _state_time >= attack_duration:
		_cooldown_left = attack_cooldown
		change_state(State.RECOVER)


func _process_recover() -> void:
	if _state_time >= recover_time:
		change_state(State.CHASE if _is_target_valid(target) else State.IDLE)


func _process_stunned() -> void:
	if _state_time >= _stun_duration:
		change_state(State.CHASE if _is_target_valid(target) else State.IDLE)


## Làm enemy choáng (dùng cho đòn của Nova, module, hoặc debug).
func stun(duration: float) -> void:
	if state == State.DEAD or _is_dying or _is_remote_client():
		return
	_stun_duration = duration
	if state == State.STUNNED:
		_state_time = 0.0
	else:
		change_state(State.STUNNED)


# ---------------------------------------------------------------- Mục tiêu

func _is_target_valid(node: Node2D) -> bool:
	if node == null or not is_instance_valid(node):
		return false
	var dmg := node.get_node_or_null("Damageable") as Damageable
	return dmg != null and not dmg.is_dead


## Tìm Nova gần nhất trong detect_range (truy vấn vật lý theo layer Player).
func _find_target() -> Node2D:
	_detect_shape.radius = detect_range
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = _detect_shape
	query.transform = Transform2D(0.0, global_position)
	query.collision_mask = LAYER_PLAYER
	query.collide_with_bodies = true
	query.collide_with_areas = false

	var best: Node2D = null
	var best_dist := INF
	for hit in get_world_2d().direct_space_state.intersect_shape(query, 8):
		var body := hit.get("collider") as Node2D
		if not _is_target_valid(body):
			continue
		var dmg := body.get_node("Damageable") as Damageable
		if dmg.team == damageable.team:
			continue
		var d := global_position.distance_to(body.global_position)
		if d < best_dist and (not require_line_of_sight or _has_line_of_sight(body)):
			best = body
			best_dist = d
	return best


func _has_line_of_sight(to: Node2D) -> bool:
	var query := PhysicsRayQueryParameters2D.create(global_position, to.global_position, LAYER_WORLD, [get_rid()])
	return get_world_2d().direct_space_state.intersect_ray(query).is_empty()


# ---------------------------------------------------------------- Di chuyển

func _get_move_direction() -> Vector2:
	if nav_agent and _nav_map_ready():
		var next_pos := nav_agent.get_next_path_position()
		if not nav_agent.is_navigation_finished():
			return global_position.direction_to(next_pos)
	# Không có navmesh (hoặc chưa sync): đi thẳng tới mục tiêu.
	return global_position.direction_to(target.global_position)


func _nav_map_ready() -> bool:
	return NavigationServer2D.map_get_iteration_id(nav_agent.get_navigation_map()) > 0


func _on_velocity_computed(safe_velocity: Vector2) -> void:
	if state != State.CHASE or not is_physics_processing() or _is_remote_client():
		return
	velocity = safe_velocity + _knockback
	move_and_slide()
	_update_visual()


# ---------------------------------------------------------------- Sát thương / chết

func _on_damaged(_final_amount: float, hit_info: Dictionary) -> void:
	if _is_remote_client():
		# Hoàn lại HP cục bộ trên client để không trừ máu/chết sớm; chuyển đòn lên Host xử lý.
		if damageable:
			damageable.current_hp = _synced_hp
			damageable.is_dead = false
		if multiplayer.multiplayer_peer != null:
			rpc_id(1, "_rpc_request_damage", hit_info)
		return
	if damageable:
		_synced_hp = damageable.current_hp
	var kb: Vector2 = hit_info.get("knockback", Vector2.ZERO)
	_knockback += kb


@rpc("any_peer", "call_remote", "reliable")
func _rpc_request_damage(hit_info: Dictionary) -> void:
	if not NetworkManager.is_host or state == State.DEAD or _is_dying or damageable == null:
		return
	damageable.take_damage(hit_info)


## Tiện ích test: gây damage lên enemy qua đúng contract hit_info.
func take_hit(hit_info: Dictionary) -> bool:
	return damageable.take_damage(hit_info)


func is_dead() -> bool:
	return state == State.DEAD or _is_dying


func _on_damageable_died(_hit_info: Dictionary) -> void:
	if _is_remote_client():
		if damageable:
			damageable.is_dead = false
		return
	die()


func die() -> void:
	if _is_dying or state == State.DEAD:
		return
	_is_dying = true
	if _is_online_host():
		rpc("_rpc_sync_enemy_died")
	if damageable:
		damageable.current_hp = 0.0
		damageable.is_dead = true
		_synced_hp = 0.0
	change_state(State.DEAD)
	set_physics_process(false)
	if nav_agent:
		nav_agent.avoidance_enabled = false
	set_deferred("collision_layer", 0)
	if _hp_bar_root:
		_hp_bar_root.visible = false
	died.emit(self)
	if visual and visual.sprite_frames:
		var death := StringName("death_" + _facing) if _directional_art else &"death"
		if visual.sprite_frames.has_animation(death):
			_play_anim(death, true)
			await visual.animation_finished
			if _directional_art and is_inside_tree():
				var remains := Sprite2D.new()
				remains.texture = visual.sprite_frames.get_frame_texture(death, visual.sprite_frames.get_frame_count(death) - 1)
				remains.offset = visual.offset
				remains.texture_filter = visual.texture_filter
				remains.z_index = -1
				get_parent().add_child(remains)
				remains.global_transform = visual.global_transform
	if is_inside_tree():
		queue_free()


@rpc("authority", "call_remote", "reliable")
func _rpc_sync_enemy_died() -> void:
	die()


# ---------------------------------------------------------------- Thanh máu trên đầu

func _is_elite_hp_bar() -> bool:
	return is_elite or _get_effective_redrawn_key() == "elite" or is_in_group("elites")


func _setup_hp_bar() -> void:
	if not show_overhead_hp_bar or is_in_group("bosses"):
		return
	if _hp_bar_root != null:
		return

	var w: float = maxf(hp_bar_size.x, 8.0)
	var h: float = maxf(hp_bar_size.y, 2.0)
	_hp_bar_width = w

	_hp_bar_root = Node2D.new()
	_hp_bar_root.name = "HpBar"
	_hp_bar_root.position = hp_bar_offset
	_hp_bar_root.z_index = 6
	# Bù màu khi enemy thường bật cờ is_elite (đổi modulate của node gốc) để thanh máu giữ đúng màu.
	if modulate != Color.WHITE:
		_hp_bar_root.modulate = Color(
			1.0 / maxf(modulate.r, 0.01),
			1.0 / maxf(modulate.g, 0.01),
			1.0 / maxf(modulate.b, 0.01),
			1.0
		)

	var frame := ColorRect.new()
	frame.name = "Border"
	frame.color = HP_BAR_BORDER_COLOR
	frame.position = Vector2(-w * 0.5 - 1.0, -h * 0.5 - 1.0)
	frame.size = Vector2(w + 2.0, h + 2.0)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_hp_bar_root.add_child(frame)

	var bg := ColorRect.new()
	bg.name = "Track"
	bg.color = HP_BAR_BG_COLOR
	bg.position = Vector2(-w * 0.5, -h * 0.5)
	bg.size = Vector2(w, h)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_hp_bar_root.add_child(bg)

	_hp_bar_fill = ColorRect.new()
	_hp_bar_fill.name = "Fill"
	_hp_bar_fill.color = HP_BAR_FILL_ELITE if _is_elite_hp_bar() else HP_BAR_FILL_NORMAL
	_hp_bar_fill.position = Vector2(-w * 0.5, -h * 0.5)
	_hp_bar_fill.size = Vector2(w, h)
	_hp_bar_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hp_bar_fill.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_hp_bar_root.add_child(_hp_bar_fill)

	add_child(_hp_bar_root)


func _update_hp_bar() -> void:
	if _hp_bar_root == null or _hp_bar_fill == null or damageable == null:
		return
	if state == State.DEAD or _is_dying or damageable.is_dead:
		_hp_bar_root.visible = false
		return
	var ratio: float = clampf(damageable.current_hp / maxf(damageable.max_hp, 0.001), 0.0, 1.0)
	_hp_bar_fill.size.x = _hp_bar_width * ratio
	_hp_bar_root.visible = ratio > 0.0


# ---------------------------------------------------------------- Hook cho lớp con

## Gọi khi vào một trạng thái. Lớp con ghi đè để bật animation, hitbox, telegraph...
## Ví dụ: new_state == State.ATTACK thì gọi _perform_attack().
func _on_state_entered(new_state: State, _old_state: State) -> void:
	if new_state == State.ATTACK:
		_perform_attack()


## Lớp con ghi đè để chỉnh FPS riêng cho từng state trong redrawn spritesheet (vd. {"attack": 12.0}).
func _get_redrawn_fps_overrides() -> Dictionary:
	return {}


## Lớp con ghi đè: thực hiện đòn đánh (cận chiến, bắn đạn, lao...). Mặc định không làm gì.
func _perform_attack() -> void:
	pass
