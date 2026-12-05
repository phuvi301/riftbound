class_name ShopPanel
extends CanvasLayer
## Giao diện Trạm Tiếp Tế (5 thẻ vật phẩm ngẫu nhiên theo tầng & seed, mua bằng Scrap).

signal shop_closed

@onready var root_panel: PanelContainer = $CenterContainer/RootPanel
@onready var frame_art: TextureRect = $CenterContainer/RootPanel/FrameArt
@onready var title_label: Label = $CenterContainer/RootPanel/MarginContainer/VBox/HeaderRow/TitleLabel
@onready var scrap_label: Label = $CenterContainer/RootPanel/MarginContainer/VBox/HeaderRow/ScrapBadge/ScrapLabel
@onready var btn_close: Button = $CenterContainer/RootPanel/MarginContainer/VBox/HeaderRow/CloseButton
@onready var cards_row: HBoxContainer = $CenterContainer/RootPanel/MarginContainer/VBox/CardsRow
@onready var status_label: Label = $CenterContainer/RootPanel/MarginContainer/VBox/StatusLabel

const FONT_BOLD: FontFile = preload("res://assets/fonts/ChakraPetch-Bold.ttf")
const FONT_REGULAR: FontFile = preload("res://assets/fonts/ChakraPetch-Medium.ttf")
const CARD_FRAME_TEX: Texture2D = preload("res://assets/sprites/ui/hud/btn_square_default.png")
const SCRAP_ICON_TEX: Texture2D = preload("res://assets/sprites/ui/hud/scrap_icon.png")

const SHOP_PANEL_TEX_PATH: String = "res://assets/sprites/ui/hud/shop_panel.png"
const PASSIVE_NANO_TEX_PATH: String = "res://assets/sprites/items/passive_nano_plating.png"
const PASSIVE_THRUSTER_TEX_PATH: String = "res://assets/sprites/items/passive_thruster_servo.png"
const PASSIVE_PULSE_TEX_PATH: String = "res://assets/sprites/items/passive_pulse_capacitor.png"
const WEAPON_OVERCLOCK_TEX_PATH: String = "res://assets/sprites/items/weapon_overclock.png"

const FALLBACK_NANO_TEX_PATH: String = "res://assets/sprites/items/shield_cell.png"
const FALLBACK_THRUSTER_TEX_PATH: String = "res://assets/sprites/items/scrap_cache.png"
const FALLBACK_PULSE_TEX_PATH: String = "res://assets/sprites/items/scrap.png"
const FALLBACK_OVERCLOCK_TEX_PATH: String = "res://assets/sprites/weapons/rifle.png"
const HP_CELL_TEX_PATH: String = "res://assets/sprites/items/hp_cell.png"
const SHIELD_CELL_TEX_PATH: String = "res://assets/sprites/items/shield_cell.png"

const SHOP_WEAPONS: Array[Dictionary] = [
	{
		"id": &"shotgun",
		"resource_path": "res://resources/weapons/shotgun.tres",
		"icon_path": "res://assets/sprites/weapons/shotgun.png",
		"desc": "5x5 ST tầm gần\nBăng: 4 | Tản rộng",
	},
	{
		"id": &"rifle",
		"resource_path": "res://resources/weapons/rifle.tres",
		"icon_path": "res://assets/sprites/weapons/rifle.png",
		"desc": "8 ST tự động (8/s)\nBăng: 30 | Cơ động",
	},
	{
		"id": &"burst_rifle",
		"resource_path": "res://resources/weapons/burst_rifle.tres",
		"icon_path": "res://assets/sprites/weapons/burst_rifle.png",
		"desc": "7x3 Loạt 3 viên\nBăng: 18 | Chuẩn xác",
	},
]

const MODULE_POOL: Array[Dictionary] = [
	{"path": "res://resources/modules/barrel_choke.tres", "tier": 1},
	{"path": "res://resources/modules/mag_extended.tres", "tier": 1},
	{"path": "res://resources/modules/mag_quick.tres", "tier": 1},
	{"path": "res://resources/modules/trigger_rapid.tres", "tier": 1},
	{"path": "res://resources/modules/barrel_heavy.tres", "tier": 2},
	{"path": "res://resources/modules/core_energy.tres", "tier": 2},
	{"path": "res://resources/modules/core_pierce.tres", "tier": 2},
	{"path": "res://resources/modules/trigger_burst.tres", "tier": 2},
]

