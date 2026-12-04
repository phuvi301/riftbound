class_name InventoryPanel
extends CanvasLayer
## Bảng tùy chỉnh vũ khí & 8 module (nhấn Tab để mở/đóng).
## Hiển thị 4 vũ khí, 4 slot module, danh sách 8 module và so sánh chỉ số trước/sau.

@onready var root_panel: PanelContainer = $CenterContainer/PanelContainer
@onready var weapons_row: HBoxContainer = $CenterContainer/PanelContainer/MarginContainer/VBox/WeaponsRow
@onready var slots_box: VBoxContainer = $CenterContainer/PanelContainer/MarginContainer/VBox/ContentRow/SlotsColumn/SlotsBox
@onready var modules_grid: GridContainer = $CenterContainer/PanelContainer/MarginContainer/VBox/ContentRow/AvailableColumn/ScrollContainer/ModulesGrid
@onready var stats_label: Label = $CenterContainer/PanelContainer/MarginContainer/VBox/StatsPanel/StatsLabel
@onready var close_btn: Button = $CenterContainer/PanelContainer/MarginContainer/VBox/HeaderRow/CloseButton

var _player: Player = null
var _available_modules: Array[ModuleData] = []
var _hovered_module: ModuleData = null

const MODULE_PATHS: Array[String] = [
	"res://resources/modules/barrel_heavy.tres",
	"res://resources/modules/barrel_choke.tres",
	"res://resources/modules/mag_extended.tres",
	"res://resources/modules/mag_quick.tres",
	"res://resources/modules/core_energy.tres",
	"res://resources/modules/core_pierce.tres",
	"res://resources/modules/trigger_burst.tres",
	"res://resources/modules/trigger_rapid.tres",
]

const SLOT_NAMES := {
	ModuleData.SlotType.BARREL: "Barrel (Nòng)",
	ModuleData.SlotType.MAGAZINE: "Magazine (Băng)",
	ModuleData.SlotType.CORE: "Core (Lõi)",
	ModuleData.SlotType.TRIGGER: "Trigger (Cò)",
}


func _ready() -> void:
	visible = false
	close_btn.pressed.connect(toggle_panel)
	for path: String in MODULE_PATHS:
		var mod: ModuleData = load(path) as ModuleData
		if mod != null:
			_available_modules.append(mod)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("inventory"):
		toggle_panel()
		get_viewport().set_input_as_handled()


func bind_player(player: Player) -> void:
	_player = player
	if _player == null:
		return
	var wc: WeaponController = _player.weapon_controller
	wc.weapon_changed.connect(func(_n: String) -> void: _refresh_ui())
	wc.modules_changed.connect(_refresh_ui)
	_refresh_ui()


func toggle_panel() -> void:
	visible = not visible
	if _player != null:
		_player.is_ui_open = visible
	if visible:
		_hovered_module = null
		_refresh_ui()


func _refresh_ui() -> void:
	if _player == null:
		return
	_build_weapon_buttons()
	_build_slot_rows()
	_build_available_modules()
	_update_stats_label()


func _build_weapon_buttons() -> void:
	for c: Node in weapons_row.get_children():
		c.queue_free()

	var wc: WeaponController = _player.weapon_controller
	for i: int in range(wc.loadout_weapons.size()):
		var w: WeaponData = wc.loadout_weapons[i]
		var btn: Button = Button.new()
		btn.text = "[%d] %s" % [i + 1, w.display_name]
		btn.icon = w.sprite_texture
		btn.expand_icon = true
		btn.custom_minimum_size = Vector2(140, 36)
		btn.disabled = (i == wc.current_weapon_index)
		btn.pressed.connect(func() -> void: wc.switch_weapon(i))
		weapons_row.add_child(btn)


