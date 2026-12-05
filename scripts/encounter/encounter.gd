class_name Encounter
extends Node
## Điều phối các đợt quái trong một phòng. Không có hình ảnh: phòng (C hoặc prefab của B) chứa node này.
##
## Luồng: start() -> lock_requested -> spawn đợt 1 -> hết quái thì spawn đợt kế -> hết đợt cuối thì
## unlock_requested rồi encounter_cleared(result) (chỉ phát đúng một lần).
##
## Co-op (host-authoritative): chỉ host chạy Encounter. Client gọi start() sẽ bị bỏ qua.

signal wave_started(index: int, total: int)
signal wave_cleared(index: int)
## C nối với cửa: khóa khi bắt đầu, mở khi dọn xong.
signal lock_requested
signal unlock_requested
## A dùng `result` để trao thưởng. Keys: room_type, waves, enemies_spawned, enemies_killed,
## had_elite, had_boss, duration.
signal encounter_cleared(result: Dictionary)

enum State { IDLE, RUNNING, CLEARED }

@export var waves: Array[WaveData] = []
## Loại phòng, đưa vào result (vd. &"combat", &"elite", &"boss").
@export var room_type: StringName = &"combat"
## Node chứa các Marker2D điểm spawn.
@export var spawn_points: NodePath
## Điểm spawn ưu tiên cho Boss (tùy chọn; mặc định ưu tiên RiftDevice rồi tới tâm phòng).
@export var boss_spawn_point: NodePath
## Node nhận quái vừa spawn (mặc định: node cha của Encounter).
@export var spawn_parent: NodePath
## Node chứa các Marker2D vị trí rơi thưởng sau khi dọn phòng (tùy chọn, vd. RoomBase/SpawnPoints/RewardSpawns).
@export var reward_spawns: NodePath
## Điểm spawn phải cách mọi người chơi ít nhất chừng này pixel (nếu không có điểm nào đủ xa thì chọn điểm xa nhất).
@export var min_spawn_distance: float = 150.0
## Nghỉ giữa hai đợt (giây).
@export var wave_delay: float = 1.0
@export var auto_start: bool = false
@export var auto_start_delay: float = 0.5
## Group chứa người chơi. Nếu rỗng thì tìm group "player" rồi CharacterBody2D thuộc layer Player (2).
@export var player_group: StringName = &"players"
## Tầng hiện tại để EnemyScaler tính hệ số (<= 0 sẽ tự lấy từ NetworkManager.cached_game_snapshot).
@export var floor_level: int = 0
## Tự động rơi vật phẩm thưởng (HP Cell / Shield Cell / Scrap Cache của A) khi dọn xong phòng.
@export var drop_rewards_on_clear: bool = true
## Tự động rơi Scrap tại vị trí quái chết (host-authoritative).
@export var drop_scrap_on_kill: bool = true
@export var pickup_scene: PackedScene = preload("res://scenes/items/pickup.tscn")

const LAYER_PLAYER := 2

var state: State = State.IDLE
var wave_index: int = -1

var _alive: Dictionary = {}     # instance_id -> enemy đang sống thuộc đợt hiện tại
var _wave_active: bool = false  # đang trong đợt (cho phép kiểm tra "hết quái")
var _spawned: int = 0
var _killed: int = 0
var _had_elite: bool = false
var _had_boss: bool = false
var _started_msec: int = 0
var _spawn_seq: int = 0
var _pickup_seq: int = 0
var _rewards_spawned: bool = false
var _players: Array = []


func _ready() -> void:
	if auto_start:
		await get_tree().create_timer(auto_start_delay).timeout
		start()


## Bắt đầu encounter. Gọi lại khi đang chạy hoặc đã xong thì bị bỏ qua (dùng reset() để chạy lại).
func start() -> void:
	if not _is_authority():
		return
	if state != State.IDLE:
		return
	if waves.is_empty():
		push_warning("Encounter '%s' không có đợt nào, bỏ qua." % name)
		return
	state = State.RUNNING
	wave_index = -1
	_spawned = 0
	_killed = 0
	_had_elite = false
	_had_boss = false
	_spawn_seq = 0
	_pickup_seq = 0
	_rewards_spawned = false
	_started_msec = Time.get_ticks_msec()
	lock_requested.emit()
	if _is_online_host():
		rpc("_rpc_sync_encounter_started")
	_next_wave()


