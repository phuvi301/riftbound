class_name ShopStation
extends Area2D
## Trạm tiếp tế trong phòng Shop: nhấn [E] trong vùng gần hoặc Click chuột trái trực tiếp để mở ShopPanel.

@export var floor_num: int = 1
@export var shop_seed: int = 0
@export var click_interact_range: float = 240.0

@onready var sprite: Sprite2D = $Sprite2D
@onready var prompt_label: WorldPrompt = $PromptLabel
@onready var shop_panel: ShopPanel = $ShopPanel

const CLICK_RECT: Rect2 = Rect2(-22.0, -34.0, 44.0, 38.0)
const HOVER_MODULATE: Color = Color(1.22, 1.32, 1.40, 1.0)

var _player_in_range: Player = null
var _active_player: Player = null
var _is_hovered: bool = false
var _stock: Array[Dictionary] = []
var _stock_key: String = ""


func _ready() -> void:
	prompt_label.visible = false
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	if shop_panel != null and not shop_panel.shop_closed.is_connected(_on_shop_closed):
		shop_panel.shop_closed.connect(_on_shop_closed)


func setup(p_floor_num: int = 1, p_shop_seed: int = 0) -> void:
	floor_num = maxi(1, p_floor_num)
	shop_seed = p_shop_seed
	var new_key: String = "%d|%d" % [floor_num, shop_seed]
	if new_key != _stock_key:
		_stock.clear()
		_stock_key = ""


func _process(_delta: float) -> void:
	if shop_panel != null and shop_panel.visible:
		if _active_player == null or not is_instance_valid(_active_player) or _active_player.damageable.is_dead:
			shop_panel.close_shop()
		elif global_position.distance_to(_active_player.global_position) > click_interact_range + 48.0:
			shop_panel.close_shop()

	var local_p: Player = _get_local_player()
	var can_hover: bool = false
	if (
		local_p != null
		and not local_p.damageable.is_dead
		and not local_p.is_ui_open
		and not get_tree().paused
		and get_viewport().gui_get_hovered_control() == null
		and global_position.distance_to(local_p.global_position) <= click_interact_range
	):
		var local_mouse: Vector2 = to_local(get_global_mouse_position())
		can_hover = CLICK_RECT.has_point(local_mouse)

	if can_hover != _is_hovered:
		_is_hovered = can_hover
		if sprite != null:
			sprite.modulate = HOVER_MODULATE if _is_hovered else Color.WHITE
	_update_prompt_visibility()


func _input(event: InputEvent) -> void:
	if get_tree().paused:
		return

	# Click chuột trái trực tiếp vào trạm trong tầm tương tác (chặn bắn đạn ngoài ý muốn)
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			if get_viewport().gui_get_hovered_control() != null:
				return
			var local_p: Player = _get_local_player()
			if local_p == null or local_p.damageable.is_dead or local_p.is_ui_open:
				return
			if global_position.distance_to(local_p.global_position) > click_interact_range:
				return
			var local_mouse: Vector2 = to_local(get_global_mouse_position())
			if not CLICK_RECT.has_point(local_mouse):
				return
			local_p.is_ui_open = true
			_open_shop_for(local_p)
			get_viewport().set_input_as_handled()
			return

	# Nhấn [E] để bật/tắt Shop khi đang ở trong vùng gần (hoặc đóng Shop đang mở)
	if event.is_action_pressed("interact"):
		var focused: Control = get_viewport().gui_get_focus_owner()
		if focused is LineEdit or focused is TextEdit:
			return
		if shop_panel != null and shop_panel.visible:
			shop_panel.close_shop()
			get_viewport().set_input_as_handled()
			return
		if _player_in_range != null and is_instance_valid(_player_in_range) and not _player_in_range.damageable.is_dead and not _player_in_range.is_ui_open:
			_player_in_range.is_ui_open = true
			_open_shop_for(_player_in_range)
			get_viewport().set_input_as_handled()


func _open_shop_for(player: Player) -> void:
	if shop_panel == null or player == null:
		return
	var current_key: String = "%d|%d" % [floor_num, shop_seed]
	if _stock.is_empty() or _stock_key != current_key:
		var effective_seed: int = shop_seed if shop_seed != 0 else hash("%d|%d|%d" % [floor_num, int(round(global_position.x)), int(round(global_position.y))])
		_stock = shop_panel.generate_stock(player, floor_num, effective_seed)
		_stock_key = current_key
	_active_player = player
	_is_hovered = false
	if sprite != null:
		sprite.modulate = Color.WHITE
	prompt_label.visible = false
	shop_panel.open_for_player(player, _stock, floor_num)


func _on_shop_closed() -> void:
	_active_player = null
	_update_prompt_visibility()


func _on_body_entered(body: Node2D) -> void:
	if body is Player:
		var p: Player = body as Player
		if p.peer_id == NetworkManager.local_peer_id:
			_player_in_range = p
			_update_prompt_visibility()


func _on_body_exited(body: Node2D) -> void:
	if body == _player_in_range:
		_player_in_range = null
		_update_prompt_visibility()


func _update_prompt_visibility() -> void:
	if prompt_label == null:
		return
	var is_open: bool = (shop_panel != null and shop_panel.visible)
	prompt_label.visible = (not is_open) and ((_player_in_range != null) or _is_hovered)


func _get_local_player() -> Player:
	if _player_in_range != null and is_instance_valid(_player_in_range):
		return _player_in_range
	if _active_player != null and is_instance_valid(_active_player):
		return _active_player
	for node: Node in get_tree().get_nodes_in_group("player"):
		if node is Player:
			var p: Player = node as Player
			if p.peer_id == NetworkManager.local_peer_id:
				return p
	return null
