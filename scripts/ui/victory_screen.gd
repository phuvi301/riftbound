class_name VictoryScreen
extends Control
## Màn hình chiến thắng / Hoàn thành nhiệm vụ phong ấn Rift.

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
	var logs_read: int = stats.get("logs", 1)
	lbl_stats.text = "CHIẾN DỊCH HOÀN THÀNH XUẤT SẮC!\n\n• Vết nứt Rift tại Khu Lõi đã được phong ấn hoàn toàn.\n• Số tầng đã vượt qua: %d/3\n• Nhật ký cốt truyện đã giải mã: %d\n• Trạng thái trạm Asterion: Ổn định tạm thời" % [floors_cleared, logs_read]
	visible = true
