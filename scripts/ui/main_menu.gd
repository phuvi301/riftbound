class_name MainMenu
extends Control
## Menu chính của RIFTBOUND (Người C - Milestone M3).
## Điều hướng giữa: Menu chính, Lobby phòng chờ, Thư viện Codex và Khởi động game.
## Hỗ trợ chế độ nhúng (embedded_mode) trong các scene kiểm thử hoặc chạy độc lập.

signal start_embedded_game()

const DUNGEON_SCENE: String = "res://scenes/levels/riftbound_complete_map.tscn"

@export var embedded_mode: bool = false

@onready var main_container: VBoxContainer = $CenterContainer/MainVBox
@onready var btn_solo: Button = $CenterContainer/MainVBox/BtnSolo
@onready var btn_coop: Button = $CenterContainer/MainVBox/BtnCoop
@onready var btn_codex: Button = $CenterContainer/MainVBox/BtnCodex
@onready var btn_settings: Button = $CenterContainer/MainVBox/BtnSettings
@onready var btn_quit: Button = $CenterContainer/MainVBox/BtnQuit
@onready var lobby_ui: LobbyUI = $LobbyUI
@onready var lore_codex: LoreCodex = $LoreCodex
@onready var settings_ui: SettingsUI = $SettingsUI


func _ready() -> void:
	btn_solo.pressed.connect(_on_btn_solo_pressed)
	btn_coop.pressed.connect(_on_btn_coop_pressed)
	btn_codex.pressed.connect(_on_btn_codex_pressed)
	btn_settings.pressed.connect(_on_btn_settings_pressed)
	btn_quit.pressed.connect(_on_btn_quit_pressed)

	lobby_ui.back_to_menu_requested.connect(_on_back_to_menu)
	NetworkManager.game_start_requested.connect(_on_game_start_requested)
	NetworkManager.join_in_progress_requested.connect(_on_join_in_progress_requested)

	_show_main_menu()
	AudioManager.play_bgm("menu")


func open_menu() -> void:
	visible = true
	_show_main_menu()
	AudioManager.play_bgm("menu")


func _show_main_menu() -> void:
	main_container.visible = true
	lobby_ui.visible = false
	lore_codex.visible = false
	settings_ui.visible = false


func _show_lobby() -> void:
	main_container.visible = false
	lobby_ui.visible = true


func _on_btn_solo_pressed() -> void:
	AudioManager.play_sfx("ui_click")
	# Chơi đơn hoàn toàn ngoại tuyến, không mở cổng ENet
	NetworkManager.start_solo()
	_load_dungeon(DUNGEON_SCENE)


func _on_btn_coop_pressed() -> void:
	AudioManager.play_sfx("ui_click")
	_show_lobby()


func _on_btn_codex_pressed() -> void:
	AudioManager.play_sfx("ui_click")
	lore_codex.open_codex()


func _on_btn_settings_pressed() -> void:
	AudioManager.play_sfx("ui_click")
	settings_ui.open_settings()


func _on_back_to_menu() -> void:
	AudioManager.play_sfx("ui_click")
	_show_main_menu()


func _on_btn_quit_pressed() -> void:
	get_tree().quit()


func _on_game_start_requested() -> void:
	_load_dungeon(DUNGEON_SCENE)


func _on_join_in_progress_requested(scene_path: String) -> void:
	var target: String = scene_path if not scene_path.is_empty() else DUNGEON_SCENE
	if embedded_mode:
		var current_scene: Node = get_tree().current_scene
		if current_scene and (scene_path.is_empty() or current_scene.scene_file_path == scene_path):
			visible = false
			start_embedded_game.emit()
			return
	get_tree().change_scene_to_file(target)


func _load_dungeon(target_scene: String = DUNGEON_SCENE) -> void:
	if embedded_mode:
		visible = false
		start_embedded_game.emit()
		return
	get_tree().change_scene_to_file(target_scene)