const PASSIVE_POOL: Array[Dictionary] = [
	{
		"id": &"passive_nano_plating",
		"name": "Nano-Plating",
		"desc": "+25 Máu tối đa, +2 Giáp tối đa\nHồi ngay +25 HP",
		"icon_path": PASSIVE_NANO_TEX_PATH,
		"fallback_icon_path": FALLBACK_NANO_TEX_PATH,
	},
	{
		"id": &"passive_thruster_servo",
		"name": "Thruster Servo",
		"desc": "+12% Tốc độ chạy\n-15% Hồi chiêu Dash",
		"icon_path": PASSIVE_THRUSTER_TEX_PATH,
		"fallback_icon_path": FALLBACK_THRUSTER_TEX_PATH,
	},
	{
		"id": &"passive_pulse_capacitor",
		"name": "Pulse Capacitor",
		"desc": "+10 ST Pulse Dash\n-20% Hồi chiêu Pulse",
		"icon_path": PASSIVE_PULSE_TEX_PATH,
		"fallback_icon_path": FALLBACK_PULSE_TEX_PATH,
	},
]

const CATEGORY_COLORS: Dictionary = {
	&"weapon": Color(0.22, 0.92, 1.0, 1.0),
	&"weapon_overclock": Color(0.22, 0.92, 1.0, 1.0),
	&"module": Color(0.76, 0.48, 1.0, 1.0),
	&"passive": Color(0.28, 0.96, 0.56, 1.0),
	&"consumable": Color(1.0, 0.78, 0.26, 1.0),
}

var _player: Player = null
var _stock: Array[Dictionary] = []
var _floor_num: int = 1


func _ready() -> void:
	visible = false
	btn_close.pressed.connect(close_shop)
	_apply_optional_panel_frame()


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			close_shop()
			get_viewport().set_input_as_handled()


func _apply_optional_panel_frame() -> void:
	if ResourceLoader.exists(SHOP_PANEL_TEX_PATH):
		var tex: Texture2D = load(SHOP_PANEL_TEX_PATH) as Texture2D
		if tex != null:
			frame_art.texture = tex
			frame_art.visible = true
			root_panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
			return
	frame_art.visible = false


func open_for_player(player: Player, stock: Array[Dictionary] = [], floor_num: int = 1) -> void:
	_player = player
	if _player == null:
		return
	_floor_num = maxi(1, floor_num)
	if stock.is_empty():
		_stock = generate_stock(_player, _floor_num, hash("%d|%d" % [_floor_num, Time.get_ticks_msec()]))
	else:
		_stock = stock

	if not _player.scrap_changed.is_connected(_on_player_scrap_changed):
		_player.scrap_changed.connect(_on_player_scrap_changed)

	title_label.text = "TRẠM TIẾP TẾ — TẦNG %d" % _floor_num
	_set_status("Chọn vật phẩm cần mua bằng Scrap:", Color(0.84, 0.93, 1.0, 0.95))
	visible = true
	_player.is_ui_open = true
	_play_ui_sfx(0.0, 1.0)
	_refresh()


func close_shop() -> void:
	if not visible:
		return
	visible = false
	if _player != null and is_instance_valid(_player):
		if _player.scrap_changed.is_connected(_on_player_scrap_changed):
			_player.scrap_changed.disconnect(_on_player_scrap_changed)
		_player.is_ui_open = false
	_play_ui_sfx(-2.0, 0.9)
	shop_closed.emit()


