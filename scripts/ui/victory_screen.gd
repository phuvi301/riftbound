class_name VictoryScreen
extends Control
## Màn hình chiến thắng & Văn bản Epilogue kết thúc cốt truyện (Người C - Milestone M3).

signal return_to_menu_requested()
signal retry_requested()

@onready var lbl_title: Label = $Panel/VBox/LblTitle
@onready var lbl_stats: Label = $Panel/VBox/LblStats
@onready var btn_retry: Button = $Panel/VBox/HBox/BtnRetry
@onready var btn_menu: Button = $Panel/VBox/HBox/BtnMenu


func _ready() -> void:
	btn_retry.pressed.connect(func(): retry_requested.emit())
	btn_menu.pressed.connect(func(): return_to_menu_requested.emit())
	visible = false


func show_victory(stats: Dictionary = {}) -> void:
	var floors_cleared: int = stats.get("floors", 3)
	var logs_unlocked: int = LoreManager.get_unlocked_count()
	var kills: int = stats.get("kills", 0)
	lbl_stats.text = "\"Năng lượng vết nứt đã tiêu tán... Lõi trạm Asterion tạm thời ổn định.\nDữ liệu trích xuất đã sẵn sàng để gửi về Frontier.\"\n\n• Số tầng đã vượt qua: %d / 3\n• Kẻ địch đã tiêu diệt: %d\n• Nhật ký cốt truyện đã giải mã: %d / 3" % [
		floors_cleared,
		kills,
		logs_unlocked
	]
	visible = true
