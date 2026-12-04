class_name ShopStation
extends Area2D
## Trạm tiếp tế trong phòng Shop: nhấn E để mở giao diện mua vật phẩm/module.

@onready var prompt_label: Label = $PromptLabel
@onready var shop_panel: ShopPanel = $ShopPanel

var _player_in_range: Player = null


func _ready() -> void:
	prompt_label.visible = false
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func _unhandled_input(event: InputEvent) -> void:
	if _player_in_range == null:
		return
	if event.is_action_pressed("interact"):
		if shop_panel.visible:
			shop_panel.close_shop()
		else:
			shop_panel.open_for_player(_player_in_range)
		get_viewport().set_input_as_handled()


func _on_body_entered(body: Node2D) -> void:
	if body is Player:
		var p: Player = body as Player
		if p.peer_id == NetworkManager.local_peer_id:
			_player_in_range = p
			prompt_label.visible = true


func _on_body_exited(body: Node2D) -> void:
	if body == _player_in_range:
		if shop_panel.visible:
			shop_panel.close_shop()
		_player_in_range = null
		prompt_label.visible = false
