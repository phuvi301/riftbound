class_name LobbyUI
extends Control
## Giao diện phòng chờ Co-op (Người C - Milestone M2).
## Quản lý: Host/Join, Hiển thị Slot người chơi, Cơ chế Ready Check, và Bắt đầu trận.

signal back_to_menu_requested()

@onready var btn_host: Button = $Panel/VBox/HBoxConnect/BtnHost
@onready var edit_ip: LineEdit = $Panel/VBox/HBoxConnect/EditIP
@onready var btn_join: Button = $Panel/VBox/HBoxConnect/BtnJoin
@onready var btn_disconnect: Button = $Panel/VBox/HBoxConnect/BtnDisconnect

@onready var slot_p1: Panel = $Panel/VBox/HBoxSlots/SlotP1
@onready var slot_p1_name: Label = $Panel/VBox/HBoxSlots/SlotP1/VBox/LblName
@onready var slot_p1_status: Label = $Panel/VBox/HBoxSlots/SlotP1/VBox/LblStatus
@onready var slot_p1_ping: Label = $Panel/VBox/HBoxSlots/SlotP1/VBox/LblPing

@onready var slot_p2: Panel = $Panel/VBox/HBoxSlots/SlotP2
@onready var slot_p2_name: Label = $Panel/VBox/HBoxSlots/SlotP2/VBox/LblName
@onready var slot_p2_status: Label = $Panel/VBox/HBoxSlots/SlotP2/VBox/LblStatus
@onready var slot_p2_ping: Label = $Panel/VBox/HBoxSlots/SlotP2/VBox/LblPing

@onready var btn_ready: Button = $Panel/VBox/HBoxActions/BtnReady
@onready var btn_start_game: Button = $Panel/VBox/HBoxActions/BtnStartGame
@onready var btn_back: Button = $Panel/VBox/HBoxActions/BtnBack
@onready var log_label: Label = $Panel/VBox/LblLog

var _is_local_ready: bool = false


func _ready() -> void:
	btn_host.pressed.connect(_on_btn_host_pressed)
	btn_join.pressed.connect(_on_btn_join_pressed)
	btn_disconnect.pressed.connect(_on_btn_disconnect_pressed)
	btn_ready.pressed.connect(_on_btn_ready_pressed)
	btn_start_game.pressed.connect(_on_btn_start_game_pressed)
	btn_back.pressed.connect(_on_btn_back_pressed)

	NetworkManager.connection_state_changed.connect(_on_connection_state_changed)
	NetworkManager.peer_list_updated.connect(_on_peer_list_updated)
	NetworkManager.error_occurred.connect(_on_network_error)

	_update_slots_ui()


func _update_slots_ui() -> void:
	var peers: Dictionary = NetworkManager.peers

	# Slot P1 (Host)
	if peers.has(1):
		var p1: Dictionary = peers[1]
		var ready_p1: bool = p1.get("ready", false)
		slot_p1_name.text = "Người chơi 1 (Host - Cyan)"
		slot_p1_status.text = "TRẠNG THÁI: %s" % ("ĐÃ SẴN SÀNG" if ready_p1 else "CHƯA SẴN SÀNG")
		slot_p1_status.modulate = Color("#00E676") if ready_p1 else Color("#FF9F00")
		slot_p1_ping.text = "Ping: %.1f ms" % p1.get("ping", 0.0)
	else:
		slot_p1_name.text = "Slot 1 (Trống)"
		slot_p1_status.text = "Chờ tạo phòng..."
		slot_p1_status.modulate = Color("#757575")
		slot_p1_ping.text = ""

	# Slot P2 (Client)
	var client_id: int = -1
	for id in peers.keys():
		if id != 1:
			client_id = id
			break

	if client_id != -1:
		var p2: Dictionary = peers[client_id]
		var ready_p2: bool = p2.get("ready", false)
		slot_p2_name.text = "Người chơi 2 (Client - Amber)"
		slot_p2_status.text = "TRẠNG THÁI: %s" % ("ĐÃ SẴN SÀNG" if ready_p2 else "CHƯA SẴN SÀNG")
		slot_p2_status.modulate = Color("#00E676") if ready_p2 else Color("#FF9F00")
		slot_p2_ping.text = "Ping: %.1f ms | Ổn định: %.1f" % [p2.get("ping", 0.0), p2.get("stability_score", 0.0)]
	else:
		slot_p2_name.text = "Slot 2 (Trống)"
		slot_p2_status.text = "Chờ người chơi tham gia..."
		slot_p2_status.modulate = Color("#757575")
		slot_p2_ping.text = ""

	# Nút Bắt đầu chỉ bật khi là Host VÀ tất cả đã Ready
	var can_start: bool = NetworkManager.is_host and NetworkManager.are_all_players_ready()
	btn_start_game.disabled = not can_start

	# Cập nhật nút Ready của bản thân
	btn_ready.text = "HỦY SẴN SÀNG" if _is_local_ready else "SẴN SÀNG"
	btn_ready.modulate = Color("#FF5252") if _is_local_ready else Color("#00E676")


func _on_btn_host_pressed() -> void:
	log_label.text = "Đang tạo phòng Host..."
	if NetworkManager.create_host():
		log_label.text = "Đã mở phòng Host trên cổng %d. Chờ người chơi 2 tham gia..." % NetworkManager.DEFAULT_PORT


func _on_btn_join_pressed() -> void:
	var ip_target: String = edit_ip.text.strip_edges()
	if ip_target.is_empty():
		ip_target = "127.0.0.1"
	log_label.text = "Đang kết nối tới %s..." % ip_target
	NetworkManager.join_game(ip_target)


func _on_btn_disconnect_pressed() -> void:
	NetworkManager.disconnect_game()
	_is_local_ready = false
	log_label.text = "Đã rời phòng."
	_update_slots_ui()


func _on_btn_ready_pressed() -> void:
	if NetworkManager.connection_state == NetworkManager.ConnectionState.DISCONNECTED:
		log_label.text = "Hãy tạo hoặc tham gia phòng trước khi bấm Sẵn sàng."
		return

	_is_local_ready = not _is_local_ready
	NetworkManager.set_local_ready(_is_local_ready)
	_update_slots_ui()


func _on_btn_start_game_pressed() -> void:
	if not NetworkManager.is_host:
		return
	if not NetworkManager.are_all_players_ready():
		log_label.text = "Tất cả người chơi phải bấm Sẵn sàng trước khi bắt đầu!"
		return

	log_label.text = "Khởi hành chuyến thám hiểm..."
	NetworkManager.request_start_game()


func _on_btn_back_pressed() -> void:
	NetworkManager.disconnect_game()
	back_to_menu_requested.emit()


func _on_connection_state_changed(_state: int) -> void:
	_update_slots_ui()


func _on_peer_list_updated(_peers: Dictionary) -> void:
	_update_slots_ui()


func _on_network_error(msg: String) -> void:
	log_label.text = "[LỖI MẠNG] %s" % msg
