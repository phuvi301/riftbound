extends Node2D
## Phòng thử độc lập cho Thành viên A (M1): kiểm tra Nova, Pistol, đạn, va chạm tường và bia bắn.

@onready var player: Player = $Player
@onready var hud: HUDMinimal = $HUDMinimal
@onready var inventory_panel: InventoryPanel = $InventoryPanel


func _ready() -> void:
	hud.bind_player(player)
	inventory_panel.bind_player(player)
