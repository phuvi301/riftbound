class_name Player
extends CharacterBody2D
## Nhân vật chính Nova (Explorer của Frontier).
## Điều khiển: WASD di chuyển, chuột ngắm, chuột trái bắn, Space dash, R nạp đạn.

signal dash_cooldown_changed(remaining: float, total: float)
signal pulse_dash_cooldown_changed(remaining: float, total: float)
signal scrap_changed(new_amount: int)

@export var move_speed: float = 240.0
@export var dash_speed: float = 600.0
@export var dash_duration: float = 0.16
@export var dash_cooldown: float = 1.2
@export var pulse_dash_speed: float = 720.0
@export var pulse_dash_duration: float = 0.18
@export var pulse_dash_cooldown: float = 4.0
@export var pulse_dash_damage: float = 15.0
@export var pulse_dash_radius: float = 56.0
@export var peer_id: int = 1:
	set(val):
		peer_id = val
		set_multiplayer_authority(val)
		_setup_multiplayer_authority()

@onready var damageable: Damageable = $Damageable
@onready var weapon_pivot: Node2D = $WeaponPivot
@onready var weapon_controller: WeaponController = $WeaponPivot/WeaponController
@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var hurtbox: Area2D = get_node_or_null("Hurtbox") as Area2D
@onready var hurtbox_shape: CollisionShape2D = get_node_or_null("Hurtbox/CollisionShape2D") as CollisionShape2D

var scrap: int = 0
var is_ui_open: bool = false
var _base_max_hp: float = 100.0
var _base_max_armor: float = 5.0
var _base_armor: float = 5.0
var _base_move_speed: float = 240.0
var _base_dash_cooldown: float = 1.2
var _base_pulse_cooldown: float = 4.0
var _base_pulse_damage: float = 15.0
var _is_dashing: bool = false
var _is_pulse_dash: bool = false
var _dash_timer: float = 0.0
var _dash_cooldown_timer: float = 0.0
var _pulse_cooldown_timer: float = 0.0
var _hurt_anim_timer: float = 0.0
var _dash_direction: Vector2 = Vector2.RIGHT
var _sync_timer: float = 0.0
const SYNC_INTERVAL: float = 0.05 # 20 Hz


func _ready() -> void:
	_base_max_hp = damageable.max_hp
	_base_max_armor = damageable.max_armor
	_base_armor = damageable.armor
	_base_move_speed = move_speed
	_base_dash_cooldown = dash_cooldown
	_base_pulse_cooldown = pulse_dash_cooldown
	_base_pulse_damage = pulse_dash_damage
	damageable.damaged.connect(_on_damaged)
	damageable.died.connect(_on_died)
	add_to_group("player")
	_setup_multiplayer_authority()
	call_deferred("_ensure_local_ui")
	call_deferred("reset_physics_interpolation")


func _ensure_local_ui() -> void:
	if peer_id != NetworkManager.local_peer_id or not is_inside_tree():
		return
	if get_node_or_null("PlayerCrosshair") == null:
		var crosshair_scene: PackedScene = load("res://scenes/ui/crosshair.tscn") as PackedScene
		if crosshair_scene != null:
			var crosshair_inst: Node = crosshair_scene.instantiate()
			add_child(crosshair_inst)
			if crosshair_inst.has_method("bind_player"):
				crosshair_inst.bind_player(self)
	var root_scene: Node = get_tree().current_scene
	if root_scene == null:
		return
	if root_scene.find_child("HUDMinimal", true, false) == null and root_scene.find_child("RunHUD", true, false) == null:
		var hud_scene: PackedScene = load("res://scenes/ui/hud_minimal.tscn") as PackedScene
		if hud_scene != null:
			var hud_inst: Node = hud_scene.instantiate()
			add_child(hud_inst)
			if hud_inst.has_method("bind_player"):
				hud_inst.bind_player(self)
	if root_scene.find_child("InventoryPanel", true, false) == null:
		var inv_scene: PackedScene = load("res://scenes/ui/inventory_panel.tscn") as PackedScene
		if inv_scene != null:
			var inv_inst: Node = inv_scene.instantiate()
			add_child(inv_inst)
			if inv_inst.has_method("bind_player"):
				inv_inst.bind_player(self)


