class_name LoreCodex
extends Control
## Giao diện Thư viện Nhật ký cốt truyện (Codex Archive) cho Người C.
## Cho phép người chơi xem lại các Data Logs đã giải mã từ các lượt chơi trước.

@onready var btn_log_1: Button = $Panel/VBox/HBoxTabs/BtnLog1
@onready var btn_log_2: Button = $Panel/VBox/HBoxTabs/BtnLog2
@onready var btn_log_3: Button = $Panel/VBox/HBoxTabs/BtnLog3
@onready var lbl_title: Label = $Panel/VBox/LblTitle
@onready var txt_content: RichTextLabel = $Panel/VBox/TxtContent
@onready var btn_close: Button = $Panel/VBox/BtnClose


func _ready() -> void:
	btn_log_1.pressed.connect(func(): _select_log("log_01"))
	btn_log_2.pressed.connect(func(): _select_log("log_02"))
	btn_log_3.pressed.connect(func(): _select_log("log_03"))
	btn_close.pressed.connect(close_codex)
	visible = false


func open_codex() -> void:
	_refresh_buttons()
	_select_log("log_01")
	visible = true


func close_codex() -> void:
	visible = false


func _refresh_buttons() -> void:
	btn_log_1.text = "Log #01" + (" [MỞ]" if LoreManager.is_log_unlocked("log_01") else " [KHÓA]")
	btn_log_2.text = "Log #02" + (" [MỞ]" if LoreManager.is_log_unlocked("log_02") else " [KHÓA]")
	btn_log_3.text = "Log #03" + (" [MỞ]" if LoreManager.is_log_unlocked("log_03") else " [KHÓA]")


func _select_log(log_id: String) -> void:
	if LoreManager.is_log_unlocked(log_id):
		var data: Dictionary = LoreManager.get_log_data(log_id)
		lbl_title.text = data["title"]
		txt_content.text = data["content"]
	else:
		lbl_title.text = "DỮ LIỆU ĐÃ BỊ MÃ HÓA"
		txt_content.text = "[Chưa tìm thấy trạm dữ liệu này trong các lượt thám hiểm trạm Asterion.]"
