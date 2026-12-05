class_name InventoryPanel
extends CanvasLayer
## Bảng tùy chỉnh vũ khí & 8 module (nhấn Tab để mở/đóng) theo bố cục khung inventory_panel.png:
## 4 ô socket dọc bên trái -> hiển thị vũ khí trung tâm -> danh sách module bên phải -> thanh chỉ số đáy.

@onready var root_panel: PanelContainer = $CenterContainer/RootVBox/PanelContainer
@onready var weapons_row: HBoxContainer = $CenterContainer/RootVBox/TopBar/WeaponsRow
@onready var slots_box: Control = $CenterContainer/RootVBox/PanelContainer/OverlayLayout/SlotsBox
@onready var weapon_title: Label = $CenterContainer/RootVBox/PanelContainer/OverlayLayout/WeaponDisplay/WeaponTitle
@onready var weapon_art: TextureRect = $CenterContainer/RootVBox/PanelContainer/OverlayLayout/WeaponDisplay/WeaponArt
@onready var modules_grid: BoxContainer = $CenterContainer/RootVBox/PanelContainer/OverlayLayout/ScrollContainer/ListMargin/ModulesGrid
@onready var stats_label: Label = $CenterContainer/RootVBox/PanelContainer/OverlayLayout/StatsLabel
@onready var close_btn: Button = $CenterContainer/RootVBox/TopBar/CloseButton

var _player: Player = null
var _hovered_module: ModuleData = null

const FONT_BOLD: FontFile = preload("res://assets/fonts/ChakraPetch-Bold.ttf")

# Tọa độ 4 ô socket đo chính xác từ inventory_panel.png (780x366 @ 1.2x trong 936x440)
const SOCKET_RECTS: Array[Rect2] = [
	Rect2(58.0, 56.0, 57.0, 52.0),
	Rect2(58.0, 136.0, 57.0, 52.0),
	Rect2(58.0, 217.0, 57.0, 52.0),
	Rect2(58.0, 299.0, 57.0, 52.0),
]

const SLOT_SHORT_NAMES := {
	ModuleData.SlotType.BARREL: "Nòng",
	ModuleData.SlotType.MAGAZINE: "Băng",
	ModuleData.SlotType.CORE: "Lõi",
	ModuleData.SlotType.TRIGGER: "Cò",
}


func _ready() -> void:
	visible = false
	close_btn.pressed.connect(toggle_panel)


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("inventory"):
		var focused: Control = get_viewport().gui_get_focus_owner()
		if focused is LineEdit or focused is TextEdit:
			return
		# Không mở đè lên giao diện khác (như ShopPanel)
		if not visible and _player != null and _player.is_ui_open:
			return
		toggle_panel()
		get_viewport().set_input_as_handled()


func bind_player(player: Player) -> void:
	_player = player
	if _player == null:
		return
	var wc: WeaponController = _player.weapon_controller
	if not wc.weapon_changed.is_connected(_on_weapon_changed_refresh):
		wc.weapon_changed.connect(_on_weapon_changed_refresh)
	if not wc.modules_changed.is_connected(_refresh_ui):
		wc.modules_changed.connect(_refresh_ui)
	_refresh_ui()


func _on_weapon_changed_refresh(_n: String) -> void:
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
	_update_weapon_display()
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
		btn.custom_minimum_size = Vector2(150, 38)
		btn.add_theme_font_override("font", FONT_BOLD)
		btn.disabled = (i == wc.current_weapon_index)
		btn.pressed.connect(func() -> void: wc.switch_weapon(i))
		weapons_row.add_child(btn)


func _update_weapon_display() -> void:
	var wc: WeaponController = _player.weapon_controller
	if wc.weapon_data == null:
		return
	if weapon_title:
		weapon_title.text = wc.weapon_data.display_name.to_upper()
	if weapon_art:
		weapon_art.texture = wc.weapon_data.sprite_texture


func _build_slot_rows() -> void:
	for c: Node in slots_box.get_children():
		c.queue_free()

	var wc: WeaponController = _player.weapon_controller
	var slot_types: Array[ModuleData.SlotType] = [
		ModuleData.SlotType.BARREL,
		ModuleData.SlotType.MAGAZINE,
		ModuleData.SlotType.CORE,
		ModuleData.SlotType.TRIGGER,
	]
	var empty_style := StyleBoxEmpty.new()

	for idx: int in range(slot_types.size()):
		var slot_type: ModuleData.SlotType = slot_types[idx]
		var rect: Rect2 = SOCKET_RECTS[idx]
		var equipped: ModuleData = wc.modules.get(slot_type, null)

		var slot_btn: Button = Button.new()
		slot_btn.position = rect.position
		slot_btn.size = rect.size
		slot_btn.flat = true
		slot_btn.add_theme_stylebox_override("normal", empty_style)
		slot_btn.add_theme_stylebox_override("hover", empty_style)
		slot_btn.add_theme_stylebox_override("pressed", empty_style)
		slot_btn.add_theme_stylebox_override("disabled", empty_style)
		slot_btn.add_theme_stylebox_override("focus", empty_style)

		var content := VBoxContainer.new()
		content.set_anchors_preset(Control.PRESET_FULL_RECT)
		content.alignment = BoxContainer.ALIGNMENT_CENTER
		content.add_theme_constant_override("separation", 0)
		content.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot_btn.add_child(content)

		if equipped != null and equipped.icon_texture != null:
			var icon_rect := TextureRect.new()
			icon_rect.custom_minimum_size = Vector2(32, 32)
			icon_rect.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			icon_rect.texture = equipped.icon_texture
			icon_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
			content.add_child(icon_rect)

		var lbl := Label.new()
		lbl.text = SLOT_SHORT_NAMES[slot_type]
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.add_theme_font_override("font", FONT_BOLD)
		lbl.add_theme_font_size_override("font_size", 11 if equipped == null else 10)
		lbl.add_theme_color_override("font_outline_color", Color(0.03, 0.05, 0.09, 1.0))
		lbl.add_theme_constant_override("outline_size", 3)
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		content.add_child(lbl)

		if equipped != null:
			lbl.add_theme_color_override("font_color", Color(0.95, 0.98, 1.0, 1.0))
			slot_btn.tooltip_text = "%s: %s\n(Nhấn để gỡ)" % [SLOT_SHORT_NAMES[slot_type], equipped.display_name]
			slot_btn.pressed.connect(func() -> void: wc.unequip_module(slot_type))
		else:
			lbl.add_theme_color_override("font_color", Color(0.86, 0.94, 1.0, 1.0))
			slot_btn.tooltip_text = "%s (Trống)" % SLOT_SHORT_NAMES[slot_type]
			slot_btn.disabled = true

		slots_box.add_child(slot_btn)


