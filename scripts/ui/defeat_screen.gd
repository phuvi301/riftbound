class_name DefeatScreen
extends Control
## Màn hình thất bại (Người C - Milestone M3).
## Hiển thị khi toàn bộ người chơi tử trận; cung cấp tùy chọn Thử lại hoặc Về Căn cứ.

signal retry_requested()
signal return_to_menu_requested()

@onready var lbl_stats: Label = $Panel/VBox/LblStats
@onready var btn_retry: Button = $Panel/VBox/HBox/BtnRetry
@onready var btn_menu: Button = $Panel/VBox/HBox/BtnMenu


func _ready() -> void:
	btn_retry.pressed.connect(func(): retry_requested.emit())
	btn_menu.pressed.connect(func(): return_to_menu_requested.emit())
	visible = false


func show_defeat(stats: Dictionary = {}) -> void:
	var floor_reached: int = stats.get("floor", 1)
	var logs_read: int = stats.get("logs", 0)
	lbl_stats.text = "NHIỆM VỤ THẤT BẠI!\n\n• Toàn bộ đội thám hiểm đã bị vô hiệu hóa.\n• Tầng đạt được: %d / 3\n• Nhật ký đã giải mã: %d / 3" % [floor_reached, logs_read]
	visible = true
