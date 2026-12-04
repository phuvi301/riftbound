extends Node
## Trình quản lý cài đặt người dùng (Người C - Milestone M5).
## Lưu độc lập tại user://settings.json (âm lượng, screenshake, màn hình).

signal settings_changed()

const SAVE_PATH: String = "user://settings.json"

var master_volume: float = 0.85
var bgm_volume: float = 0.70
var sfx_volume: float = 0.85
var screenshake_enabled: bool = true
var fullscreen: bool = false


func _ready() -> void:
	load_settings()
	apply_all()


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
	var target_mode := DisplayServer.WINDOW_MODE_FULLSCREEN if enabled else DisplayServer.WINDOW_MODE_WINDOWED
	if DisplayServer.window_get_mode() != target_mode:
		DisplayServer.window_set_mode(target_mode)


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
			fullscreen = bool(parsed.get("fullscreen", false))
