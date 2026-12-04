class_name ShopPanel
extends CanvasLayer
## Giao diện Shop trong lượt chơi: mua HP Cell, Shield Cell và Module bằng Scrap.

@onready var scrap_label: Label = $CenterContainer/PanelContainer/MarginContainer/VBox/HeaderRow/ScrapLabel
@onready var status_label: Label = $CenterContainer/PanelContainer/MarginContainer/VBox/StatusLabel
@onready var btn_hp: Button = $CenterContainer/PanelContainer/MarginContainer/VBox/ItemsBox/BtnBuyHP
@onready var btn_shield: Button = $CenterContainer/PanelContainer/MarginContainer/VBox/ItemsBox/BtnBuyShield
@onready var btn_module: Button = $CenterContainer/PanelContainer/MarginContainer/VBox/ItemsBox/BtnBuyModule
@onready var btn_close: Button = $CenterContainer/PanelContainer/MarginContainer/VBox/HeaderRow/CloseButton

var _player: Player = null

const PRICE_HP: int = 15
const PRICE_SHIELD: int = 20
const PRICE_MODULE: int = 30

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


func _ready() -> void:
	visible = false
	btn_close.pressed.connect(close_shop)
	btn_hp.pressed.connect(_on_buy_hp)
	btn_shield.pressed.connect(_on_buy_shield)
	btn_module.pressed.connect(_on_buy_module)


func open_for_player(player: Player) -> void:
	_player = player
	if _player == null:
		return
	visible = true
	_player.is_ui_open = true
	status_label.text = "Chọn vật phẩm cần mua:"
	_refresh()


func close_shop() -> void:
	visible = false
	if _player != null:
		_player.is_ui_open = false


func _refresh() -> void:
	if _player == null:
		return
	scrap_label.text = "Scrap: %d" % _player.scrap
	btn_hp.disabled = _player.scrap < PRICE_HP or _player.damageable.current_hp >= _player.damageable.max_hp
	btn_shield.disabled = _player.scrap < PRICE_SHIELD
	btn_module.disabled = _player.scrap < PRICE_MODULE


func _on_buy_hp() -> void:
	if _player == null or _player.scrap < PRICE_HP:
		return
	_player.add_scrap(-PRICE_HP)
	_player.damageable.heal(30.0)
	status_label.text = "Đã mua HP Cell (+30 HP)!"
	_refresh()


func _on_buy_shield() -> void:
	if _player == null or _player.scrap < PRICE_SHIELD:
		return
	_player.add_scrap(-PRICE_SHIELD)
	_player.damageable.armor += 2.0
	_player.damageable.heal(10.0)
	status_label.text = "Đã mua Shield Cell (+2 Giáp, +10 HP)!"
	_refresh()


func _on_buy_module() -> void:
	if _player == null or _player.scrap < PRICE_MODULE:
		return
	var path: String = MODULE_PATHS[randi() % MODULE_PATHS.size()]
	var mod: ModuleData = load(path) as ModuleData
	if mod == null:
		return
	_player.add_scrap(-PRICE_MODULE)
	_player.weapon_controller.equip_module(mod)
	status_label.text = "Đã mua & gắn: %s (%s)!" % [mod.display_name, mod.description]
	_refresh()
