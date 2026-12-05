class_name WeaponController
extends Node2D
## Quản lý danh sách vũ khí, 4 slot module, băng đạn, nạp đạn, bắn loạt (burst) và sinh đạn.

signal ammo_changed(current_ammo: int, max_ammo: int)
signal reload_started(duration: float)
signal reload_finished
signal weapon_changed(weapon_name: String)
signal modules_changed
signal shot_fired(spread_deg: float)

@export var weapon_data: WeaponData
@export var loadout_weapons: Array[WeaponData] = []
@export var unlock_all_weapons_on_start: bool = false
@export var projectile_scene: PackedScene
@export var muzzle_point: Marker2D
@export var weapon_sprite: Sprite2D

var modules: Dictionary = {
	ModuleData.SlotType.BARREL: null,
	ModuleData.SlotType.MAGAZINE: null,
	ModuleData.SlotType.CORE: null,
	ModuleData.SlotType.TRIGGER: null,
}
var owned_modules: Array[ModuleData] = []

const DEFAULT_WEAPON_PATH: String = "res://resources/weapons/pistol.tres"
const ALL_WEAPON_PATHS: Array[String] = [
	"res://resources/weapons/pistol.tres",
	"res://resources/weapons/shotgun.tres",
	"res://resources/weapons/rifle.tres",
	"res://resources/weapons/burst_rifle.tres",
]
const ALL_MODULE_PATHS: Array[String] = [
	"res://resources/modules/barrel_choke.tres",
	"res://resources/modules/barrel_heavy.tres",
	"res://resources/modules/mag_extended.tres",
	"res://resources/modules/mag_quick.tres",
	"res://resources/modules/core_energy.tres",
	"res://resources/modules/core_pierce.tres",
	"res://resources/modules/trigger_burst.tres",
	"res://resources/modules/trigger_rapid.tres",
]
const MAX_LOADOUT_WEAPONS: int = 4

var current_weapon_index: int = 0
var current_ammo: int = 0
var is_reloading: bool = false

var _ammo_per_weapon: Dictionary = {}
var _fire_cooldown: float = 0.0
var _reload_timer: float = 0.0
var _burst_shots_left: int = 0
var _burst_timer: float = 0.0
var _burst_aim_dir: Vector2 = Vector2.RIGHT


func _ready() -> void:
	if loadout_weapons.is_empty():
		_init_default_loadout()
	else:
		# Sao chép tài nguyên để không làm thay đổi file .tres gốc khi nâng cấp
		for i: int in range(loadout_weapons.size()):
			if loadout_weapons[i] != null:
				loadout_weapons[i] = loadout_weapons[i].duplicate() as WeaponData

	if not loadout_weapons.is_empty():
		current_weapon_index = 0
		weapon_data = loadout_weapons[0]
	elif weapon_data != null:
		weapon_data = weapon_data.duplicate() as WeaponData
		loadout_weapons.append(weapon_data)
		current_weapon_index = 0

	if projectile_scene == null:
		projectile_scene = load("res://scenes/weapons/projectile.tscn") as PackedScene

	equip_weapon(weapon_data)


func _init_default_loadout() -> void:
	loadout_weapons.clear()
	var paths: Array[String] = []
	if unlock_all_weapons_on_start:
		paths.assign(ALL_WEAPON_PATHS)
	else:
		paths.append(DEFAULT_WEAPON_PATH)
	for p: String in paths:
		var w: WeaponData = load(p) as WeaponData
		if w != null:
			loadout_weapons.append(w.duplicate() as WeaponData)


func _process(delta: float) -> void:
	if _fire_cooldown > 0.0:
		_fire_cooldown = maxf(0.0, _fire_cooldown - delta)

	if _burst_shots_left > 0:
		_burst_timer -= delta
		if _burst_timer <= 0.0:
			_fire_single_burst_step()

	if is_reloading:
		_reload_timer -= delta
		if _reload_timer <= 0.0:
			_finish_reload()


func switch_weapon(index: int) -> void:
	if loadout_weapons.is_empty():
		return
	if index < 0 or index >= loadout_weapons.size():
		return
	if index == current_weapon_index and weapon_data == loadout_weapons[index]:
		return
	if weapon_data != null:
		_ammo_per_weapon[weapon_data.id] = current_ammo
	current_weapon_index = index
	equip_weapon(loadout_weapons[index])


func switch_weapon_delta(step: int) -> void:
	if loadout_weapons.size() <= 1:
		return
	var wrapped: int = posmod(current_weapon_index + step, loadout_weapons.size())
	switch_weapon(wrapped)


func has_weapon(id: StringName) -> bool:
	for w: WeaponData in loadout_weapons:
		if w != null and w.id == id:
			return true
	return false


