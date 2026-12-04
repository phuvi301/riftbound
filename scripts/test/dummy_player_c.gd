class_name DummyPlayerC
extends CharacterBody2D
## Nhân vật tạm thời của Người C để kiểm thử độc lập M1.
## Hỗ trợ: WASD di chuyển, phân màu theo Peer, đồng bộ vị trí mạng và nhận lệnh Teleport.

@export var move_speed: float = 240.0
@export var peer_id: int = 1:
	set(val):
		peer_id = val
		_update_peer_visuals()

@onready var visual_rect: ColorRect = $VisualRect
@onready var name_label: Label = $NameLabel

var _sync_timer: float = 0.0
const SYNC_INTERVAL: float = 0.05 # 20 Hz


func _ready() -> void:
	add_to_group("player")
	_update_peer_visuals()


func _physics_process(delta: float) -> void:
	# Chỉ điều khiển nhân vật cục bộ của chính máy này
	if peer_id != NetworkManager.local_peer_id:
		return

	var input_vec: Vector2 = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	velocity = input_vec * move_speed
	move_and_slide()

	# Đồng bộ vị trí qua mạng
	_sync_timer += delta
	if _sync_timer >= SYNC_INTERVAL and NetworkManager.connection_state != NetworkManager.ConnectionState.DISCONNECTED:
		_sync_timer = 0.0
		rpc("_rpc_sync_position", global_position)


@rpc("any_peer", "call_remote", "unreliable")
func _rpc_sync_position(pos: Vector2) -> void:
	global_position = pos


func teleport_to(pos: Vector2) -> void:
	global_position = pos
	velocity = Vector2.ZERO


func _update_peer_visuals() -> void:
	if not is_inside_tree():
		return

	var is_host_peer: bool = (peer_id == 1)
	var peer_color: Color = Color("#00D2FF") if is_host_peer else Color("#FF9F00")

	if visual_rect:
		visual_rect.color = peer_color

	if name_label:
		var role_name: String = "Host (P1)" if is_host_peer else "Client (P%d)" % peer_id
		name_label.text = "%s [ID:%d]" % [role_name, peer_id]
		name_label.modulate = peer_color