func _setup_multiplayer_authority() -> void:
	if not is_inside_tree():
		return
	update_camera()
	# Phân biệt màu Co-op theo quy ước M1
	if sprite:
		if peer_id == 1:
			sprite.modulate = Color("#00D2FF") # Host Cyan
		else:
			sprite.modulate = Color("#FF9F00") # Client Amber


func update_camera() -> void:
	var cam: Camera2D = get_node_or_null("Camera2D")
	if cam:
		var is_local: bool = (peer_id == NetworkManager.local_peer_id)
		cam.enabled = is_local
		if is_local:
			cam.make_current()


func _physics_process(delta: float) -> void:
	if damageable.is_dead:
		return

	# Chỉ nhân vật thuộc quyền điều khiển của máy này mới đọc input
	if peer_id != NetworkManager.local_peer_id:
		return

	_update_timers(delta)
	if get_window().has_focus():
		_aim_at_mouse()
		_handle_movement()
		_handle_combat_input()
	else:
		velocity = Vector2.ZERO
	move_and_slide()
	_update_animation()

	# Đồng bộ vị trí, góc xoay vũ khí và animation sang peer khác
	_sync_timer += delta
	if _sync_timer >= SYNC_INTERVAL and NetworkManager.connection_state != NetworkManager.ConnectionState.DISCONNECTED and multiplayer.multiplayer_peer != null:
		_sync_timer = 0.0
		rpc("_rpc_sync_state", global_position, weapon_pivot.rotation, sprite.flip_h, sprite.animation)


@rpc("any_peer", "call_remote", "unreliable")
func _rpc_sync_state(pos: Vector2, aim_rot: float, facing_left: bool, anim_name: StringName = &"idle") -> void:
	if multiplayer.get_remote_sender_id() != peer_id:
		return
	var jumped_far: bool = global_position.distance_squared_to(pos) > 14400.0
	global_position = pos
	if jumped_far:
		reset_physics_interpolation()
	weapon_pivot.rotation = aim_rot
	sprite.flip_h = facing_left
	weapon_pivot.scale.y = -1.0 if facing_left else 1.0
	_play_anim(anim_name)


func teleport_to(pos: Vector2) -> void:
	global_position = pos
	velocity = Vector2.ZERO
	reset_physics_interpolation()
	var cam: Camera2D = get_node_or_null("Camera2D") as Camera2D
	if cam != null:
		cam.reset_physics_interpolation()
		cam.reset_smoothing()


func _update_timers(delta: float) -> void:
	if _is_dashing:
		_dash_timer -= delta
		if _dash_timer <= 0.0:
			var was_pulse: bool = _is_pulse_dash
			_is_dashing = false
			_is_pulse_dash = false
			_restore_coop_tint()
			if was_pulse:
				_trigger_pulse_burst()

	if _dash_cooldown_timer > 0.0:
		_dash_cooldown_timer = maxf(0.0, _dash_cooldown_timer - delta)
		dash_cooldown_changed.emit(_dash_cooldown_timer, dash_cooldown)

	if _pulse_cooldown_timer > 0.0:
		_pulse_cooldown_timer = maxf(0.0, _pulse_cooldown_timer - delta)
		pulse_dash_cooldown_changed.emit(_pulse_cooldown_timer, pulse_dash_cooldown)

	if _hurt_anim_timer > 0.0:
		_hurt_anim_timer = maxf(0.0, _hurt_anim_timer - delta)


func _play_anim(anim_name: StringName) -> void:
	if sprite == null or sprite.sprite_frames == null:
		return
	if not sprite.sprite_frames.has_animation(anim_name):
		return
	if sprite.animation != anim_name:
		sprite.play(anim_name)


func _update_animation() -> void:
	if damageable.is_dead:
		_play_anim(&"death")
	elif _is_dashing:
		_play_anim(&"dash")
	elif _hurt_anim_timer > 0.0:
		_play_anim(&"hurt")
	elif velocity.length_squared() > 4.0:
		_play_anim(&"move")
	else:
		_play_anim(&"idle")


func _restore_coop_tint() -> void:
	if sprite == null:
		return
	sprite.modulate = Color("#00D2FF") if peer_id == 1 else Color("#FF9F00")