func _build_available_modules() -> void:
	for c: Node in modules_grid.get_children():
		modules_grid.remove_child(c)
		c.queue_free()

	var wc: WeaponController = _player.weapon_controller
	var display_modules: Array[ModuleData] = []
	var seen_ids: Dictionary = {}

	for mod: ModuleData in wc.owned_modules:
		if mod != null and not seen_ids.has(mod.id):
			seen_ids[mod.id] = true
			display_modules.append(mod)

	for equipped: ModuleData in wc.modules.values():
		if equipped != null and not seen_ids.has(equipped.id):
			seen_ids[equipped.id] = true
			display_modules.append(equipped)

	if display_modules.is_empty():
		var empty_lbl := Label.new()
		empty_lbl.text = "Chưa có module — mua tại Trạm Tiếp Tế"
		empty_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		empty_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty_lbl.custom_minimum_size = Vector2(0, 96)
		empty_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		empty_lbl.add_theme_font_override("font", FONT_BOLD)
		empty_lbl.add_theme_font_size_override("font_size", 12)
		empty_lbl.add_theme_color_override("font_color", Color(0.72, 0.84, 0.94, 0.85))
		modules_grid.add_child(empty_lbl)
		return

	for mod: ModuleData in display_modules:
		var equipped_slot: ModuleData = wc.modules.get(mod.slot_type, null)
		var is_equipped: bool = (equipped_slot != null and equipped_slot.id == mod.id)
		var btn: Button = Button.new()
		btn.custom_minimum_size = Vector2(0, 58)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.focus_mode = Control.FOCUS_NONE
		btn.disabled = is_equipped

		var margin := MarginContainer.new()
		margin.set_anchors_preset(Control.PRESET_FULL_RECT)
		margin.add_theme_constant_override("margin_left", 10)
		margin.add_theme_constant_override("margin_top", 6)
		margin.add_theme_constant_override("margin_right", 10)
		margin.add_theme_constant_override("margin_bottom", 6)
		margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(margin)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		margin.add_child(row)

		var icon_rect := TextureRect.new()
		icon_rect.custom_minimum_size = Vector2(36, 36)
		icon_rect.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		icon_rect.texture = mod.icon_texture
		icon_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(icon_rect)

		var text_col := VBoxContainer.new()
		text_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		text_col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		text_col.add_theme_constant_override("separation", 1)
		text_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(text_col)

		var tag: String = " [Đang gắn]" if is_equipped else ""
		var title_lbl := Label.new()
		title_lbl.text = "%s%s" % [mod.display_name, tag]
		title_lbl.add_theme_font_override("font", FONT_BOLD)
		title_lbl.add_theme_font_size_override("font_size", 11)
		title_lbl.add_theme_color_override("font_color", Color(0.38, 0.96, 1.0, 1.0) if is_equipped else Color(0.96, 0.98, 1.0, 1.0))
		title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		text_col.add_child(title_lbl)

		var desc_lbl := Label.new()
		desc_lbl.text = mod.description
		desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc_lbl.add_theme_font_override("font", FONT_BOLD)
		desc_lbl.add_theme_font_size_override("font_size", 10)
		desc_lbl.add_theme_color_override("font_color", Color(0.75, 0.92, 1.0, 0.92) if is_equipped else Color(0.82, 0.89, 0.96, 0.92))
		desc_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		text_col.add_child(desc_lbl)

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
		if cur.piercing: fx.append("Xuyên")
		if cur.chain_lightning: fx.append("Điện lan")
		var fx_str: String = ", ".join(fx) if not fx.is_empty() else "Không"
		stats_label.text = (
			"CHỈ SỐ (%s):  Damage: %.1f (x%d)  |  Tốc độ: %.2f/s  |  Băng: %d  |  Nạp: %.2fs  |  Tản: %.1f°  |  Burst: %d  |  Hiệu ứng: %s"
			% [wc.weapon_data.display_name, cur.damage, cur.pellets, cur.fire_rate, cur.magazine_size, cur.reload_time, cur.spread_deg, cur.burst_count, fx_str]
		)
	else:
		var nxt: Dictionary = wc.get_stats_summary(_hovered_module)
		stats_label.text = (
			"XEM TRƯỚC [%s]:  Damage: %.1f -> %.1f  |  Bắn: %.2f -> %.2f/s  |  Băng: %d -> %d  |  Nạp: %.2f -> %.2fs  |  Tản: %.1f° -> %.1f°  |  Burst: %d -> %d"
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
