class_name MainMenu
extends Control
## Menu chính của RIFTBOUND (Người C - Milestone M3).
## Điều hướng giữa: Menu chính, Lobby phòng chờ, Thư viện Codex và Khởi động game.

const DUNGEON_SCENE: String = "res://scenes/test/test_m3_c.tscn"

@onready var main_container: VBoxContainer = $CenterContainer/MainVBox
@onready var btn_solo: Button = $CenterContainer/MainVBox/BtnSolo
@onready var btn_coop: Button = $CenterContainer/MainVBox/BtnCoop
@onready var btn_codex: Button = $CenterContainer/MainVBox/BtnCodex
@onready var btn_quit: Button = $CenterContainer/MainVBox/BtnQuit
@onready var lobby_ui: LobbyUI = $LobbyUI
@onready var lore_codex: LoreCodex = $LoreCodex


func _ready() -> void:
	btn_solo.pressed.connect(_on_btn_solo_pressed)
	btn_coop.pressed.connect(_on_btn_coop_pressed)
	btn_codex.pressed.connect(_on_btn_codex_pressed)
	btn_quit.pressed.connect(_on_btn_quit_pressed)

	lobby_ui.back_to_menu_requested.connect(_on_back_to_menu)
	NetworkManager.game_start_requested.connect(_on_game_start_requested)

	_show_main_menu()


func _show_main_menu() -> void:
	main_container.visible = true
	lobby_ui.visible = false
	lore_codex.visible = false


func _show_lobby() -> void:
	main_container.visible = false
	lobby_ui.visible = true


func _on_btn_solo_pressed() -> void:
	NetworkManager.create_host()
	NetworkManager.set_local_ready(true)
	_load_dungeon()


func _on_btn_coop_pressed() -> void:
	_show_lobby()


func _on_btn_codex_pressed() -> void:
	lore_codex.open_codex()


func _on_back_to_menu() -> void:
	_show_main_menu()


func _on_btn_quit_pressed() -> void:
	get_tree().quit()


func _on_game_start_requested() -> void:
	_load_dungeon()


func _load_dungeon() -> void:
	get_tree().change_scene_to_file(DUNGEON_SCENE)
