class_name VfxOneShot
extends AnimatedSprite2D
## Hiệu ứng hình ảnh phát 1 lần rồi tự hủy (muzzle_flash, hit_impact, pulse_burst, chain_spark).

const VFX_SCENE_PATH: String = "res://scenes/vfx/vfx_oneshot.tscn"


func _ready() -> void:
	animation_finished.connect(queue_free)


static func spawn(tree: SceneTree, anim_name: StringName, pos: Vector2, rot: float = 0.0, scale_val: float = 1.0) -> void:
	if tree == null or tree.current_scene == null:
		return
	var scene: PackedScene = load(VFX_SCENE_PATH) as PackedScene
	if scene == null:
		return
	var inst: VfxOneShot = scene.instantiate() as VfxOneShot
	if inst == null:
		return
	inst.global_position = pos
	inst.rotation = rot
	inst.scale = Vector2(scale_val, scale_val)
	tree.current_scene.add_child(inst)
	if inst.sprite_frames != null and inst.sprite_frames.has_animation(anim_name):
		inst.play(anim_name)
	else:
		inst.queue_free()
