class_name DataLogViewer
extends Control
## Giao diện cửa sổ đọc nhật ký cốt truyện (Người C - Milestone M2).
## Client-side popup theo khung datalog_panel.png, hỗ trợ chuyển nhanh các Data Log ở sidebar trái.

const FONT_BOLD: FontFile = preload("res://assets/fonts/ChakraPetch-Bold.ttf")
const DATA_ICON_TEX: Texture2D = preload("res://assets/sprites/ui/hud/data_icon.png")

@onready var panel: Panel = $Panel
@onready var log_list: VBoxContainer = $Panel/LogList
@onready var lbl_title: Label = $Panel/VBox/LblTitle
@onready var txt_content: RichTextLabel = $Panel/VBox/TxtContent
@onready var btn_close: Button = $Panel/BtnClose

var _active_log_id: String = ""


func _ready() -> void:
	btn_close.pressed.connect(close_log)
	visible = false


func open_log(title: String, content: String) -> void:
	lbl_title.text = title
	txt_content.text = content
	_active_log_id = _find_log_id_by_title(title)
	_rebuild_sidebar()
	visible = true
	_set_local_player_ui_open(true)


func close_log() -> void:
	visible = false
	_set_local_player_ui_open(false)


func _set_local_player_ui_open(is_open: bool) -> void:
	for node: Node in get_tree().get_nodes_in_group("player"):
		if node is Player and node.peer_id == NetworkManager.local_peer_id:
			node.is_ui_open = is_open
			break


func _find_log_id_by_title(title: String) -> String:
	var lore_mgr := get_node_or_null("/root/LoreManager")
	if lore_mgr == null:
		return ""
	for log_id: String in lore_mgr.LOG_DATABASE.keys():
		var data: Dictionary = lore_mgr.LOG_DATABASE[log_id]
		if String(data.get("title", "")) == title:
			return log_id
	return ""


func _rebuild_sidebar() -> void:
	if log_list == null:
		return
	for c: Node in log_list.get_children():
		c.queue_free()

	var lore_mgr := get_node_or_null("/root/LoreManager")
	if lore_mgr == null:
		return

	var log_ids: Array = lore_mgr.LOG_DATABASE.keys()
	log_ids.sort()
	for i: int in range(log_ids.size()):
		var log_id: String = String(log_ids[i])
		var unlocked: bool = lore_mgr.is_log_unlocked(log_id) or (log_id == _active_log_id)
		var is_active: bool = (log_id == _active_log_id)

		var btn := Button.new()
		btn.custom_minimum_size = Vector2(54, 54)
		btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		btn.disabled = not unlocked

		var style := StyleBoxFlat.new()
		style.corner_radius_top_left = 3
		style.corner_radius_top_right = 3
		style.corner_radius_bottom_right = 3
		style.corner_radius_bottom_left = 3
		style.border_width_left = 2
		style.border_width_top = 2
		style.border_width_right = 2
		style.border_width_bottom = 2
		if is_active:
			style.bg_color = Color(0.05, 0.28, 0.34, 0.95)
			style.border_color = Color(0.18, 0.95, 1.0, 1.0)
		elif unlocked:
			style.bg_color = Color(0.1, 0.14, 0.2, 0.9)
			style.border_color = Color(0.35, 0.48, 0.62, 0.9)
		else:
			style.bg_color = Color(0.07, 0.09, 0.13, 0.75)
			style.border_color = Color(0.2, 0.24, 0.3, 0.6)

		var hover_style := style.duplicate() as StyleBoxFlat
		hover_style.border_color = Color(0.35, 0.96, 1.0, 1.0)
		btn.add_theme_stylebox_override("normal", style)
		btn.add_theme_stylebox_override("hover", hover_style)
		btn.add_theme_stylebox_override("pressed", hover_style)
		btn.add_theme_stylebox_override("disabled", style)
		btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())

		var box := VBoxContainer.new()
		box.set_anchors_preset(Control.PRESET_FULL_RECT)
		box.alignment = BoxContainer.ALIGNMENT_CENTER
		box.add_theme_constant_override("separation", 1)
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(box)

		var icon := TextureRect.new()
		icon.custom_minimum_size = Vector2(24, 24)
		icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		icon.texture = DATA_ICON_TEX
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.modulate = Color(0.35, 1.0, 1.0, 1.0) if is_active else (Color(0.75, 0.85, 0.92, 0.9) if unlocked else Color(0.35, 0.4, 0.46, 0.55))
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(icon)

		var lbl := Label.new()
		lbl.text = "#0%d" % (i + 1)
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.add_theme_font_override("font", FONT_BOLD)
		lbl.add_theme_font_size_override("font_size", 10)
		lbl.add_theme_color_override("font_color", Color(0.35, 1.0, 1.0, 1.0) if is_active else (Color(0.8, 0.88, 0.95, 0.9) if unlocked else Color(0.45, 0.5, 0.58, 0.65)))
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(lbl)

		if unlocked:
			var log_data: Dictionary = lore_mgr.get_log_data(log_id)
			var t_str: String = String(log_data.get("title", ""))
			var c_str: String = String(log_data.get("content", ""))
			btn.tooltip_text = t_str
			btn.pressed.connect(func() -> void:
				open_log(t_str, c_str)
			)
		else:
			btn.tooltip_text = "Nhật ký #0%d (Chưa mở khóa)" % (i + 1)

		log_list.add_child(btn)


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return

	if event.is_action_pressed("ui_cancel") or (event is InputEventKey and event.pressed and (event.keycode == KEY_ESCAPE or event.keycode == KEY_E)):
		close_log()
		get_viewport().set_input_as_handled()