func generate_stock(player: Player, floor_num: int, shop_seed: int) -> Array[Dictionary]:
	var rng := RandomNumberGenerator.new()
	rng.seed = shop_seed if shop_seed != 0 else hash("%d|shop_default" % floor_num)
	var items: Array[Dictionary] = []
	var used_ids: Dictionary = {}

	# Slot 0: Vũ khí chưa sở hữu hoặc Ép xung MK-II nếu đã có đủ súng
	var slot0: Dictionary = _roll_weapon_slot(player, floor_num, rng)
	slot0["slot_idx"] = 0
	used_ids[slot0["id"]] = true
	items.append(slot0)

	# Slot 1 & 2: 2 Module khác nhau chưa sở hữu (ưu tiên khác loại ô gắn; thiếu thì bù Nâng cấp)
	var unowned_modules: Array[Dictionary] = _collect_unowned_modules(player)
	var first_slot_type: int = -1
	var first_tier: int = 0

	if not unowned_modules.is_empty():
		var pick1: Dictionary = unowned_modules[rng.randi() % unowned_modules.size()]
		var mod1: ModuleData = pick1["module"] as ModuleData
		first_slot_type = int(mod1.slot_type)
		first_tier = int(pick1["tier"])
		var slot1: Dictionary = _make_module_slot(1, mod1, String(pick1["path"]), first_tier, floor_num)
		used_ids[slot1["id"]] = true
		items.append(slot1)
	else:
		var fallback1: Dictionary = _roll_passive_slot(1, floor_num, rng, used_ids)
		used_ids[fallback1["id"]] = true
		items.append(fallback1)

	var remaining_mods: Array[Dictionary] = []
	for entry: Dictionary in unowned_modules:
		var m: ModuleData = entry["module"] as ModuleData
		if not used_ids.has(m.id):
			remaining_mods.append(entry)

	if not remaining_mods.is_empty():
		var diff_slot_mods: Array[Dictionary] = []
		var diff_slot_and_tier: Array[Dictionary] = []
		for entry: Dictionary in remaining_mods:
			var m: ModuleData = entry["module"] as ModuleData
			if int(m.slot_type) != first_slot_type:
				diff_slot_mods.append(entry)
				if int(entry["tier"]) != first_tier:
					diff_slot_and_tier.append(entry)
		var pool2: Array[Dictionary] = diff_slot_and_tier
		if pool2.is_empty():
			pool2 = diff_slot_mods
		if pool2.is_empty():
			pool2 = remaining_mods
		var pick2: Dictionary = pool2[rng.randi() % pool2.size()]
		var mod2: ModuleData = pick2["module"] as ModuleData
		var slot2: Dictionary = _make_module_slot(2, mod2, String(pick2["path"]), int(pick2["tier"]), floor_num)
		used_ids[slot2["id"]] = true
		items.append(slot2)
	else:
		var fallback2: Dictionary = _roll_passive_slot(2, floor_num, rng, used_ids)
		used_ids[fallback2["id"]] = true
		items.append(fallback2)

	# Slot 3: Nâng cấp bị động (Nano-Plating / Thruster Servo / Pulse Capacitor)
	var slot3: Dictionary = _roll_passive_slot(3, floor_num, rng, used_ids)
	used_ids[slot3["id"]] = true
	items.append(slot3)

	# Slot 4: Vật phẩm tiêu hao (HP Cell ưu tiên hơn khi máu < 70%)
	var slot4: Dictionary = _roll_consumable_slot(player, floor_num, rng)
	slot4["slot_idx"] = 4
	items.append(slot4)

	return items


func _roll_weapon_slot(player: Player, floor_num: int, rng: RandomNumberGenerator) -> Dictionary:
	var wc: WeaponController = player.weapon_controller if player != null else null
	var unowned: Array[Dictionary] = []
	if wc != null and wc.loadout_weapons.size() < WeaponController.MAX_LOADOUT_WEAPONS:
		for entry: Dictionary in SHOP_WEAPONS:
			if not wc.has_weapon(entry["id"] as StringName):
				unowned.append(entry)

	if not unowned.is_empty():
		var chosen: Dictionary = unowned[rng.randi() % unowned.size()]
		var w: WeaponData = load(String(chosen["resource_path"])) as WeaponData
		var w_name: String = w.display_name if w != null else String(chosen["id"]).capitalize()
		return {
			"slot_idx": 0,
			"kind": &"weapon",
			"id": chosen["id"],
			"name": w_name,
			"category_tag": "VŨ KHÍ",
			"desc": String(chosen["desc"]),
			"icon_path": String(chosen["icon_path"]),
			"fallback_icon_path": FALLBACK_OVERCLOCK_TEX_PATH,
			"resource_path": String(chosen["resource_path"]),
			"price": _scale_price(75, floor_num),
			"sold": false,
		}

	# Đã có đủ vũ khí -> cuộn Ép xung MK-II cho 1 khẩu ngẫu nhiên đang sở hữu
	var target_idx: int = 0
	var target_name: String = "Pistol"
	var target_id: StringName = &"pistol"
	var target_fallback_icon: String = FALLBACK_OVERCLOCK_TEX_PATH
	if wc != null and not wc.loadout_weapons.is_empty():
		target_idx = rng.randi() % wc.loadout_weapons.size()
		var target_w: WeaponData = wc.loadout_weapons[target_idx]
		if target_w != null:
			target_name = target_w.display_name
			target_id = target_w.id
			if target_w.sprite_texture != null and not target_w.sprite_texture.resource_path.is_empty():
				target_fallback_icon = target_w.sprite_texture.resource_path

	return {
		"slot_idx": 0,
		"kind": &"weapon_overclock",
		"id": StringName("overclock_%s" % String(target_id)),
		"weapon_index": target_idx,
		"name": _format_overclock_name(target_name),
		"category_tag": "VŨ KHÍ",
		"desc": "+20% Sát thương\n+15% Băng đạn",
		"icon_path": WEAPON_OVERCLOCK_TEX_PATH,
		"fallback_icon_path": target_fallback_icon,
		"resource_path": "",
		"price": _scale_price(85, floor_num),
		"sold": false,
	}