## Đưa về IDLE để chạy lại (không xóa quái đang sống). Chỉ dùng khi không chạy.
func reset() -> void:
	if not _is_authority():
		return
	if state == State.RUNNING:
		push_warning("Encounter '%s' đang chạy, không reset được." % name)
		return
	state = State.IDLE
	wave_index = -1
	_alive.clear()
	_wave_active = false
	_spawn_seq = 0
	_pickup_seq = 0
	_rewards_spawned = false
	if _is_online_host():
		rpc("_rpc_sync_encounter_reset")


func is_running() -> bool:
	return state == State.RUNNING


func alive_count() -> int:
	return _alive.size()


# ---------------------------------------------------------------- Đợt

func _next_wave() -> void:
	if state != State.RUNNING:
		return
	wave_index += 1
	if wave_index >= waves.size():
		_finish()
		return
	var wave := waves[wave_index]
	var delay := (wave_delay if wave_index > 0 else 0.0) + (wave.delay_before if wave != null else 0.0)
	if delay > 0.0:
		await get_tree().create_timer(delay).timeout
		if state != State.RUNNING or not is_inside_tree():
			return
	_spawn_wave(wave)


func _spawn_wave(wave: WaveData) -> void:
	_players = _find_players()
	_wave_active = false
	if wave != null:
		for entry in wave.entries:
			if entry == null or entry.scene == null:
				push_warning("Encounter '%s': đợt %d có dòng rỗng, bỏ qua." % [name, wave_index])
				continue
			for i in entry.count:
				_spawn_one(entry)
	_wave_active = true
	wave_started.emit(wave_index, waves.size())
	if _is_online_host():
		rpc("_rpc_sync_wave_started", wave_index, waves.size())
	# Đợt rỗng (hoặc quái chết ngay) thì coi như đã xong, tránh kẹt.
	if _alive.is_empty():
		_on_wave_cleared()


func _spawn_one(entry: WaveEntry) -> void:
	_spawn_seq += 1
	var node_name := "Enemy_%d_%d" % [wave_index, _spawn_seq]
	var spawn_pos := _pick_spawn_position()
	var floor_num := _get_floor_level()
	var player_count := _get_player_count()
	var enemy := _instantiate_enemy(entry.scene, node_name, spawn_pos, entry.elite, floor_num, player_count)
	if enemy == null:
		return
	if enemy is GuardianBoss or enemy.is_in_group("bosses"):
		spawn_pos = _get_boss_spawn_position()
		enemy.global_position = spawn_pos
	var scene_path := entry.scene.resource_path
	if _is_online_host() and not scene_path.is_empty():
		rpc("_rpc_spawn_enemy", scene_path, node_name, spawn_pos, entry.elite, floor_num, player_count)
	var id := enemy.get_instance_id()
	_alive[id] = enemy
	_spawned += 1
	if enemy is EliteEnemy or enemy.is_in_group("elites") or ("is_elite" in enemy and enemy.get("is_elite")):
		_had_elite = true
	if enemy.is_in_group("bosses"):
		_had_boss = true
	if enemy.has_signal("died"):
		enemy.connect("died", _on_enemy_died.bind(id))
	# Phòng hờ quái bị xóa mà không phát died (vd. dọn phòng): vẫn không làm kẹt đợt.
	enemy.tree_exited.connect(_on_enemy_gone.bind(id))


