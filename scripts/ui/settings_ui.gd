class_name SettingsUI
extends Control
## Giao diện Cài đặt (Người C - Milestone M5).
## Điều chỉnh âm lượng (Master, BGM, SFX), Rung màn hình, Toàn màn hình và hiển thị phím điều khiển.

signal closed()

@onready var slider_master: HSlider = $Panel/VBox/RowMaster/Slider
@onready var lbl_master_val: Label = $Panel/VBox/RowMaster/LblVal
@onready var slider_bgm: HSlider = $Panel/VBox/RowBGM/Slider
@onready var lbl_bgm_val: Label = $Panel/VBox/RowBGM/LblVal
@onready var slider_sfx: HSlider = $Panel/VBox/RowSFX/Slider
@onready var lbl_sfx_val: Label = $Panel/VBox/RowSFX/LblVal
@onready var chk_screenshake: CheckBox = $Panel/VBox/ChkScreenshake
@onready var chk_fullscreen: CheckBox = $Panel/VBox/ChkFullscreen
@onready var btn_close: Button = $Panel/VBox/BtnClose


func _ready() -> void:
	slider_master.value_changed.connect(func(val: float):
		SettingsManager.set_bus_volume("Master", val)
		lbl_master_val.text = "%d%%" % int(round(val * 100.0))
	)
	slider_bgm.value_changed.connect(func(val: float):
		SettingsManager.set_bus_volume("BGM", val)
		lbl_bgm_val.text = "%d%%" % int(round(val * 100.0))
	)
	slider_sfx.value_changed.connect(func(val: float):
		SettingsManager.set_bus_volume("SFX", val)
		lbl_sfx_val.text = "%d%%" % int(round(val * 100.0))
	)
	chk_screenshake.toggled.connect(func(pressed: bool):
		SettingsManager.set_screenshake(pressed)
	)
	chk_fullscreen.toggled.connect(func(pressed: bool):
		SettingsManager.set_fullscreen(pressed)
	)
	SettingsManager.settings_changed.connect(_on_settings_changed)
	btn_close.pressed.connect(close_settings)
	visible = false


func _on_settings_changed() -> void:
	if chk_fullscreen:
		chk_fullscreen.set_pressed_no_signal(SettingsManager.fullscreen)


func open_settings() -> void:
	slider_master.set_value_no_signal(SettingsManager.master_volume)
	lbl_master_val.text = "%d%%" % int(round(SettingsManager.master_volume * 100.0))
	slider_bgm.set_value_no_signal(SettingsManager.bgm_volume)
	lbl_bgm_val.text = "%d%%" % int(round(SettingsManager.bgm_volume * 100.0))
	slider_sfx.set_value_no_signal(SettingsManager.sfx_volume)
	lbl_sfx_val.text = "%d%%" % int(round(SettingsManager.sfx_volume * 100.0))
	chk_screenshake.set_pressed_no_signal(SettingsManager.screenshake_enabled)
	chk_fullscreen.set_pressed_no_signal(SettingsManager.fullscreen)
	visible = true


func close_settings() -> void:
	AudioManager.play_sfx("ui_click")
	SettingsManager.save_settings()
	visible = false
	closed.emit()