static func _format_overclock_name(base_name: String) -> String:
	if base_name.ends_with(" MK-II"):
		return base_name.trim_suffix(" MK-II") + " MK-III"
	if base_name.ends_with(" MK-III"):
		return base_name.trim_suffix(" MK-III") + " MK-IV"
	if base_name.ends_with(" MK-IV"):
		return base_name
	return "%s MK-II" % base_name


func _collect_unowned_modules(player: Player) -> Array[Dictionary]:
	var wc: WeaponController = player.weapon_controller if player != null else null
	var result: Array[Dictionary] = []
	for entry: Dictionary in MODULE_POOL:
		var path: String = String(entry["path"])
		var mod: ModuleData = load(path) as ModuleData
		if mod == null:
			continue
		if wc != null and wc.has_owned_module(mod.id):
			continue
		result.append({
			"module": mod,
			"path": path,
			"tier": int(entry["tier"]),
		})
	return result


func _make_module_slot(slot_idx: int, mod: ModuleData, path: String, tier: int, floor_num: int) -> Dictionary:
	var base_price: int = 45 if tier <= 1 else 65
	var icon_path: String = mod.icon_texture.resource_path if mod.icon_texture != null else ""
	return {
		"slot_idx": slot_idx,
		"kind": &"module",
		"id": mod.id,
		"name": mod.display_name,
		"category_tag": "MODULE",
		"desc": mod.description,
		"icon_path": icon_path,
		"fallback_icon_path": "",
		"resource_path": path,
		"price": _scale_price(base_price, floor_num),
		"sold": false,
	}


func _roll_passive_slot(slot_idx: int, floor_num: int, rng: RandomNumberGenerator, used_ids: Dictionary) -> Dictionary:
	var candidates: Array[Dictionary] = []
	for entry: Dictionary in PASSIVE_POOL:
		if not used_ids.has(entry["id"]):
			candidates.append(entry)
	if candidates.is_empty():
		candidates = PASSIVE_POOL.duplicate()
	var chosen: Dictionary = candidates[rng.randi() % candidates.size()]
	return {
		"slot_idx": slot_idx,
		"kind": &"passive",
		"id": chosen["id"],
		"name": String(chosen["name"]),
		"category_tag": "NÂNG CẤP",
		"desc": String(chosen["desc"]),
		"icon_path": String(chosen["icon_path"]),
		"fallback_icon_path": String(chosen["fallback_icon_path"]),
		"resource_path": "",
		"price": _scale_price(55, floor_num),
		"sold": false,
	}