func _aim_at_mouse() -> void:
	var aim_origin: Vector2 = weapon_pivot.global_position if weapon_pivot != null else global_position
	var aim_vec: Vector2 = get_global_mouse_position() - aim_origin
	if aim_vec.length_squared() > 0.001:
		weapon_pivot.rotation = aim_vec.angle()
		var facing_left: bool = aim_vec.x < 0.0
		sprite.flip_h = facing_left
		weapon_pivot.scale.y = -1.0 if facing_left else 1.0


func _handle_movement() -> void:
	var input_dir: Vector2 = Input.get_vector("move_left", "move_right", "move_up", "move_down")

	if not is_ui_open and Input.is_action_just_pressed("skill") and not _is_dashing and _pulse_cooldown_timer <= 0.0:
		_start_pulse_dash(input_dir)
		return

	if not is_ui_open and Input.is_action_just_pressed("dash") and not _is_dashing and _dash_cooldown_timer <= 0.0:
		_start_dash(input_dir)
		return

	if _is_dashing:
		velocity = _dash_direction * (pulse_dash_speed if _is_pulse_dash else dash_speed)
	else:
		velocity = input_dir * move_speed


func _start_dash(input_dir: Vector2) -> void:
	_is_dashing = true
	_is_pulse_dash = false
	_dash_timer = dash_duration
	_dash_cooldown_timer = dash_cooldown
	_dash_direction = input_dir.normalized() if input_dir.length_squared() > 0.01 else Vector2.RIGHT.rotated(weapon_pivot.rotation)
	damageable.set_temporary_invulnerable(dash_duration)
	sprite.modulate = Color(1.4, 0.7, 1.8, 0.85)
	dash_cooldown_changed.emit(_dash_cooldown_timer, dash_cooldown)


func _start_pulse_dash(input_dir: Vector2) -> void:
	_is_dashing = true
	_is_pulse_dash = true
	_dash_timer = pulse_dash_duration
	_pulse_cooldown_timer = pulse_dash_cooldown
	_dash_direction = input_dir.normalized() if input_dir.length_squared() > 0.01 else Vector2.RIGHT.rotated(weapon_pivot.rotation)
	damageable.set_temporary_invulnerable(pulse_dash_duration)
	sprite.modulate = Color(0.4, 1.8, 2.0, 0.9)
	pulse_dash_cooldown_changed.emit(_pulse_cooldown_timer, pulse_dash_cooldown)


func _trigger_pulse_burst() -> void:
	var burst_vfx_pos: Vector2 = weapon_pivot.global_position if weapon_pivot != null else global_position
	VfxOneShot.spawn(get_tree(), &"pulse_burst", burst_vfx_pos, 0.0, 1.4)
	for node: Node in get_tree().get_nodes_in_group("damageable"):
		var d: Damageable = node as Damageable
		if d == null or d.is_dead or d.team == &"player":
			continue
		var target_2d: Node2D = d.get_parent() as Node2D
		if target_2d == null:
			continue
		var diff: Vector2 = target_2d.global_position - global_position
		if diff.length() <= pulse_dash_radius:
			d.take_damage({
				"amount": pulse_dash_damage,
				"team": &"player",
				"is_crit": false,
				"hit_id": get_instance_id() + int(Time.get_ticks_msec()),
				"knockback": diff.normalized() * 140.0,
			})


func _unhandled_input(event: InputEvent) -> void:
	if damageable.is_dead or peer_id != NetworkManager.local_peer_id:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_1:
				weapon_controller.switch_weapon(0)
			KEY_2:
				weapon_controller.switch_weapon(1)
			KEY_3:
				weapon_controller.switch_weapon(2)
			KEY_4:
				weapon_controller.switch_weapon(3)
	elif event is InputEventMouseButton and event.pressed and not is_ui_open:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			weapon_controller.switch_weapon_delta(-1)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			weapon_controller.switch_weapon_delta(1)


func _handle_combat_input() -> void:
	if is_ui_open:
		return

	if Input.is_action_just_pressed("reload"):
		weapon_controller.start_reload()

	# Giữ nút bắn để tự động bắn / tự động bắn loạt cho mọi loại vũ khí theo đúng nhịp bắn riêng
	var wants_shoot: bool = Input.is_action_pressed("shoot")

	if wants_shoot:
		var aim_dir: Vector2 = (get_global_mouse_position() - weapon_controller.global_position).normalized()
		if aim_dir.length_squared() < 0.001:
			aim_dir = Vector2.RIGHT.rotated(weapon_pivot.rotation)
		weapon_controller.try_shoot(aim_dir)