func _instantiate_enemy(scene: PackedScene, node_name: String, spawn_pos: Vector2, is_elite_flag: bool, floor_num: int, player_count: int) -> Node2D:
	var enemy := scene.instantiate() as Node2D
	if enemy == null:
		push_warning("Encounter '%s': scene không phải Node2D." % name)
		return null
	# Đặt tên cố định trước add_child để NodePath khớp giữa Host và mọi Client cho RPC của BaseEnemy.
	enemy.name = node_name
	if is_elite_flag and "is_elite" in enemy:
		enemy.set("is_elite", true)   # phải đặt trước add_child để _ready áp hệ số Elite
	var parent := _get_spawn_parent()
	parent.add_child(enemy)
	enemy.global_position = spawn_pos
	if enemy is BaseEnemy:
		var base_enemy := enemy as BaseEnemy
		EnemyScaler.apply_scaling(base_enemy, floor_num, player_count)
		base_enemy.sync_hp_cache()
	return enemy


func _on_enemy_died(enemy: Variant, id: int) -> void:
	if drop_scrap_on_kill and _is_authority() and enemy is Node2D and is_instance_valid(enemy):
		var enemy_node := enemy as Node2D
		var scrap_val: float = 5.0
		if enemy_node.is_in_group("bosses"):
			scrap_val = 20.0
		elif enemy_node is EliteEnemy or enemy_node.is_in_group("elites") or ("is_elite" in enemy_node and enemy_node.get("is_elite")):
			scrap_val = 12.0
		_spawn_pickup.call_deferred(Pickup.PickupKind.SCRAP, scrap_val, enemy_node.global_position)
	_remove_enemy(id, true)


func _on_enemy_gone(id: int) -> void:
	_remove_enemy(id, false)


func _remove_enemy(id: int, killed: bool) -> void:
	if not _alive.has(id):
		return   # died rồi tree_exited: chỉ tính một lần
	_alive.erase(id)
	if killed:
		_killed += 1
	if _wave_active and state == State.RUNNING and _alive.is_empty():
		_on_wave_cleared()


func _on_wave_cleared() -> void:
	if not _wave_active:
		return
	_wave_active = false
	wave_cleared.emit(wave_index)
	if _is_online_host():
		rpc("_rpc_sync_wave_cleared", wave_index)
	_next_wave.call_deferred()


func _finish() -> void:
	if not _is_authority() or state == State.CLEARED:
		return   # không phát encounter_cleared hai lần
	state = State.CLEARED
	var result := {
		"room_type": room_type,
		"waves": waves.size(),
		"enemies_spawned": _spawned,
		"enemies_killed": _killed,
		"had_elite": _had_elite,
		"had_boss": _had_boss,
		"duration": float(Time.get_ticks_msec() - _started_msec) / 1000.0,
	}
	unlock_requested.emit()
	encounter_cleared.emit(result)
	if drop_rewards_on_clear:
		spawn_reward_pickups.call_deferred(result)
	if _is_online_host():
		rpc("_rpc_sync_encounter_cleared", result)


## Rơi vật phẩm thưởng của A (HP Cell / Shield Cell / Scrap Cache) khi dọn phòng.
## Host-authoritative và tự chống gọi trùng (CombatRoom / test_m3_c có thể truyền `positions` tùy chọn).
func spawn_reward_pickups(result: Dictionary, positions: Array[Vector2] = []) -> Array[Pickup]:
	var spawned: Array[Pickup] = []
	if not _is_authority() or _rewards_spawned or pickup_scene == null:
		return spawned
	_rewards_spawned = true

	var bundle: Array[Dictionary] = []
	var r_type: StringName = result.get("room_type", room_type)
	if r_type == &"boss" or bool(result.get("had_boss", false)):
		bundle = [
			{"kind": Pickup.PickupKind.SCRAP_CACHE, "value": 40.0},
			{"kind": Pickup.PickupKind.SCRAP_CACHE, "value": 40.0},
			{"kind": Pickup.PickupKind.HP_CELL, "value": 35.0},
			{"kind": Pickup.PickupKind.SHIELD_CELL, "value": 10.0},
		]
	elif r_type == &"elite" or bool(result.get("had_elite", false)):
		bundle = [
			{"kind": Pickup.PickupKind.SCRAP_CACHE, "value": 30.0},
			{"kind": Pickup.PickupKind.HP_CELL, "value": 25.0},
			{"kind": Pickup.PickupKind.SHIELD_CELL, "value": 10.0},
		]
	else:
		bundle = [
			{"kind": Pickup.PickupKind.SCRAP_CACHE, "value": 20.0},
			{"kind": Pickup.PickupKind.HP_CELL, "value": 25.0},
		]

	var drop_points := _resolve_reward_positions(bundle.size(), positions)
	for i in bundle.size():
		var item := bundle[i]
		var p := _spawn_pickup(int(item["kind"]), float(item["value"]), drop_points[i])
		if p != null:
			spawned.append(p)
	return spawned