func add_weapon(w: WeaponData) -> bool:
	if w == null or has_weapon(w.id) or loadout_weapons.size() >= MAX_LOADOUT_WEAPONS:
		return false
	var copy: WeaponData = w.duplicate() as WeaponData
	loadout_weapons.append(copy)
	switch_weapon(loadout_weapons.size() - 1)
	return true


func overclock_weapon(idx: int) -> WeaponData:
	if idx < 0 or idx >= loadout_weapons.size():
		return null
	var base_weapon: WeaponData = loadout_weapons[idx]
	if base_weapon == null:
		return null
	var upgraded: WeaponData = base_weapon.duplicate() as WeaponData
	upgraded.damage = maxf(1.0, upgraded.damage * 1.2)
	upgraded.magazine_size = maxi(upgraded.magazine_size + 1, int(ceil(float(upgraded.magazine_size) * 1.15)))
	if upgraded.display_name.ends_with(" MK-II"):
		upgraded.display_name = upgraded.display_name.trim_suffix(" MK-II") + " MK-III"
	elif upgraded.display_name.ends_with(" MK-III"):
		upgraded.display_name = upgraded.display_name.trim_suffix(" MK-III") + " MK-IV"
	elif not upgraded.display_name.ends_with(" MK-IV"):
		upgraded.display_name += " MK-II"
	loadout_weapons[idx] = upgraded

	if idx == current_weapon_index:
		weapon_data = upgraded
		is_reloading = false
		_burst_shots_left = 0
		var max_mag: int = get_effective_magazine_size()
		current_ammo = max_mag
		_ammo_per_weapon[upgraded.id] = current_ammo
		weapon_changed.emit(upgraded.display_name)
		ammo_changed.emit(current_ammo, max_mag)
	else:
		_ammo_per_weapon.erase(upgraded.id)
		if weapon_data != null:
			weapon_changed.emit(weapon_data.display_name)
	return upgraded


func has_owned_module(id: StringName) -> bool:
	for mod: ModuleData in owned_modules:
		if mod != null and mod.id == id:
			return true
	for equipped: ModuleData in modules.values():
		if equipped != null and equipped.id == id:
			return true
	return false


func add_owned_module(mod: ModuleData) -> bool:
	if mod == null:
		return false
	for existing: ModuleData in owned_modules:
		if existing != null and existing.id == mod.id:
			return false
	owned_modules.append(mod)
	modules_changed.emit()
	return true


## Mở khóa toàn bộ vũ khí và module cho chế độ thử nghiệm (an toàn khi gọi lặp lại).
func grant_all_weapons_and_modules() -> Dictionary:
	var weapons_added: int = 0
	var modules_added: int = 0

	for path: String in ALL_WEAPON_PATHS:
		if loadout_weapons.size() >= MAX_LOADOUT_WEAPONS:
			break
		var w: WeaponData = load(path) as WeaponData
		if w != null and not has_weapon(w.id):
			loadout_weapons.append(w.duplicate() as WeaponData)
			weapons_added += 1

	for path: String in ALL_MODULE_PATHS:
		var m: ModuleData = load(path) as ModuleData
		if m != null and not has_owned_module(m.id):
			owned_modules.append(m)
			modules_added += 1

	var equipped_now: bool = false
	if weapon_data == null and not loadout_weapons.is_empty():
		current_weapon_index = 0
		equip_weapon(loadout_weapons[0])
		equipped_now = true

	if not equipped_now and weapon_data != null:
		weapon_changed.emit(weapon_data.display_name)
		ammo_changed.emit(current_ammo, get_effective_magazine_size())
	modules_changed.emit()

	return {
		"weapons_added": weapons_added,
		"modules_added": modules_added,
		"total_weapons": loadout_weapons.size(),
		"total_modules": owned_modules.size(),
	}


func reset_loadout() -> void:
	owned_modules.clear()
	for slot_key: Variant in modules.keys():
		modules[slot_key] = null
	_ammo_per_weapon.clear()
	is_reloading = false
	_burst_shots_left = 0
	_fire_cooldown = 0.0
	_reload_timer = 0.0
	_init_default_loadout()
	current_weapon_index = 0
	if not loadout_weapons.is_empty():
		equip_weapon(loadout_weapons[0])
	modules_changed.emit()