func _roll_consumable_slot(player: Player, floor_num: int, rng: RandomNumberGenerator) -> Dictionary:
	var hp_weight: float = 0.55
	if player != null and player.damageable != null and player.damageable.max_hp > 0.0:
		if player.damageable.current_hp < player.damageable.max_hp * 0.7:
			hp_weight = 0.75
	if rng.randf() < hp_weight:
		return {
			"slot_idx": 4,
			"kind": &"consumable",
			"id": &"hp_cell",
			"name": "HP Cell",
			"category_tag": "TIÊU HAO",
			"desc": "Hồi ngay +35 HP",
			"icon_path": HP_CELL_TEX_PATH,
			"fallback_icon_path": HP_CELL_TEX_PATH,
			"resource_path": "",
			"price": _scale_price(25, floor_num),
			"sold": false,
		}
	return {
		"slot_idx": 4,
		"kind": &"consumable",
		"id": &"shield_cell",
		"name": "Shield Cell",
		"category_tag": "TIÊU HAO",
		"desc": "+2 Giáp tối đa\nHồi +15 HP",
		"icon_path": SHIELD_CELL_TEX_PATH,
		"fallback_icon_path": SHIELD_CELL_TEX_PATH,
		"resource_path": "",
		"price": _scale_price(35, floor_num),
		"sold": false,
	}


static func _scale_price(base_price: int, floor_num: int) -> int:
	var mult: float = 1.0
	if floor_num == 2:
		mult = 1.15
	elif floor_num >= 3:
		mult = 1.25
	return int(round(float(base_price) * mult / 5.0)) * 5


func _on_player_scrap_changed(_new_amount: int) -> void:
	if visible:
		_refresh()


func _refresh() -> void:
	if _player == null:
		return
	scrap_label.text = "%d" % _player.scrap
	_rebuild_cards()


func _rebuild_cards() -> void:
	for child: Node in cards_row.get_children():
		cards_row.remove_child(child)
		child.queue_free()

	for i: int in range(_stock.size()):
		var slot: Dictionary = _stock[i]
		cards_row.add_child(_build_card(i, slot))


