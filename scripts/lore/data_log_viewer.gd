class_name DataLogViewer
extends Control
## Giao diện cửa sổ đọc nhật ký cốt truyện (Người C - Milestone M2).
## Client-side popup, không tạm dừng game co-op.

@onready var panel: Panel = $Panel
@onready var lbl_title: Label = $Panel/VBox/LblTitle
@onready var txt_content: RichTextLabel = $Panel/VBox/TxtContent
@onready var btn_close: Button = $Panel/VBox/BtnClose


func _ready() -> void:
	btn_close.pressed.connect(close_log)
	visible = false


func open_log(title: String, content: String) -> void:
	lbl_title.text = title
	txt_content.text = content
	visible = true


func close_log() -> void:
	visible = false


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return

	if event.is_action_pressed("ui_cancel") or (event is InputEventKey and event.pressed and (event.keycode == KEY_ESCAPE or event.keycode == KEY_E)):
		close_log()
		get_viewport().set_input_as_handled()
