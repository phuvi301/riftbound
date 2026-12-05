extends Node
## Trình quản lý cài đặt người dùng (Người C - Milestone M5).
## Lưu độc lập tại user://settings.json (âm lượng, screenshake, màn hình).

signal settings_changed()

const SAVE_PATH: String = "user://settings.json"
const DEFAULT_WINDOWED_SIZE: Vector2i = Vector2i(1280, 720)

var master_volume: float = 0.85
var bgm_volume: float = 0.70
var sfx_volume: float = 0.85
var screenshake_enabled: bool = true
var fullscreen: bool = true

var _windowed_size: Vector2i = DEFAULT_WINDOWED_SIZE
var _windowed_pos: Vector2i = Vector2i.ZERO
var _has_windowed_rect: bool = false


func _ready() -> void:
	load_settings()
	apply_all()


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var is_f11: bool = event.keycode == KEY_F11 and not event.alt_pressed and not event.ctrl_pressed and not event.shift_pressed
		var is_alt_enter: bool = (event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER) and event.alt_pressed and not event.ctrl_pressed and not event.shift_pressed
		if is_f11 or is_alt_enter:
			toggle_fullscreen()
			get_viewport().set_input_as_handled()


func apply_all() -> void:
	_apply_bus_volume("Master", master_volume)
	_apply_bus_volume("BGM", bgm_volume)
	_apply_bus_volume("SFX", sfx_volume)
	_apply_fullscreen(fullscreen)
	settings_changed.emit()


func set_bus_volume(bus_name: String, linear_val: float) -> void:
	var clamped: float = clampf(linear_val, 0.0, 1.0)
	match bus_name:
		"Master":
			master_volume = clamped
		"BGM":
			bgm_volume = clamped
		"SFX":
			sfx_volume = clamped
	_apply_bus_volume(bus_name, clamped)
	settings_changed.emit()


func set_screenshake(enabled: bool) -> void:
	screenshake_enabled = enabled
	settings_changed.emit()


func set_fullscreen(enabled: bool) -> void:
	fullscreen = enabled
	_apply_fullscreen(enabled)
	settings_changed.emit()


func toggle_fullscreen() -> void:
	set_fullscreen(not fullscreen)
	save_settings()


func _apply_bus_volume(bus_name: String, linear_val: float) -> void:
	var idx: int = AudioServer.get_bus_index(bus_name)
	if idx == -1:
		return
	AudioServer.set_bus_mute(idx, linear_val <= 0.001)
	if linear_val > 0.001:
		AudioServer.set_bus_volume_db(idx, linear_to_db(linear_val))


func _apply_fullscreen(enabled: bool) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var current_mode := DisplayServer.window_get_mode()
	if enabled:
		if current_mode == DisplayServer.WINDOW_MODE_WINDOWED:
			_windowed_size = DisplayServer.window_get_size()
			_windowed_pos = DisplayServer.window_get_position()
			_has_windowed_rect = true
		if current_mode != DisplayServer.WINDOW_MODE_FULLSCREEN and current_mode != DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	else:
		if current_mode != DisplayServer.WINDOW_MODE_WINDOWED:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			var target_size: Vector2i = _windowed_size if _has_windowed_rect else DEFAULT_WINDOWED_SIZE
			DisplayServer.window_set_size(target_size)
			if _has_windowed_rect:
				DisplayServer.window_set_position(_windowed_pos)
			else:
				var screen_idx: int = DisplayServer.window_get_current_screen()
				var screen_pos: Vector2i = DisplayServer.screen_get_position(screen_idx)
				var screen_size: Vector2i = DisplayServer.screen_get_size(screen_idx)
				DisplayServer.window_set_position(screen_pos + (screen_size - target_size) / 2)


func save_settings() -> void:
	var data: Dictionary = {
		"master_volume": master_volume,
		"bgm_volume": bgm_volume,
		"sfx_volume": sfx_volume,
		"screenshake_enabled": screenshake_enabled,
		"fullscreen": fullscreen
	}
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(data, "\t"))
		file.close()


func load_settings() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file:
		var text: String = file.get_as_text()
		file.close()
		var parsed = JSON.parse_string(text)
		if parsed is Dictionary:
			master_volume = clampf(float(parsed.get("master_volume", 0.85)), 0.0, 1.0)
			bgm_volume = clampf(float(parsed.get("bgm_volume", 0.70)), 0.0, 1.0)
			sfx_volume = clampf(float(parsed.get("sfx_volume", 0.85)), 0.0, 1.0)
			screenshake_enabled = bool(parsed.get("screenshake_enabled", true))
			fullscreen = bool(parsed.get("fullscreen", true))
