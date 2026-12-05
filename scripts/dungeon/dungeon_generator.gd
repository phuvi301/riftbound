class_name DungeonGenerator
extends RefCounted
## Bộ sinh Dungeon bán ngẫu nhiên (Người C - Milestone M3).
## Sinh 5-7 phòng/tầng với nhánh rủi ro/phần thưởng, đảm bảo liên thông và có layout dự phòng.

const ROOM_SPACING: Vector2 = Vector2(1024.0, 704.0)


## Trả về đường dẫn scene prefab tương ứng với loại phòng (B <-> C).
static func get_room_scene_path(r_type: int) -> String:
	match r_type:
		RoomBase.RoomType.COMBAT:
			return "res://scenes/rooms/combat_room.tscn"
		RoomBase.RoomType.ELITE:
			return "res://scenes/rooms/elite_room.tscn"
		RoomBase.RoomType.SHOP:
			return "res://scenes/rooms/shop_room.tscn"
		RoomBase.RoomType.BOSS:
			return "res://scenes/rooms/boss_room.tscn"
		_:
			return "res://scenes/rooms/room_base.tscn"


static func generate_floor_layout(floor_num: int, seed_value: int) -> Array[Dictionary]:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value + floor_num * 1013

	var target_rooms: int = rng.randi_range(5, 7)
	var grid_map: Dictionary = {} # { Vector2i: RoomBase.RoomType }

	# 1. Đặt phòng Spawn ở (0, 0)
	var current_pos: Vector2i = Vector2i.ZERO
	grid_map[current_pos] = RoomBase.RoomType.SPAWN
	var main_path: Array[Vector2i] = [current_pos]

	# 2. Mở đường chính (3 - 4 bước về phía Đông/Bắc/Nam)
	var main_steps: int = target_rooms - 2
	var directions: Array[Vector2i] = [Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]

	for i in range(main_steps):
		var candidates: Array[Vector2i] = []
		for dir in directions:
			var next_pos: Vector2i = current_pos + dir
			if not grid_map.has(next_pos):
				candidates.append(next_pos)

		if candidates.is_empty():
			# Thử mở về bất kỳ hướng nào còn trống
			for dir in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.UP, Vector2i.DOWN]:
				var next_pos: Vector2i = current_pos + dir
				if not grid_map.has(next_pos):
					candidates.append(next_pos)

		if candidates.is_empty():
			return _get_fallback_layout(floor_num)

		current_pos = candidates[rng.randi() % candidates.size()]
		main_path.append(current_pos)

		if i == main_steps - 1:
			# Phòng cuối của đường chính: Boss (Tầng 3) hoặc Exit/Reward (Tầng 1, 2)
			grid_map[current_pos] = RoomBase.RoomType.BOSS if floor_num == 3 else RoomBase.RoomType.REWARD
		elif i == main_steps - 2 and floor_num >= 2:
			grid_map[current_pos] = RoomBase.RoomType.ELITE
		else:
			grid_map[current_pos] = RoomBase.RoomType.COMBAT

	# 3. Sinh thêm 1-2 nhánh phụ (Reward / Shop / Data Log) gắn vào đường chính
	var branch_attempts: int = 0
	var branch_rooms_added: Array[Vector2i] = []
	while grid_map.size() < target_rooms and branch_attempts < 12:
		branch_attempts += 1
		var anchor_idx: int = rng.randi_range(1, maxi(1, main_path.size() - 2))
		var anchor_pos: Vector2i = main_path[anchor_idx]

		var free_neighbors: Array[Vector2i] = []
		for dir in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			var np: Vector2i = anchor_pos + dir
			if not grid_map.has(np):
				free_neighbors.append(np)

		if not free_neighbors.is_empty():
			var branch_pos: Vector2i = free_neighbors[rng.randi() % free_neighbors.size()]
			var b_type: RoomBase.RoomType = RoomBase.RoomType.SHOP if branch_rooms_added.is_empty() else RoomBase.RoomType.REWARD
			grid_map[branch_pos] = b_type
			branch_rooms_added.append(branch_pos)

	# 4. Đóng gói dữ liệu kết nối & tính năng từng phòng
	return _build_room_descriptors(floor_num, grid_map, main_path)


static func _build_room_descriptors(floor_num: int, grid_map: Dictionary, main_path: Array[Vector2i]) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var exit_pos: Vector2i = main_path[main_path.size() - 1]
	# Phòng an toàn đặt Data Log (ngay trước phòng cuối hoặc ở nhánh phụ đầu tiên)
	var log_pos: Vector2i = main_path[maxi(0, main_path.size() - 2)]
	if main_path.size() >= 3:
		log_pos = main_path[1]

	for pos in grid_map.keys():
		var r_type: int = grid_map[pos]
		var conns: Array[int] = []

		if grid_map.has(pos + Vector2i.UP): conns.append(Door.Direction.NORTH)
		if grid_map.has(pos + Vector2i.DOWN): conns.append(Door.Direction.SOUTH)
		if grid_map.has(pos + Vector2i.RIGHT): conns.append(Door.Direction.EAST)
		if grid_map.has(pos + Vector2i.LEFT): conns.append(Door.Direction.WEST)

		var is_exit: bool = (pos == exit_pos)
		var has_log: bool = (pos == main_path[0]) # Đặt Data Log an toàn ngay tại phòng Spawn/đầu tầng để đảm bảo 100% gặp

		result.append({
			"grid_pos": pos,
			"world_pos": Vector2(pos.x * ROOM_SPACING.x, pos.y * ROOM_SPACING.y),
			"room_type": r_type,
			"scene_path": get_room_scene_path(r_type),
			"connections": conns,
			"is_exit": is_exit,
			"has_elevator": is_exit and floor_num < 3,
			"has_rift": is_exit and floor_num == 3,
			"has_data_log": has_log,
			"log_id": "log_0%d" % floor_num,
			"has_shop_spot": (r_type == RoomBase.RoomType.SHOP)
		})

	return result


static func _get_fallback_layout(floor_num: int) -> Array[Dictionary]:
	# Layout dự phòng cố định 5 phòng đảm bảo không bao giờ lỗi liên thông
	var grid_map: Dictionary = {
		Vector2i(0, 0): RoomBase.RoomType.SPAWN,
		Vector2i(1, 0): RoomBase.RoomType.COMBAT,
		Vector2i(1, -1): RoomBase.RoomType.SHOP,
		Vector2i(2, 0): RoomBase.RoomType.ELITE if floor_num >= 2 else RoomBase.RoomType.COMBAT,
		Vector2i(3, 0): RoomBase.RoomType.BOSS if floor_num == 3 else RoomBase.RoomType.REWARD
	}
	var main_path: Array[Vector2i] = [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0)]
	return _build_room_descriptors(floor_num, grid_map, main_path)
