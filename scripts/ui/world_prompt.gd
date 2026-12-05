class_name WorldPrompt
extends PanelContainer
## Nhãn tương tác trong không gian thế giới siêu nét (render 2x rồi thu 0.5x, lọc tuyến tính).
## Dùng chung cho ShopStation, DataLogTerminal, Elevator và RiftDevice để đồng bộ giao diện Riftbound.

const FONT_BOLD: FontFile = preload("res://assets/fonts/ChakraPetch-Bold.ttf")

const BG_COLOR: Color = Color(0.03, 0.06, 0.11, 0.88)
const OUTLINE_COLOR: Color = Color(0.02, 0.04, 0.08, 0.96)

const ACCENT_CYAN: Color = Color(0.239, 0.878, 0.980, 1.0)
const ACCENT_LOCKED: Color = Color(1.0, 0.400, 0.400, 1.0)
const ACCENT_READY: Color = Color(0.365, 1.0, 0.541, 1.0)
const ACCENT_GOLD: Color = Color(1.0, 0.808, 0.302, 1.0)

@export_multiline var text: String = "":
	set(val):
		text = val
		if _label != null:
			_label.text = text
			recenter()

## Điểm neo đáy-giữa của khung prompt trong tọa độ cục bộ của node cha.
@export var anchor_position: Vector2 = Vector2.ZERO:
	set(val):
		anchor_position = val
		if is_inside_tree():
			_apply_anchor_position()

@export var font_size: int = 22:
	set(val):
		font_size = maxi(val, 12)
		if _label != null:
			_label.add_theme_font_size_override("font_size", font_size)
			recenter()

@export var accent_color: Color = ACCENT_CYAN:
	set(val):
		accent_color = val
		_apply_accent()

var _label: Label = null
var _panel_style: StyleBoxFlat = null
var _initialized: bool = false


func _ready() -> void:
	_ensure_initialized()


func _ensure_initialized() -> void:
	if _initialized:
		return
	_initialized = true

	# Render ở 2x font size rồi scale 0.5x + linear filter để nét căng ở Camera2D.zoom = (2, 2).
	scale = Vector2(0.5, 0.5)
	z_index = 20
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	pivot_offset = Vector2.ZERO

	_panel_style = StyleBoxFlat.new()
	_panel_style.bg_color = BG_COLOR
	_panel_style.border_width_left = 2
	_panel_style.border_width_top = 2
	_panel_style.border_width_right = 2
	_panel_style.border_width_bottom = 2
	_panel_style.corner_radius_top_left = 6
	_panel_style.corner_radius_top_right = 6
	_panel_style.corner_radius_bottom_right = 6
	_panel_style.corner_radius_bottom_left = 6
	_panel_style.content_margin_left = 14.0
	_panel_style.content_margin_top = 6.0
	_panel_style.content_margin_right = 14.0
	_panel_style.content_margin_bottom = 6.0
	_panel_style.anti_aliasing = true
	_panel_style.anti_aliasing_size = 1.0
	add_theme_stylebox_override("panel", _panel_style)

	_label = get_node_or_null("PromptText") as Label
	if _label == null:
		_label = Label.new()
		_label.name = "PromptText"
		add_child(_label)
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.add_theme_font_override("font", FONT_BOLD)
	_label.add_theme_font_size_override("font_size", font_size)
	_label.add_theme_color_override("font_outline_color", OUTLINE_COLOR)
	_label.add_theme_constant_override("outline_size", 4)
	_label.add_theme_constant_override("line_spacing", 4)
	_label.text = text

	_apply_accent()
	if not minimum_size_changed.is_connected(_apply_anchor_position):
		minimum_size_changed.connect(_apply_anchor_position)
	recenter()


## Cập nhật đồng thời nội dung và màu nhấn trạng thái, tự căn giữa lại theo anchor_position.
func set_prompt(new_text: String, new_accent: Color = accent_color) -> void:
	_ensure_initialized()
	accent_color = new_accent
	text = new_text


## Đổi màu nhấn theo preset: &"cyan", &"locked", &"ready", &"sealed", &"gold".
func set_state_preset(preset: StringName) -> void:
	match preset:
		&"locked", &"danger", &"red":
			accent_color = ACCENT_LOCKED
		&"ready", &"sealed", &"emerald", &"green":
			accent_color = ACCENT_READY
		&"gold", &"warning", &"amber":
			accent_color = ACCENT_GOLD
		_:
			accent_color = ACCENT_CYAN


## Tính lại kích thước tối thiểu và căn giữa ngang theo anchor_position.
func recenter() -> void:
	if _label == null:
		return
	_label.reset_size()
	reset_size()
	_apply_anchor_position()


func _apply_accent() -> void:
	if _panel_style != null:
		_panel_style.border_color = Color(accent_color.r, accent_color.g, accent_color.b, 0.92)
	if _label != null:
		# Pha màu nhấn với trắng để chữ luôn sáng, tương phản cao trên nền tối.
		var text_tint: Color = accent_color.lerp(Color.WHITE, 0.62)
		text_tint.a = 1.0
		_label.add_theme_color_override("font_color", text_tint)


func _apply_anchor_position() -> void:
	var min_sz: Vector2 = get_combined_minimum_size()
	if min_sz.x > 0.0 and min_sz.y > 0.0:
		size = min_sz
	var effective_sz: Vector2 = size
	position = Vector2(
		anchor_position.x - effective_sz.x * scale.x * 0.5,
		anchor_position.y - effective_sz.y * scale.y
	)