func _build_card(slot_idx: int, slot: Dictionary) -> Control:
	var kind: StringName = slot.get("kind", &"consumable") as StringName
	var accent: Color = CATEGORY_COLORS.get(kind, Color(0.55, 0.85, 1.0, 1.0)) as Color
	var is_sold: bool = bool(slot.get("sold", false))
	var price: int = int(slot.get("price", 0))
	var can_afford: bool = (_player != null and _player.scrap >= price)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(152, 248)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL

	var card_style := StyleBoxTexture.new()
	card_style.texture = CARD_FRAME_TEX
	card_style.texture_margin_left = 14.0
	card_style.texture_margin_top = 14.0
	card_style.texture_margin_right = 14.0
	card_style.texture_margin_bottom = 14.0
	card_style.content_margin_left = 10.0
	card_style.content_margin_top = 10.0
	card_style.content_margin_right = 10.0
	card_style.content_margin_bottom = 10.0
	card_style.modulate_color = Color(0.55, 0.62, 0.72, 0.75) if is_sold else Color.WHITE.lerp(accent, 0.16)
	card.add_theme_stylebox_override("panel", card_style)
	if is_sold:
		card.modulate = Color(0.62, 0.68, 0.74, 0.72)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	card.add_child(vbox)

	# 1. Nhãn phân loại (Category pill)
	var pill_panel := PanelContainer.new()
	var pill_style := StyleBoxFlat.new()
	pill_style.bg_color = Color(accent.r, accent.g, accent.b, 0.18)
	pill_style.border_color = Color(accent.r, accent.g, accent.b, 0.85)
	pill_style.set_border_width_all(1)
	pill_style.set_corner_radius_all(3)
	pill_style.content_margin_left = 6.0
	pill_style.content_margin_top = 2.0
	pill_style.content_margin_right = 6.0
	pill_style.content_margin_bottom = 2.0
	pill_panel.add_theme_stylebox_override("panel", pill_style)
	vbox.add_child(pill_panel)

	var pill_lbl := Label.new()
	pill_lbl.text = String(slot.get("category_tag", "VẬT PHẨM"))
	pill_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pill_lbl.add_theme_font_override("font", FONT_BOLD)
	pill_lbl.add_theme_font_size_override("font_size", 10)
	pill_lbl.add_theme_color_override("font_color", accent)
	pill_panel.add_child(pill_lbl)

	# 2. Biểu tượng vật phẩm 48x48 (NEAREST)
	var icon_center := CenterContainer.new()
	icon_center.custom_minimum_size = Vector2(0, 62)
	vbox.add_child(icon_center)

	var icon_rect := TextureRect.new()
	icon_rect.custom_minimum_size = Vector2(48, 48)
	icon_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon_rect.texture = _load_optional_texture(
		String(slot.get("icon_path", "")),
		String(slot.get("fallback_icon_path", ""))
	)
	icon_center.add_child(icon_rect)

	# 3. Tên vật phẩm
	var name_lbl := Label.new()
	name_lbl.text = String(slot.get("name", "Vật phẩm"))
	name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_lbl.custom_minimum_size = Vector2(0, 34)
	name_lbl.add_theme_font_override("font", FONT_BOLD)
	name_lbl.add_theme_font_size_override("font_size", 13)
	name_lbl.add_theme_color_override("font_color", Color(0.96, 0.99, 1.0, 1.0))
	name_lbl.add_theme_color_override("font_outline_color", Color(0.03, 0.05, 0.09, 1.0))
	name_lbl.add_theme_constant_override("outline_size", 3)
	vbox.add_child(name_lbl)

	# 4. Mô tả chỉ số ngắn gọn
	var desc_lbl := Label.new()
	desc_lbl.text = String(slot.get("desc", ""))
	desc_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	desc_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	desc_lbl.add_theme_font_override("font", FONT_REGULAR)
	desc_lbl.add_theme_font_size_override("font_size", 11)
	desc_lbl.add_theme_color_override("font_color", Color(0.82, 0.90, 0.96, 0.95))
	vbox.add_child(desc_lbl)

	# 5. Nút mua kèm biểu tượng Scrap + giá hoặc trạng thái ĐÃ MUA
	var buy_btn := Button.new()
	buy_btn.custom_minimum_size = Vector2(0, 38)
	buy_btn.focus_mode = Control.FOCUS_NONE

	if is_sold:
		buy_btn.text = "ĐÃ MUA"
		buy_btn.disabled = true
		buy_btn.add_theme_font_override("font", FONT_BOLD)
		buy_btn.add_theme_font_size_override("font_size", 12)
		buy_btn.add_theme_color_override("font_disabled_color", Color(0.62, 0.72, 0.80, 0.9))
	else:
		buy_btn.text = ""
		buy_btn.disabled = not can_afford
		if not can_afford:
			buy_btn.modulate = Color(1.0, 0.52, 0.52, 0.88)

		var btn_row := HBoxContainer.new()
		btn_row.set_anchors_preset(Control.PRESET_FULL_RECT)
		btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
		btn_row.add_theme_constant_override("separation", 5)
		btn_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		buy_btn.add_child(btn_row)

		var scrap_icon := TextureRect.new()
		scrap_icon.custom_minimum_size = Vector2(18, 18)
		scrap_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		scrap_icon.texture = SCRAP_ICON_TEX
		scrap_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		scrap_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		scrap_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		scrap_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn_row.add_child(scrap_icon)

		var price_lbl := Label.new()
		price_lbl.text = "%d" % price
		price_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		price_lbl.add_theme_font_override("font", FONT_BOLD)
		price_lbl.add_theme_font_size_override("font_size", 14)
		price_lbl.add_theme_color_override(
			"font_color",
			Color(1.0, 0.88, 0.34, 1.0) if can_afford else Color(1.0, 0.45, 0.45, 1.0)
		)
		price_lbl.add_theme_color_override("font_outline_color", Color(0.03, 0.05, 0.09, 1.0))
		price_lbl.add_theme_constant_override("outline_size", 3)
		price_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn_row.add_child(price_lbl)

		buy_btn.pressed.connect(_on_buy_slot.bind(slot_idx))

	vbox.add_child(buy_btn)
	return card