func equip_weapon(new_weapon: WeaponData) -> void:
	weapon_data = new_weapon
	if weapon_data == null:
		return
	if weapon_sprite != null:
		if weapon_data.sprite_texture != null:
			weapon_sprite.texture = weapon_data.sprite_texture
		weapon_sprite.scale = weapon_data.hand_scale
		weapon_sprite.position = weapon_data.hand_offset
	if muzzle_point != null:
		muzzle_point.position = weapon_data.muzzle_offset
	is_reloading = false
	_burst_shots_left = 0
	var max_mag: int = get_effective_magazine_size()
	if _ammo_per_weapon.has(weapon_data.id):
		current_ammo = mini(int(_ammo_per_weapon[weapon_data.id]), max_mag)
	else:
		current_ammo = max_mag
	weapon_changed.emit(weapon_data.display_name)
	ammo_changed.emit(current_ammo, max_mag)


func equip_module(module: ModuleData) -> ModuleData:
	if module == null:
		return null
	# Đảm bảo module đã gắn cũng có mặt trong kho sở hữu của lượt chơi
	var already_in_owned: bool = false
	for existing: ModuleData in owned_modules:
		if existing != null and existing.id == module.id:
			already_in_owned = true
			break
	if not already_in_owned:
		owned_modules.append(module)
	var previous: ModuleData = modules.get(module.slot_type, null)
	modules[module.slot_type] = module
	var max_mag: int = get_effective_magazine_size()
	current_ammo = mini(current_ammo, max_mag)
	ammo_changed.emit(current_ammo, max_mag)
	modules_changed.emit()
	return previous


func unequip_module(slot_type: ModuleData.SlotType) -> ModuleData:
	var previous: ModuleData = modules.get(slot_type, null)
	if previous == null:
		return null
	modules[slot_type] = null
	var max_mag: int = get_effective_magazine_size()
	current_ammo = mini(current_ammo, max_mag)
	ammo_changed.emit(current_ammo, max_mag)
	modules_changed.emit()
	return previous


func try_shoot(aim_direction: Vector2) -> bool:
	if weapon_data == null or projectile_scene == null:
		return false
	if is_reloading or _fire_cooldown > 0.0 or _burst_shots_left > 0:
		return false
	if current_ammo <= 0:
		start_reload()
		return false

	var total_burst: int = get_effective_burst_count()
	_burst_aim_dir = aim_direction.normalized()
	_burst_shots_left = total_burst
	_fire_cooldown = 1.0 / maxf(0.1, get_effective_fire_rate())
	_fire_single_burst_step()
	return true


func _fire_single_burst_step() -> void:
	if current_ammo <= 0:
		_burst_shots_left = 0
		start_reload()
		return

	_spawn_shot(_burst_aim_dir)
	current_ammo -= 1
	_burst_shots_left -= 1
	_burst_timer = weapon_data.burst_interval
	ammo_changed.emit(current_ammo, get_effective_magazine_size())

	if current_ammo <= 0:
		_burst_shots_left = 0
		start_reload()


func start_reload() -> void:
	if weapon_data == null or is_reloading:
		return
	var max_mag: int = get_effective_magazine_size()
	if current_ammo >= max_mag:
		return
	is_reloading = true
	_burst_shots_left = 0
	_reload_timer = get_effective_reload_time()
	reload_started.emit(_reload_timer)


func _finish_reload() -> void:
	is_reloading = false
	current_ammo = get_effective_magazine_size()
	ammo_changed.emit(current_ammo, current_ammo)
	reload_finished.emit()


func _spawn_shot(aim_direction: Vector2) -> void:
	var spawn_pos: Vector2 = muzzle_point.global_position if muzzle_point != null else global_position
	VfxOneShot.spawn(get_tree(), &"muzzle_flash", spawn_pos, aim_direction.angle(), 0.7)
	var audio_mgr := get_node_or_null("/root/AudioManager")
	if audio_mgr != null:
		audio_mgr.play_sfx("gun_shot", 0.0, randf_range(0.95, 1.06))
	var spread_rad: float = deg_to_rad(get_effective_spread_deg())
	var pellets: int = weapon_data.pellets
	var dmg: float = get_effective_damage()
	var spd: float = get_effective_projectile_speed()
	var pierce: bool = _has_piercing()
	var chain: bool = _has_chain_lightning()

	var shots_payload: Array = []

	var proj_parent: Node = get_tree().current_scene if get_tree().current_scene != null else get_tree().root
	for i in range(pellets):
		var angle_offset: float = randf_range(-spread_rad * 0.5, spread_rad * 0.5)
		var shot_dir: Vector2 = aim_direction.rotated(angle_offset)
		var proj: Projectile = projectile_scene.instantiate() as Projectile
		proj_parent.add_child(proj)
		proj.piercing = pierce
		proj.chain_lightning = chain
		proj.setup(spawn_pos, shot_dir, spd, dmg, &"player")
		proj.reset_physics_interpolation()
		shots_payload.append({
			"pos": spawn_pos,
			"dir": shot_dir,
			"spd": spd,
			"pierce": pierce
		})

	shot_fired.emit(get_effective_spread_deg())

	if NetworkManager.connection_state != NetworkManager.ConnectionState.DISCONNECTED and multiplayer.multiplayer_peer != null:
		rpc("_rpc_spawn_remote_shots", shots_payload)