func _build_slot_rows() -> void:
	for c: Node in slots_box.get_children():
		c.queue_free()

	var wc: WeaponController = _player.weapon_controller
	for slot_type: ModuleData.SlotType in [
		ModuleData.SlotType.BARREL,
		ModuleData.SlotType.MAGAZINE,
		ModuleData.SlotType.CORE,
		ModuleData.SlotType.TRIGGER,
	]:
		var row: HBoxContainer = HBoxContainer.new()
		row.custom_minimum_size = Vector2(0, 38)

		var slot_lbl: Label = Label.new()
		slot_lbl.text = SLOT_NAMES[slot_type]
		slot_lbl.custom_minimum_size = Vector2(115, 0)
		row.add_child(slot_lbl)

		var equipped: ModuleData = wc.modules.get(slot_type, null)
		if equipped != null:
			var icon_rect: TextureRect = TextureRect.new()
			icon_rect.texture = equipped.icon_texture
			icon_rect.custom_minimum_size = Vector2(28, 28)
			icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			row.add_child(icon_rect)

			var name_lbl: Label = Label.new()
			name_lbl.text = equipped.display_name
			name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(name_lbl)

			var unequip_btn: Button = Button.new()
			unequip_btn.text = "Gỡ"
			unequip_btn.pressed.connect(func() -> void: wc.unequip_module(slot_type))
			row.add_child(unequip_btn)
		else:
			var empty_lbl: Label = Label.new()
			empty_lbl.text = "(Trống)"
			empty_lbl.modulate = Color(0.6, 0.65, 0.7, 1.0)
			empty_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(empty_lbl)

		slots_box.add_child(row)


func _build_available_modules() -> void:
	for c: Node in modules_grid.get_children():
		c.queue_free()

	var wc: WeaponController = _player.weapon_controller
	for mod: ModuleData in _available_modules:
		var is_equipped: bool = (wc.modules.get(mod.slot_type, null) == mod)
		var btn: Button = Button.new()
		btn.custom_minimum_size = Vector2(230, 48)
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.icon = mod.icon_texture
		btn.expand_icon = true
		var tag: String = " [Đang gắn]" if is_equipped else ""
		btn.text = "%s%s\n%s" % [mod.display_name, tag, mod.description]
		btn.disabled = is_equipped
		btn.pressed.connect(func() -> void:
			_hovered_module = null
			wc.equip_module(mod)
		)
		btn.mouse_entered.connect(func() -> void:
			_hovered_module = mod
			_update_stats_label()
		)
		btn.mouse_exited.connect(func() -> void:
			if _hovered_module == mod:
				_hovered_module = null
				_update_stats_label()
		)
		modules_grid.add_child(btn)


func _update_stats_label() -> void:
	var wc: WeaponController = _player.weapon_controller
	var cur: Dictionary = wc.get_stats_summary()
	if cur.is_empty():
		return

	if _hovered_module == null:
		var fx: Array[String] = []
		if cur.piercing: fx.append("Xuyên mục tiêu")
		if cur.chain_lightning: fx.append("Điện lan")
		var fx_str: String = ", ".join(fx) if not fx.is_empty() else "Không"
		stats_label.text = (
			"Chỉ số hiện tại (%s):  Damage: %.1f (x%d pellet)  |  Tốc độ bắn: %.2f/s  |  Băng đạn: %d  |  Nạp: %.2fs  |  Tản đạn: %.1f°  |  Burst: %d  |  Hiệu ứng: %s"
			% [wc.weapon_data.display_name, cur.damage, cur.pellets, cur.fire_rate, cur.magazine_size, cur.reload_time, cur.spread_deg, cur.burst_count, fx_str]
		)
	else:
		var nxt: Dictionary = wc.get_stats_summary(_hovered_module)
		stats_label.text = (
			"Xem trước [%s]:  Damage: %.1f -> %.1f  |  Bắn: %.2f -> %.2f/s  |  Băng: %d -> %d  |  Nạp: %.2f -> %.2fs  |  Tản: %.1f° -> %.1f°  |  Burst: %d -> %d"
			% [
				_hovered_module.display_name,
				cur.damage, nxt.damage,
				cur.fire_rate, nxt.fire_rate,
				cur.magazine_size, nxt.magazine_size,
				cur.reload_time, nxt.reload_time,
				cur.spread_deg, nxt.spread_deg,
				cur.burst_count, nxt.burst_count,
			]
		)
