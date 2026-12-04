class_name EnemyBolt
extends Projectile
## Đạn của kẻ địch (Ranger, Elite, Guardian Boss):
## - Giảm tốc mượt theo quãng đường bay, rồi mờ dần & thu nhỏ trước khi tự hủy (tắt va chạm khi đang mờ).
## - Khi trúng tường/vật cản (Layer 1) hoặc Player (Layer 2), sinh hiệu ứng va chạm gọn nhẹ và hủy ngay lập tức.

@export var drag_rate: float = 0.40
@export var fade_speed_threshold: float = 30.0
@export var fade_out_duration: float = 0.22
@export var impact_color_core: Color = Color(0.90, 1.0, 0.78, 0.95)
@export var impact_color_spark: Color = Color(0.42, 1.0, 0.35, 0.95)

var _current_speed: float = 0.0
var _is_fading: bool = false
var _impacted: bool = false


func setup(pos: Vector2, dir: Vector2, proj_speed: float, proj_damage: float, attacker_team: StringName = &"enemy") -> void:
	super(pos, dir, proj_speed, proj_damage, attacker_team)
	_current_speed = speed
	_is_fading = false
	_impacted = false


func _physics_process(delta: float) -> void:
	if _impacted:
		return
	if _current_speed <= 0.0 and not _is_fading:
		_current_speed = speed

	# Giảm tốc mũ mượt theo thời gian bay.
	_current_speed *= exp(-drag_rate * delta)
	global_position += direction * _current_speed * delta
	_lifetime_timer += delta

	if not _is_fading and (_current_speed <= fade_speed_threshold or _lifetime_timer >= max_lifetime - fade_out_duration):
		_begin_fade_out()


func _begin_fade_out() -> void:
	if _is_fading:
		return
	_is_fading = true
	# Tắt va chạm ngay khi bắt đầu mờ để không gây sát thương oan.
	set_deferred("monitoring", false)
	set_deferred("monitorable", false)
	set_deferred("collision_mask", 0)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(self, "modulate:a", 0.0, fade_out_duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "scale", Vector2(0.15, 0.15), fade_out_duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(queue_free)


func _on_body_entered(body: Node2D) -> void:
	if _is_fading or _impacted:
		return
	if _try_damage_node(body):
		_impacted = true
		_spawn_impact_vfx(global_position, -direction)
		return
	# Va chạm mọi vật thể Layer 1 Environment (tường, vật cản, StationProp, TileMapLayer...).
	var is_env := body is StaticBody2D or body is TileMapLayer
	if not is_env and body is CollisionObject2D:
		is_env = ((body as CollisionObject2D).collision_layer & 1) != 0
	if is_env:
		_impacted = true
		_spawn_impact_vfx(global_position, -direction)
		queue_free()


func _on_area_entered(area: Area2D) -> void:
	if _is_fading or _impacted:
		return
	if _try_damage_node(area):
		_impacted = true
		_spawn_impact_vfx(global_position, -direction)


func _spawn_impact_vfx(pos: Vector2, bounce_dir: Vector2) -> void:
	var holder: Node = get_parent()
	if holder == null and get_tree() != null:
		holder = get_tree().current_scene
	if holder == null:
		return

	var vfx := Node2D.new()
	vfx.global_position = pos
	vfx.z_index = 4
	holder.add_child(vfx)

	var flash := Polygon2D.new()
	flash.polygon = PackedVector2Array([
		Vector2(0, -6), Vector2(4, -4), Vector2(6, 0), Vector2(4, 4),
		Vector2(0, 6), Vector2(-4, 4), Vector2(-6, 0), Vector2(-4, -4),
	])
	flash.color = impact_color_core
	flash.scale = Vector2(0.55, 0.55)
	vfx.add_child(flash)

	var tw := vfx.create_tween().set_parallel(true)
	tw.tween_property(flash, "scale", Vector2(1.9, 1.9), 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(flash, "modulate:a", 0.0, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	var base_ang := bounce_dir.angle() if bounce_dir.length_squared() > 0.001 else 0.0
	var spark_count := 5
	for i in spark_count:
		var spark := ColorRect.new()
		spark.size = Vector2(3.0, 3.0)
		spark.position = Vector2(-1.5, -1.5)
		spark.color = impact_color_core if (i % 2 == 0) else impact_color_spark
		vfx.add_child(spark)

		var ang := base_ang + randf_range(-1.45, 1.45)
		var dist := randf_range(18.0, 34.0)
		var target_pos := Vector2(cos(ang), sin(ang)) * dist - Vector2(1.5, 1.5)
		var dur := randf_range(0.16, 0.22)
		tw.tween_property(spark, "position", target_pos, dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(spark, "modulate:a", 0.0, dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_property(spark, "scale", Vector2(0.2, 0.2), dur)

	tw.chain().tween_callback(vfx.queue_free)