@rpc("any_peer", "call_remote", "unreliable")
func _rpc_spawn_remote_shots(shots_payload: Array) -> void:
	var owner_player: Node = get_parent().get_parent() if get_parent() else null
	if owner_player != null and owner_player.get("peer_id") != multiplayer.get_remote_sender_id():
		return

	if not shots_payload.is_empty():
		var audio_mgr := get_node_or_null("/root/AudioManager")
		if audio_mgr != null:
			audio_mgr.play_sfx("gun_shot", -4.0, randf_range(0.95, 1.06))
		var first_shot: Dictionary = shots_payload[0]
		VfxOneShot.spawn(
			get_tree(),
			&"muzzle_flash",
			first_shot.get("pos", global_position),
			(first_shot.get("dir", Vector2.RIGHT) as Vector2).angle(),
			0.7
		)

	var remote_parent: Node = get_tree().current_scene if get_tree().current_scene != null else get_tree().root
	for item in shots_payload:
		var proj: Projectile = projectile_scene.instantiate() as Projectile
		remote_parent.add_child(proj)
		proj.visual_only = true
		proj.piercing = bool(item.get("pierce", false))
		proj.setup(
			item.get("pos", global_position),
			item.get("dir", Vector2.RIGHT),
			float(item.get("spd", 700.0)),
			0.0,
			&"player"
		)
		proj.reset_physics_interpolation()


func get_stats_summary(preview_module: ModuleData = null) -> Dictionary:
	var sim_mods: Dictionary = modules.duplicate()
	if preview_module != null:
		sim_mods[preview_module.slot_type] = preview_module
	return _compute_stats(sim_mods)


func _compute_stats(mods: Dictionary) -> Dictionary:
	if weapon_data == null:
		return {}
	var dmg_mult: float = 1.0
	var dmg_flat: float = 0.0
	var rate_mult: float = 1.0
	var mag_flat: int = 0
	var reload_mult: float = 1.0
	var spread_flat: float = 0.0
	var speed_mult: float = 1.0
	var burst_add: int = 0
	var pierce: bool = false
	var chain: bool = false

	for mod: ModuleData in mods.values():
		if mod == null:
			continue
		dmg_mult *= mod.damage_mult
		dmg_flat += mod.damage_flat
		rate_mult *= mod.fire_rate_mult
		mag_flat += mod.magazine_flat
		reload_mult *= mod.reload_time_mult
		spread_flat += mod.spread_flat_deg
		speed_mult *= mod.projectile_speed_mult
		burst_add += mod.burst_count_add
		pierce = pierce or mod.piercing
		chain = chain or mod.chain_lightning

	return {
		"damage": maxf(1.0, weapon_data.damage * dmg_mult + dmg_flat),
		"fire_rate": maxf(0.2, weapon_data.fire_rate * rate_mult),
		"magazine_size": maxi(1, weapon_data.magazine_size + mag_flat),
		"reload_time": maxf(0.2, weapon_data.reload_time * reload_mult),
		"spread_deg": maxf(0.0, weapon_data.spread_deg + spread_flat),
		"projectile_speed": maxf(100.0, weapon_data.projectile_speed * speed_mult),
		"burst_count": maxi(1, weapon_data.burst_count + burst_add),
		"pellets": weapon_data.pellets,
		"piercing": pierce,
		"chain_lightning": chain,
	}


func get_effective_damage() -> float:
	return float(_compute_stats(modules).get("damage", 1.0))


func get_effective_fire_rate() -> float:
	return float(_compute_stats(modules).get("fire_rate", 1.0))


func get_effective_magazine_size() -> int:
	return int(_compute_stats(modules).get("magazine_size", 1))


func get_effective_reload_time() -> float:
	return float(_compute_stats(modules).get("reload_time", 1.0))


func get_effective_spread_deg() -> float:
	return float(_compute_stats(modules).get("spread_deg", 0.0))


func get_effective_projectile_speed() -> float:
	return float(_compute_stats(modules).get("projectile_speed", 500.0))


func get_effective_burst_count() -> int:
	return int(_compute_stats(modules).get("burst_count", 1))


func _has_piercing() -> bool:
	return bool(_compute_stats(modules).get("piercing", false))


func _has_chain_lightning() -> bool:
	return bool(_compute_stats(modules).get("chain_lightning", false))
