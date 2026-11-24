class_name MainMenu
extends Control
## Menu chính của RIFTBOUND (Người C - Milestone M2).
## Điều hướng giữa: Menu chính, Lobby phòng chờ, và Khởi động game.

const DUNGEON_SCENE: String = "res://scenes/test/test_m2_c.tscn"

@onready var main_container: VBoxContainer = $CenterContainer/MainVBox
@onready var btn_solo: Button = $CenterContainer/MainVBox/BtnSolo
@onready var btn_coop: Button = $CenterContainer/MainVBox/BtnCoop
@onready var btn_quit: Button = $CenterContainer/MainVBox/BtnQuit
@onready var lobby_ui: LobbyUI = $LobbyUI


func _ready() -> void:
	btn_solo.pressed.connect(_on_btn_solo_pressed)
	btn_coop.pressed.connect(_on_btn_coop_pressed)
	btn_quit.pressed.connect(_on_btn_quit_pressed)

	lobby_ui.back_to_menu_requested.connect(_on_back_to_menu)
	NetworkManager.game_start_requested.connect(_on_game_start_requested)

	# Mặc định mở Menu chính, ẩn Lobby
	_show_main_menu()


func _show_main_menu() -> void:
	main_container.visible = true
	lobby_ui.visible = false


func _show_lobby() -> void:
	main_container.visible = false
	lobby_ui.visible = true


func _on_btn_solo_pressed() -> void:
	# Chế độ đơn: Tự tạo Host nội bộ, set ready và vào thẳng game
	NetworkManager.create_host()
	NetworkManager.set_local_ready(true)
	_load_dungeon()


func _on_btn_coop_pressed() -> void:
	_show_lobby()


func _on_back_to_menu() -> void:
	_show_main_menu()


func _on_btn_quit_pressed() -> void:
	get_tree().quit()


func _on_game_start_requested() -> void:
	_load_dungeon()


func _load_dungeon() -> void:
	get_tree().change_scene_to_file(DUNGEON_SCENE)