func _resolve_reward_positions(count: int, explicit_positions: Array[Vector2]) -> Array[Vector2]:
	var out: Array[Vector2] = []
	if not explicit_positions.is_empty():
		for i in count:
			var base_pos := explicit_positions[i % explicit_positions.size()]
			if i >= explicit_positions.size():
				var angle := TAU * float(i) / float(maxi(count, 1))
				base_pos += Vector2.RIGHT.rotated(angle) * 24.0
			out.append(base_pos)
		return out

	var markers := _get_markers_from(reward_spawns)
	if not markers.is_empty():
		for i in count:
			var base_pos := markers[i % markers.size()].global_position
			if i >= markers.size():
				var angle := TAU * float(i) / float(maxi(count, 1))
				base_pos += Vector2.RIGHT.rotated(angle) * 24.0
			out.append(base_pos)
		return out

	var parent := _get_spawn_parent()
	var center := (parent as Node2D).global_position if parent is Node2D else Vector2.ZERO
	for i in count:
		var angle := TAU * float(i) / float(maxi(count, 1))
		out.append(center + Vector2.RIGHT.rotated(angle) * 28.0)
	return out


func _spawn_pickup(kind: int, value: float, pos: Vector2) -> Pickup:
	if pickup_scene == null or not is_inside_tree():
		return null
	_pickup_seq += 1
	var node_name := "Pickup_%s_%d" % [name, _pickup_seq]
	var pickup := _instantiate_pickup(kind, value, pos, node_name)
	if pickup != null and _is_online_host():
		rpc("_rpc_spawn_pickup", kind, value, pos, node_name)
	return pickup


func _instantiate_pickup(kind: int, value: float, pos: Vector2, node_name: String) -> Pickup:
	var parent := _get_spawn_parent()
	if parent == null or parent.has_node(NodePath(node_name)):
		return null
	var pickup := pickup_scene.instantiate() as Pickup
	if pickup == null:
		return null
	pickup.name = node_name
	pickup.kind = kind as Pickup.PickupKind
	pickup.value = value
	parent.add_child(pickup)
	pickup.global_position = pos
	return pickup


# ---------------------------------------------------------------- Đồng bộ Co-op (RPC)

@rpc("authority", "call_remote", "reliable")
func _rpc_sync_encounter_started() -> void:
	if state == State.RUNNING:
		return
	state = State.RUNNING
	wave_index = -1
	lock_requested.emit()


@rpc("authority", "call_remote", "reliable")
func _rpc_sync_wave_started(idx: int, total: int) -> void:
	wave_index = idx
	wave_started.emit(idx, total)


@rpc("authority", "call_remote", "reliable")
func _rpc_sync_wave_cleared(idx: int) -> void:
	wave_cleared.emit(idx)


@rpc("authority", "call_remote", "reliable")
func _rpc_sync_encounter_cleared(result: Dictionary) -> void:
	if state == State.CLEARED:
		return
	state = State.CLEARED
	unlock_requested.emit()
	encounter_cleared.emit(result)


@rpc("authority", "call_remote", "reliable")
func _rpc_sync_encounter_reset() -> void:
	state = State.IDLE
	wave_index = -1
	_alive.clear()
	_wave_active = false
	_spawn_seq = 0


