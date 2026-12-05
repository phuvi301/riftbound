class_name DataLogTerminal
extends Node2D
## Trạm ghi nhận dữ liệu nhật ký cốt truyện (Người C - Milestone M2).
## Cho phép người chơi tương tác đọc Lore mà không làm gián đoạn phiên chơi co-op.

signal log_triggered(log_id: String, title: String, content: String)

@export var log_id: String = "log_01"
@export var log_title: String = "NHẬT KÝ SỰ CỐ #01: RIFT MỞ RỘNG"
@export_multiline var log_content: String = "Trạm Asterion ghi nhận dị thường không-thời gian tại Khu Lõi Phản Ứng.\n\nNăng lượng từ vết nứt Rift tăng đột biến 400% chỉ trong 12 phút. Toàn bộ nỗ lực ổn định buồng từ trường đều thất bại.\n\nCảnh báo: Bức xạ Rift bắt đầu lan sang mạng điều khiển trung tâm!"

@onready var trigger_area: Area2D = $TriggerArea
@onready var lbl_prompt: WorldPrompt = $LblPrompt
@onready var terminal_sprite: Sprite2D = $TerminalSprite

var _player_nearby: Node2D = null


func _ready() -> void:
	trigger_area.body_entered.connect(_on_body_entered)
	trigger_area.body_exited.connect(_on_body_exited)
	lbl_prompt.visible = false


func _unhandled_input(event: InputEvent) -> void:
	if _player_nearby == null:
		return

	if event.is_action_pressed("interact") or (event is InputEventKey and event.pressed and event.keycode == KEY_E):
		# Chỉ mở cho máy cục bộ của người chơi đang đứng gần
		if _player_nearby.get("peer_id") == NetworkManager.local_peer_id:
			AudioManager.play_sfx("datalog_open")
			LoreManager.unlock_log(log_id)
			var data: Dictionary = LoreManager.get_log_data(log_id)
			var final_title: String = data.get("title", log_title)
			var final_content: String = data.get("content", log_content)
			if final_content.is_empty():
				final_title = log_title
				final_content = log_content
			log_triggered.emit(log_id, final_title, final_content)


func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player") or body is CharacterBody2D:
		if body.get("peer_id") == NetworkManager.local_peer_id:
			_player_nearby = body
			lbl_prompt.visible = true


func _on_body_exited(body: Node2D) -> void:
	if body == _player_nearby:
		_player_nearby = null
		lbl_prompt.visible = false
