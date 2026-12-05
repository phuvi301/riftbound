class_name HUDMinimal
extends CanvasLayer
## Combat HUD: HP, Giáp, Vũ khí, Đạn, Nạp đạn, Hồi chiêu Dash / Pulse Dash, Scrap và Data Log.

@onready var hp_bar: ProgressBar = $MarginContainer/TopLeft/VitalsColumn/HPGroup/HPBar
@onready var hp_label: Label = $MarginContainer/TopLeft/VitalsColumn/HPGroup/HPLabel
@onready var armor_bar: ProgressBar = $MarginContainer/TopLeft/VitalsColumn/ArmorGroup/ArmorBar
@onready var armor_label: Label = $MarginContainer/TopLeft/VitalsColumn/ArmorGroup/ArmorLabel
@onready var dash_icon: TextureRect = $MarginContainer/TopLeft/VitalsColumn/SkillsRow/DashBox/DashIcon
@onready var dash_label: Label = $MarginContainer/TopLeft/VitalsColumn/SkillsRow/DashBox/DashLabel
@onready var pulse_icon: TextureRect = $MarginContainer/TopLeft/VitalsColumn/SkillsRow/PulseBox/PulseIcon
@onready var pulse_label: Label = $MarginContainer/TopLeft/VitalsColumn/SkillsRow/PulseBox/PulseLabel
@onready var scrap_label: Label = $MarginContainer/TopLeft/ResourcesColumn/ScrapRow/ScrapLabel
@onready var data_label: Label = $MarginContainer/TopLeft/ResourcesColumn/DataRow/DataLabel
@onready var weapon_icon: TextureRect = $MarginContainer/BottomLeft/WeaponBox/WeaponSlot/WeaponIcon
@onready var weapon_label: Label = $MarginContainer/BottomLeft/WeaponBox/WeaponLabel
@onready var ammo_label: Label = $MarginContainer/BottomLeft/AmmoRow/AmmoBox/AmmoLabel

var _player: Player = null


func _ready() -> void:
	_refresh_data_count()
	var lore_mgr := get_node_or_null("/root/LoreManager")
	if lore_mgr != null and lore_mgr.has_signal("log_unlocked") and not lore_mgr.is_connected("log_unlocked", _on_log_unlocked):
		lore_mgr.connect("log_unlocked", _on_log_unlocked)


func bind_player(player: Player) -> void:
	_player = player
	if _player == null:
		return

	if not _player.damageable.hp_changed.is_connected(_on_hp_changed):
		_player.damageable.hp_changed.connect(_on_hp_changed)
	if not _player.damageable.armor_changed.is_connected(_on_armor_changed):
		_player.damageable.armor_changed.connect(_on_armor_changed)
	if not _player.dash_cooldown_changed.is_connected(_on_dash_cooldown_changed):
		_player.dash_cooldown_changed.connect(_on_dash_cooldown_changed)
	if not _player.pulse_dash_cooldown_changed.is_connected(_on_pulse_dash_cooldown_changed):
		_player.pulse_dash_cooldown_changed.connect(_on_pulse_dash_cooldown_changed)
	if not _player.scrap_changed.is_connected(_on_scrap_changed):
		_player.scrap_changed.connect(_on_scrap_changed)

	var wc: WeaponController = _player.weapon_controller
	if not wc.ammo_changed.is_connected(_on_ammo_changed):
		wc.ammo_changed.connect(_on_ammo_changed)
	if not wc.reload_started.is_connected(_on_reload_started):
		wc.reload_started.connect(_on_reload_started)
	if not wc.reload_finished.is_connected(_on_reload_finished):
		wc.reload_finished.connect(_on_reload_finished)
	if not wc.weapon_changed.is_connected(_on_weapon_changed):
		wc.weapon_changed.connect(_on_weapon_changed)

	_on_hp_changed(_player.damageable.current_hp, _player.damageable.max_hp)
	_on_armor_changed(_player.damageable.armor, _player.damageable.max_armor)
	_on_dash_cooldown_changed(0.0, _player.dash_cooldown)
	_on_pulse_dash_cooldown_changed(0.0, _player.pulse_dash_cooldown)
	_on_scrap_changed(_player.scrap)
	_refresh_data_count()
	if wc.weapon_data != null:
		_on_weapon_changed(wc.weapon_data.display_name)
	_on_ammo_changed(wc.current_ammo, wc.get_effective_magazine_size())


func _on_hp_changed(current: float, max_hp: float) -> void:
	hp_bar.max_value = maxf(max_hp, 1.0)
	hp_bar.value = clampf(current, 0.0, hp_bar.max_value)
	hp_label.text = "HP: %.0f / %.0f" % [current, max_hp]


func refresh_vitals() -> void:
	if _player == null or _player.damageable == null:
		return
	_on_hp_changed(_player.damageable.current_hp, _player.damageable.max_hp)
	_on_armor_changed(_player.damageable.armor, _player.damageable.max_armor)


func _on_armor_changed(current_armor: float, max_armor: float) -> void:
	var display_max: float = maxf(max_armor, current_armor)
	if armor_bar:
		armor_bar.max_value = maxf(display_max, 1.0)
		armor_bar.value = clampf(current_armor, 0.0, armor_bar.max_value)
	if armor_label:
		armor_label.text = "ARMOR: %.0f / %.0f" % [current_armor, display_max]


func _on_dash_cooldown_changed(remaining: float, _total: float) -> void:
	if remaining <= 0.01:
		dash_label.text = "[SPACE]"
		if dash_icon:
			dash_icon.modulate = Color.WHITE
	else:
		dash_label.text = "%.1fs" % remaining
		if dash_icon:
			dash_icon.modulate = Color(0.45, 0.5, 0.6, 0.8)


func _on_pulse_dash_cooldown_changed(remaining: float, _total: float) -> void:
	if remaining <= 0.01:
		pulse_label.text = "[Q]"
		if pulse_icon:
			pulse_icon.modulate = Color.WHITE
	else:
		pulse_label.text = "%.1fs" % remaining
		if pulse_icon:
			pulse_icon.modulate = Color(0.45, 0.5, 0.6, 0.8)


func _on_scrap_changed(new_amount: int) -> void:
	scrap_label.text = "%d" % new_amount


func _on_log_unlocked(_log_id: Variant = null) -> void:
	_refresh_data_count()


func _refresh_data_count() -> void:
	if data_label == null:
		return
	var lore_mgr := get_node_or_null("/root/LoreManager")
	if lore_mgr != null and "unlocked_logs" in lore_mgr:
		data_label.text = "%d" % lore_mgr.unlocked_logs.size()


func _on_weapon_changed(w_name: String) -> void:
	weapon_label.text = w_name
	if weapon_icon != null and _player != null and _player.weapon_controller != null and _player.weapon_controller.weapon_data != null:
		weapon_icon.texture = _player.weapon_controller.weapon_data.sprite_texture


func _on_ammo_changed(current_ammo: int, max_ammo: int) -> void:
	ammo_label.text = "%d / %d" % [current_ammo, max_ammo]


func _on_reload_started(duration: float) -> void:
	ammo_label.text = "NẠP %.1fs" % duration


func _on_reload_finished() -> void:
	if _player != null:
		var wc: WeaponController = _player.weapon_controller
		_on_ammo_changed(wc.current_ammo, wc.get_effective_magazine_size())