@rpc("authority", "call_remote", "reliable")
func _rpc_spawn_enemy(scene_path: String, node_name: String, spawn_pos: Vector2, is_elite_flag: bool, floor_num: int, player_count: int) -> void:
	var parent := _get_spawn_parent()
	if parent.has_node(NodePath(node_name)):
		return
	var packed := load(scene_path) as PackedScene
	if packed == null:
		push_warning("Encounter '%s': không tải được scene '%s' trên client." % [name, scene_path])
		return
	_instantiate_enemy(packed, node_name, spawn_pos, is_elite_flag, floor_num, player_count)


@rpc("authority", "call_remote", "reliable")
func _rpc_spawn_pickup(kind: int, value: float, pos: Vector2, node_name: String) -> void:
	_instantiate_pickup(kind, value, pos, node_name)


# ---------------------------------------------------------------- Vị trí spawn

func _get_spawn_parent() -> Node:
	if not spawn_parent.is_empty():
		var n := get_node_or_null(spawn_parent)
		if n != null:
			return n
	return get_parent()


func _get_markers() -> Array[Marker2D]:
	return _get_markers_from(spawn_points)


func _get_markers_from(path: NodePath) -> Array[Marker2D]:
	var out: Array[Marker2D] = []
	var holder := get_node_or_null(path) if not path.is_empty() else null
	if holder == null:
		return out
	for child in holder.get_children():
		if child is Marker2D:
			out.append(child)
	return out


func _get_boss_spawn_position() -> Vector2:
	var room := get_parent()
	if room != null:
		var rift := room.get_node_or_null("RiftDevice") as Node2D
		if rift != null:
			return rift.global_position
	if not boss_spawn_point.is_empty():
		var custom_pt := get_node_or_null(boss_spawn_point) as Node2D
		if custom_pt != null:
			return custom_pt.global_position
	if room is Node2D:
		return (room as Node2D).global_position
	var p := _get_spawn_parent()
	return (p as Node2D).global_position if p is Node2D else Vector2.ZERO


func _pick_spawn_position() -> Vector2:
	var markers := _get_markers()
	if markers.is_empty():
		push_warning("Encounter '%s' không có điểm spawn, dùng vị trí node cha." % name)
		var p := _get_spawn_parent()
		return p.global_position if p is Node2D else Vector2.ZERO
	var far: Array[Marker2D] = []
	var farthest: Marker2D = markers[0]
	var farthest_d := -1.0
	for m in markers:
		var d := _min_distance_to_players(m.global_position)
		if d >= min_spawn_distance:
			far.append(m)
		if d > farthest_d:
			farthest_d = d
			farthest = m
	var chosen: Marker2D = far.pick_random() if not far.is_empty() else farthest
	return chosen.global_position + Vector2(randf_range(-12.0, 12.0), randf_range(-12.0, 12.0))


func _min_distance_to_players(pos: Vector2) -> float:
	if _players.is_empty():
		return INF
	var best := INF
	for p in _players:
		if is_instance_valid(p):
			best = minf(best, pos.distance_to((p as Node2D).global_position))
	return best


func _find_players() -> Array:
	var out: Array = []
	if player_group != &"":
		out = get_tree().get_nodes_in_group(player_group)
	if out.is_empty():
		out = get_tree().get_nodes_in_group(&"player")
	if out.is_empty():
		for body in get_tree().root.find_children("*", "CharacterBody2D", true, false):
			if (body as CollisionObject2D).collision_layer & LAYER_PLAYER:
				out.append(body)
	return out


func _get_floor_level() -> int:
	if floor_level > 0:
		return floor_level
	return maxi(1, int(NetworkManager.cached_game_snapshot.get("current_floor", 1)))


func _get_player_count() -> int:
	if not NetworkManager.peers.is_empty():
		return maxi(1, NetworkManager.peers.size())
	return maxi(1, _players.size())


func _is_authority() -> bool:
	if NetworkManager.connection_state == NetworkManager.ConnectionState.DISCONNECTED:
		return not multiplayer.has_multiplayer_peer() or multiplayer.is_server()
	return NetworkManager.is_host


func _is_online_host() -> bool:
	return NetworkManager.is_host and NetworkManager.connection_state != NetworkManager.ConnectionState.DISCONNECTED and multiplayer.multiplayer_peer != null
