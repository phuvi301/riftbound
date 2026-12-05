class_name CombatRoom
extends RoomBase
## Phòng chiến đấu kế thừa RoomBase:
## tự bake NavigationRegion2D lúc chạy theo lòng phòng + group "nav_obstacles",
## và nối Encounter với khóa/mở cửa cùng tín hiệu boss_defeated.

signal combat_cleared(result: Dictionary)
## Chuyển tiếp tín hiệu boss_defeated từ Boss trong phòng để RiftDevice của C kết nối trực tiếp.
signal boss_defeated

@export_group("Navigation")
## Nửa kích thước vùng đi được bên trong tường phòng (khớp room_base.tscn 896x576 với tường dọc mỏng 12px -> 872x480).
@export var nav_half_size: Vector2 = Vector2(436.0, 224.0)
@export var nav_agent_radius: float = 16.0
@export var auto_bake_navmesh: bool = true

@export_group("Scaling")
## Tầng hiện tại chuyển tiếp cho Encounter/EnemyScaler (<= 0 sẽ tự lấy từ NetworkManager).
@export var floor_level: int = 0:
	set(val):
		floor_level = val
		if encounter != null:
			encounter.floor_level = val

@onready var nav_region: NavigationRegion2D = get_node_or_null("NavigationRegion2D") as NavigationRegion2D
@onready var enemies_container: Node2D = get_node_or_null("Enemies") as Node2D
@onready var encounter: Encounter = get_node_or_null("Encounter") as Encounter

var _boss_defeated_emitted: bool = false


func _ready() -> void:
	super._ready()

	if not encounter_requested.is_connected(_on_encounter_requested):
		encounter_requested.connect(_on_encounter_requested)

	if encounter != null:
		if floor_level > 0:
			encounter.floor_level = floor_level
		if encounter.spawn_points.is_empty() and enemy_spawns != null:
			encounter.spawn_points = encounter.get_path_to(enemy_spawns)
		if encounter.spawn_parent.is_empty() and enemies_container != null:
			encounter.spawn_parent = encounter.get_path_to(enemies_container)
		if encounter.reward_spawns.is_empty() and reward_spawns != null:
			encounter.reward_spawns = encounter.get_path_to(reward_spawns)
		if not encounter.lock_requested.is_connected(_on_encounter_lock_requested):
			encounter.lock_requested.connect(_on_encounter_lock_requested)
		if not encounter.encounter_cleared.is_connected(_on_encounter_cleared_result):
			encounter.encounter_cleared.connect(_on_encounter_cleared_result)

	if enemies_container != null and not enemies_container.child_entered_tree.is_connected(_on_enemy_entered_tree):
		enemies_container.child_entered_tree.connect(_on_enemy_entered_tree)

	if auto_bake_navmesh:
		bake_navmesh()


## Đặt tầng cho Encounter/EnemyScaler (gọi trước khi vào phòng).
func configure_scaling(p_floor_level: int) -> void:
	floor_level = maxi(0, p_floor_level)


func configure_doors(connected_dirs: Array) -> void:
	super.configure_doors(connected_dirs)
	if auto_bake_navmesh and is_inside_tree():
		bake_navmesh()


func apply_floor_theme(floor_num: int) -> void:
	super.apply_floor_theme(floor_num)
	floor_level = maxi(1, floor_num)
	if auto_bake_navmesh and is_inside_tree():
		bake_navmesh()


## Bake lại navmesh lúc chạy: lấy vùng sàn phòng trừ các StaticBody2D trong group "nav_obstacles" thuộc phòng này.
func bake_navmesh() -> void:
	if nav_region == null:
		return

	var nav_poly := NavigationPolygon.new()
	nav_poly.agent_radius = nav_agent_radius

	var source := NavigationMeshSourceGeometryData2D.new()
	source.add_traversable_outline(PackedVector2Array([
		Vector2(-nav_half_size.x, -nav_half_size.y),
		Vector2(nav_half_size.x, -nav_half_size.y),
		Vector2(nav_half_size.x, nav_half_size.y),
		Vector2(-nav_half_size.x, nav_half_size.y),
	]))

	for obstacle in get_tree().get_nodes_in_group("nav_obstacles"):
		if not is_instance_valid(obstacle) or obstacle.is_queued_for_deletion():
			continue
		if not is_ancestor_of(obstacle):
			continue
		var shape_node := obstacle.get_node_or_null("CollisionShape2D") as CollisionShape2D
		if shape_node == null or shape_node.disabled or not (shape_node.shape is RectangleShape2D):
			continue
		var half: Vector2 = (shape_node.shape as RectangleShape2D).size * 0.5
		source.add_obstruction_outline(PackedVector2Array([
			nav_region.to_local(shape_node.to_global(Vector2(-half.x, -half.y))),
			nav_region.to_local(shape_node.to_global(Vector2(half.x, -half.y))),
			nav_region.to_local(shape_node.to_global(Vector2(half.x, half.y))),
			nav_region.to_local(shape_node.to_global(Vector2(-half.x, half.y))),
		]))

	NavigationServer2D.bake_from_source_geometry_data(nav_poly, source)
	nav_region.navigation_polygon = nav_poly


# ==============================================================================
# ĐẦU NỐI ENCOUNTER
# ==============================================================================

func _on_encounter_requested(_room: RoomBase) -> void:
	if encounter != null:
		encounter.start()


func _on_encounter_lock_requested() -> void:
	on_encounter_started()


func _on_encounter_cleared_result(result: Dictionary) -> void:
	on_encounter_cleared()
	combat_cleared.emit(result)


func _on_enemy_entered_tree(node: Node) -> void:
	if node != null and node.has_signal("boss_defeated"):
		if not node.is_connected("boss_defeated", _on_boss_defeated):
			node.connect("boss_defeated", _on_boss_defeated)


func _on_boss_defeated() -> void:
	if _boss_defeated_emitted:
		return
	_boss_defeated_emitted = true
	boss_defeated.emit()


## Vị trí rơi phần thưởng chuẩn của phòng (ưu tiên ChestSpawn trong RewardSpawns).
func get_reward_spawn_position() -> Vector2:
	if reward_spawns != null:
		var chest := reward_spawns.get_node_or_null("ChestSpawn") as Marker2D
		if chest != null:
			return chest.global_position
		for child in reward_spawns.get_children():
			if child is Marker2D:
				return (child as Marker2D).global_position
	return global_position


## Dọn sạch quái thuộc phòng (dùng khi chuyển tầng hoặc nút Cheat Clear Combat).
func clear_room_enemies() -> void:
	if enemies_container != null:
		for child in enemies_container.get_children():
			child.queue_free()
	if encounter != null and encounter.is_running():
		encounter.state = Encounter.State.CLEARED