func _on_buy_slot(slot_idx: int) -> void:
	if _player == null or slot_idx < 0 or slot_idx >= _stock.size():
		return
	var slot: Dictionary = _stock[slot_idx]
	if bool(slot.get("sold", false)):
		return

	var item_id: StringName = slot.get("id", &"") as StringName
	var kind: StringName = slot.get("kind", &"") as StringName
	var price: int = int(slot.get("price", 0))

	if item_id == &"hp_cell" and _player.damageable.current_hp >= _player.damageable.max_hp:
		_set_status("Máu đã đầy!", Color(1.0, 0.78, 0.32, 1.0))
		_play_ui_sfx(-3.0, 0.8)
		return

	if _player.scrap < price:
		_set_status("Không đủ Scrap! Cần %d Scrap." % price, Color(1.0, 0.48, 0.48, 1.0))
		_play_ui_sfx(-3.0, 0.8)
		return

	var feedback: String = ""
	match kind:
		&"consumable":
			if item_id == &"hp_cell":
				_player.add_scrap(-price)
				_player.damageable.heal(35.0)
				feedback = "Đã mua HP Cell (+35 HP)!"
			else:
				_player.add_scrap(-price)
				_player.add_max_armor(2)
				_player.damageable.heal(15.0)
				feedback = "Đã mua Shield Cell (+2 Giáp tối đa, +15 HP)!"
		&"weapon":
			var w: WeaponData = load(String(slot.get("resource_path", ""))) as WeaponData
			if w == null or not _player.weapon_controller.add_weapon(w):
				_set_status("Không thể nhận thêm vũ khí này!", Color(1.0, 0.55, 0.45, 1.0))
				_play_ui_sfx(-3.0, 0.8)
				return
			_player.add_scrap(-price)
			feedback = "Đã mua & trang bị vũ khí: %s!" % w.display_name
		&"weapon_overclock":
			var wc: WeaponController = _player.weapon_controller
			var target_idx: int = clampi(int(slot.get("weapon_index", 0)), 0, maxi(0, wc.loadout_weapons.size() - 1))
			var upgraded: WeaponData = wc.overclock_weapon(target_idx)
			if upgraded == null:
				_set_status("Không có vũ khí hợp lệ để ép xung!", Color(1.0, 0.55, 0.45, 1.0))
				_play_ui_sfx(-3.0, 0.8)
				return
			_player.add_scrap(-price)
			feedback = "Đã ép xung %s (+20%% ST, +15%% Băng đạn)!" % upgraded.display_name
		&"module":
			var mod: ModuleData = load(String(slot.get("resource_path", ""))) as ModuleData
			if mod == null:
				return
			_player.add_scrap(-price)
			var wc: WeaponController = _player.weapon_controller
			wc.add_owned_module(mod)
			var prev: ModuleData = wc.equip_module(mod)
			if prev != null and prev.id != mod.id:
				wc.add_owned_module(prev)
				feedback = "Đã gắn %s (module cũ %s lưu trong [Tab])" % [mod.display_name, prev.display_name]
			else:
				feedback = "Đã mua & gắn module: %s!" % mod.display_name
		&"passive":
			_player.add_scrap(-price)
			match item_id:
				&"passive_nano_plating":
					_player.add_max_hp(25)
					_player.add_max_armor(2)
					feedback = "Đã lắp Nano-Plating (+25 Máu tối đa, +2 Giáp tối đa & hồi +25 HP)!"
				&"passive_thruster_servo":
					_player.apply_thruster_servo()
					feedback = "Đã lắp Thruster Servo (+12% Tốc độ, -15% Hồi Dash)!"
				&"passive_pulse_capacitor":
					_player.apply_pulse_capacitor()
					feedback = "Đã lắp Pulse Capacitor (+10 ST Pulse, -20% Hồi Pulse)!"
				_:
					feedback = "Đã kích hoạt nâng cấp!"

	slot["sold"] = true
	_play_sfx("coin_collect", 0.0, 1.05)
	_set_status(feedback, Color(0.42, 1.0, 0.68, 1.0))
	_refresh()


func _set_status(text: String, color: Color) -> void:
	if status_label == null:
		return
	status_label.text = text
	status_label.add_theme_color_override("font_color", color)


func _load_optional_texture(primary_path: String, fallback_path: String) -> Texture2D:
	if not primary_path.is_empty() and ResourceLoader.exists(primary_path):
		var tex: Texture2D = load(primary_path) as Texture2D
		if tex != null:
			return tex
	if not fallback_path.is_empty() and ResourceLoader.exists(fallback_path):
		return load(fallback_path) as Texture2D
	return null


func _play_ui_sfx(volume_db_offset: float = 0.0, pitch_scale: float = 1.0) -> void:
	_play_sfx("ui_click", volume_db_offset, pitch_scale)


func _play_sfx(sfx_key: String, volume_db_offset: float = 0.0, pitch_scale: float = 1.0) -> void:
	var audio_mgr := get_node_or_null("/root/AudioManager")
	if audio_mgr != null and audio_mgr.has_method("play_sfx"):
		audio_mgr.play_sfx(sfx_key, volume_db_offset, pitch_scale)
