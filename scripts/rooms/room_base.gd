class_name RoomBase
extends Node2D
## Lớp nền tảng của một phòng trong Dungeon (Người C).
## Quản lý trạng thái, cửa, vùng vào phòng, và cơ chế dịch chuyển Combat.

enum RoomState {
	UNVISITED,
	ENTERED,
	COMBAT,
	CLEARED
}

enum RoomType {
	SPAWN,
	COMBAT,
	ELITE,
	REWARD,
	SHOP,
	BOSS
}

signal player_entered(player: Node2D, room: RoomBase)
signal room_state_changed(old_state: int, new_state: int)
signal door_traversed(direction: int, player: Node2D)
signal encounter_requested(room: RoomBase)

@export var room_id: StringName = &"room_1"
@export var room_type: RoomType = RoomType.COMBAT
@export var grid_pos: Vector2i = Vector2i.ZERO
@export var current_state: RoomState = RoomState.UNVISITED:
	set(val):
		if current_state != val:
			var old: RoomState = current_state
			current_state = val
			_on_state_changed(old, val)

@onready var doors_container: Node2D = $Doors
@onready var player_spawn: Marker2D = $SpawnPoints/PlayerSpawn
@onready var enemy_spawns: Node2D = $SpawnPoints/EnemySpawns
@onready var reward_spawns: Node2D = $SpawnPoints/RewardSpawns
@onready var room_area: Area2D = $RoomArea
@onready var state_label: Label = $DebugUI/StateLabel
@onready var floor_rect: ColorRect = $Floor
@onready var decorations: Node2D = get_node_or_null("Decorations")


func _ready() -> void:
	if room_area:
		room_area.body_entered.connect(_on_room_area_body_entered)

	# Kết nối signal từ toàn bộ cửa con trong phòng
	for child in doors_container.get_children():
		if child is Door:
			child.door_traversed.connect(_on_door_traversed)

	_update_ui()


func configure_doors(connected_dirs: Array) -> void:
	for child in doors_container.get_children():
		if child is Door:
			child.set_connected(child.direction in connected_dirs)


func get_door(dir: int) -> Door:
	for child in doors_container.get_children():
		if child is Door and child.direction == dir:
			return child
	return null


func apply_floor_theme(floor_num: int) -> void:
	if not floor_rect:
		return
	var accent := Color(0.0, 0.72, 0.95, 0.7)
	match floor_num:
		1:
			# Tầng 1: Xanh thép công nghiệp (Access Zone)
			floor_rect.color = Color(0.08, 0.10, 0.14, 1.0)
			accent = Color(0.0, 0.72, 0.95, 0.7)
		2:
			# Tầng 2: Xanh lục phòng thí nghiệm (Research Sector)
			floor_rect.color = Color(0.06, 0.12, 0.11, 1.0)
			accent = Color(1.0, 0.65, 0.1, 0.75)
		3:
			# Tầng 3: Tím đỏ khu lõi (Core Reactor)
			floor_rect.color = Color(0.13, 0.06, 0.12, 1.0)
			accent = Color(0.95, 0.2, 0.45, 0.85)
	if decorations:
		for child in decorations.get_children():
			if child is ColorRect:
				child.color = accent
			elif child is ReferenceRect:
				child.border_color = Color(accent.r, accent.g, accent.b, 0.45)


# ==============================================================================
# QUẢN LÝ TRẠNG THÁI & TÍN HIỆU
# ==============================================================================

func _on_state_changed(old_state: RoomState, new_state: RoomState) -> void:
	_update_ui()
	room_state_changed.emit(old_state, new_state)

	match new_state:
		RoomState.COMBAT:
			lock_all_doors()
		RoomState.CLEARED:
			unlock_all_doors()


func _update_ui() -> void:
	if state_label:
		state_label.text = "Phòng: %s | Loại: %s | Trạng thái: %s" % [
			room_id,
			RoomType.keys()[room_type],
			RoomState.keys()[current_state]
		]


# ==============================================================================
# ĐẦU NỐI VỚI B (ENCOUNTER) & A (REWARD)
# ==============================================================================

## B gọi hàm này khi đợt quái bắt đầu
func on_encounter_started() -> void:
	current_state = RoomState.COMBAT

	# KHI HOST KÍCH HOẠT COMBAT: Dịch chuyển toàn bộ người chơi về phòng này
	if NetworkManager.is_host:
		var target_pos: Vector2 = player_spawn.global_position if player_spawn else global_position
		NetworkManager.trigger_combat_teleport(room_id, target_pos)


## B gọi hàm này khi toàn bộ quái hoặc Boss chết
func on_encounter_cleared() -> void:
	current_state = RoomState.CLEARED


## Áp dụng trạng thái đồng bộ từ Host (chỉ cập nhật hiển thị & cửa, không phát combat teleport lại)
func apply_synced_state(new_state: int) -> void:
	current_state = new_state as RoomState


func lock_all_doors() -> void:
	for child in doors_container.get_children():
		if child is Door:
			child.lock()


func unlock_all_doors() -> void:
	for child in doors_container.get_children():
		if child is Door:
			child.unlock()


# ==============================================================================
# SỰ KIỆN NỘI BỘ
# ==============================================================================

func _on_room_area_body_entered(body: Node2D) -> void:
	if not NetworkManager.is_host:
		return
	if body.is_in_group("player") or body is CharacterBody2D:
		if current_state == RoomState.UNVISITED:
			current_state = RoomState.ENTERED
			player_entered.emit(body, self)

			# Tự động kích hoạt combat nếu là phòng Combat/Boss
			if room_type in [RoomType.COMBAT, RoomType.ELITE, RoomType.BOSS]:
				encounter_requested.emit(self)


func _on_door_traversed(dir: int, player: Node2D) -> void:
	if current_state == RoomState.COMBAT:
		return # Không cho qua cửa khi đang đánh nhau
	door_traversed.emit(dir, player)


# ==============================================================================
# NÚT DEBUG GIẢ LẬP ĐỂ TEST ĐỘC LẬP M1
# ==============================================================================

func simulate_start_combat() -> void:
	on_encounter_started()


func simulate_clear_combat() -> void:
	on_encounter_cleared()
