class_name PauseMenu
extends Control
## Menu tạm dừng dùng chung trong game và các scene kiểm thử (Người C).
## Không tạm dừng SceneTree để tránh làm đứng game đồng đội khi chơi Co-op.

signal resume_requested()
signal retry_requested()
signal return_to_menu_requested()

@onready var btn_resume: Button = $Panel/VBox/BtnResume
@onready var btn_codex: Button = $Panel/VBox/BtnCodex
@onready var btn_settings: Button = $Panel/VBox/BtnSettings
@onready var btn_retry: Button = $Panel/VBox/BtnRetry
@onready var btn_main_menu: Button = $Panel/VBox/BtnMainMenu
@onready var btn_quit: Button = $Panel/VBox/BtnQuit
@onready var lore_codex: LoreCodex = $LoreCodex
@onready var settings_ui: SettingsUI = $SettingsUI


func _ready() -> void:
	btn_resume.pressed.connect(func():
		AudioManager.play_sfx("ui_click")
		close_menu()
		resume_requested.emit()
	)
	btn_codex.pressed.connect(func():
		AudioManager.play_sfx("ui_click")
		if lore_codex:
			lore_codex.open_codex()
	)
	btn_settings.pressed.connect(func():
		AudioManager.play_sfx("ui_click")
		if settings_ui:
			settings_ui.open_settings()
	)
	btn_retry.pressed.connect(func():
		AudioManager.play_sfx("ui_click")
		close_menu()
		retry_requested.emit()
	)
	btn_main_menu.pressed.connect(func():
		AudioManager.play_sfx("ui_click")
		close_menu()
		return_to_menu_requested.emit()
	)
	btn_quit.pressed.connect(func():
		get_tree().quit()
	)
	visible = false


func open_menu() -> void:
	visible = true


func close_menu() -> void:
	if lore_codex and lore_codex.visible:
		lore_codex.close_codex()
	if settings_ui and settings_ui.visible:
		settings_ui.close_settings()
	visible = false


func toggle_menu() -> void:
	if lore_codex and lore_codex.visible:
		lore_codex.close_codex()
		return
	if settings_ui and settings_ui.visible:
		settings_ui.close_settings()
		return
	if visible:
		close_menu()
	else:
		open_menu()