func add_scrap(amount: int) -> void:
	scrap = maxi(0, scrap + amount)
	scrap_changed.emit(scrap)


func add_armor(amount: int) -> void:
	if amount == 0 or damageable == null:
		return
	damageable.armor = clampf(damageable.armor + float(amount), 0.0, damageable.max_armor)
	damageable.armor_changed.emit(damageable.armor, damageable.max_armor)


func add_max_armor(amount: int) -> void:
	if amount == 0 or damageable == null:
		return
	damageable.max_armor = maxf(0.0, damageable.max_armor + float(amount))
	if amount > 0:
		damageable.armor = minf(damageable.max_armor, damageable.armor + float(amount))
	else:
		damageable.armor = minf(damageable.max_armor, damageable.armor)
	damageable.armor_changed.emit(damageable.armor, damageable.max_armor)


func add_max_hp(amount: int) -> void:
	if amount == 0 or damageable == null:
		return
	damageable.max_hp = maxf(1.0, damageable.max_hp + float(amount))
	if amount > 0:
		damageable.current_hp = minf(damageable.max_hp, damageable.current_hp + float(amount))
	else:
		damageable.current_hp = minf(damageable.max_hp, damageable.current_hp)
	damageable.hp_changed.emit(damageable.current_hp, damageable.max_hp)


func apply_thruster_servo() -> void:
	move_speed *= 1.12
	dash_cooldown = maxf(0.5, dash_cooldown * 0.85)
	_dash_cooldown_timer = minf(_dash_cooldown_timer, dash_cooldown)
	dash_cooldown_changed.emit(_dash_cooldown_timer, dash_cooldown)


func apply_pulse_capacitor() -> void:
	pulse_dash_damage += 10.0
	pulse_dash_cooldown = maxf(1.5, pulse_dash_cooldown * 0.80)
	_pulse_cooldown_timer = minf(_pulse_cooldown_timer, pulse_dash_cooldown)
	pulse_dash_cooldown_changed.emit(_pulse_cooldown_timer, pulse_dash_cooldown)


func reset_run_state() -> void:
	scrap = 0
	is_ui_open = false
	move_speed = _base_move_speed
	dash_cooldown = _base_dash_cooldown
	pulse_dash_cooldown = _base_pulse_cooldown
	pulse_dash_damage = _base_pulse_damage
	_dash_cooldown_timer = 0.0
	_pulse_cooldown_timer = 0.0
	_is_dashing = false
	_is_pulse_dash = false
	if damageable != null:
		damageable.max_hp = _base_max_hp
		damageable.max_armor = _base_max_armor
		damageable.armor = _base_armor
		damageable.reset_hp()
	_set_hurtbox_enabled(true)
	if weapon_controller != null:
		weapon_controller.reset_loadout()
	scrap_changed.emit(scrap)
	dash_cooldown_changed.emit(0.0, dash_cooldown)
	pulse_dash_cooldown_changed.emit(0.0, pulse_dash_cooldown)


func _set_hurtbox_enabled(enabled: bool) -> void:
	if hurtbox != null:
		hurtbox.set_deferred("monitorable", enabled)
	if hurtbox_shape != null:
		hurtbox_shape.set_deferred("disabled", not enabled)


func _on_damaged(_final_amount: float, _hit_info: Dictionary) -> void:
	if not damageable.is_dead:
		_hurt_anim_timer = 0.16
		if sprite != null:
			sprite.play(&"hurt")


func _on_died(_hit_info: Dictionary) -> void:
	velocity = Vector2.ZERO
	weapon_pivot.visible = false
	_set_hurtbox_enabled(false)
	_play_anim(&"death")
	sprite.modulate = Color(0.65, 0.65, 0.7, 0.85)


func revive() -> void:
	damageable.is_dead = false
	damageable.current_hp = damageable.max_hp
	if damageable.max_armor > 0.0:
		damageable.armor = damageable.max_armor
	damageable.hp_changed.emit(damageable.current_hp, damageable.max_hp)
	damageable.armor_changed.emit(damageable.armor, damageable.max_armor)
	_set_hurtbox_enabled(true)
	weapon_pivot.visible = true
	_play_anim(&"idle")
	_setup_multiplayer_authority()
