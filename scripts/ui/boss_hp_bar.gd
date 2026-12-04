class_name BossHpBar
extends CanvasLayer
## Thanh máu Boss ở mép trên màn hình, hiển thị tên Boss, HP và Phase 1/2/3.
## Tự gắn vào node cha (GuardianBoss) nếu được đặt làm con, hoặc gọi bind_boss(boss).

@export var boss_display_name: String = "THE GUARDIAN"

@onready var root_panel: PanelContainer = $RootMargin/Panel
@onready var name_label: Label = $RootMargin/Panel/VBox/Header/NameLabel
@onready var phase_label: Label = $RootMargin/Panel/VBox/Header/PhaseLabel
@onready var hp_bar: ProgressBar = $RootMargin/Panel/VBox/HpBar
@onready var hp_value_label: Label = $RootMargin/Panel/VBox/HpBar/HpValueLabel

var _boss: Node = null
var _hp_tween: Tween = null


func _ready() -> void:
	visible = false
	var parent_node := get_parent()
	if parent_node != null and (parent_node.is_in_group("bosses") or parent_node.has_signal("phase_changed")):
		call_deferred("bind_boss", parent_node)


func bind_boss(boss: Node) -> void:
	if boss == null or not is_instance_valid(boss):
		return
	_boss = boss
	visible = true
	if name_label:
		name_label.text = boss_display_name

	if boss.has_signal("health_changed") and not boss.is_connected("health_changed", _on_health_changed):
		boss.connect("health_changed", _on_health_changed)
	if boss.has_signal("phase_changed") and not boss.is_connected("phase_changed", _on_phase_changed):
		boss.connect("phase_changed", _on_phase_changed)
	if boss.has_signal("boss_defeated") and not boss.is_connected("boss_defeated", _on_boss_defeated):
		boss.connect("boss_defeated", _on_boss_defeated)
	if boss.has_signal("died") and not boss.is_connected("died", _on_boss_died):
		boss.connect("died", _on_boss_died)

	var cur_hp := float(boss.get("max_health")) if "max_health" in boss else 100.0
	var max_hp := cur_hp
	if "damageable" in boss and boss.get("damageable") != null:
		var dmg: Damageable = boss.get("damageable")
		cur_hp = dmg.current_hp
		max_hp = dmg.max_hp
	_set_hp(cur_hp, max_hp, true)
	var phase_val: int = int(boss.get("current_phase")) if "current_phase" in boss else 1
	_update_phase(phase_val)


func _on_health_changed(cur_hp: float, max_hp: float) -> void:
	_set_hp(cur_hp, max_hp, false)


func _set_hp(cur_hp: float, max_hp: float, immediate: bool) -> void:
	if hp_bar == null:
		return
	hp_bar.max_value = maxf(max_hp, 1.0)
	var clamped := clampf(cur_hp, 0.0, hp_bar.max_value)
	if immediate or not is_inside_tree():
		hp_bar.value = clamped
	else:
		if _hp_tween != null and _hp_tween.is_valid():
			_hp_tween.kill()
		_hp_tween = create_tween()
		_hp_tween.tween_property(hp_bar, "value", clamped, 0.14).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if hp_value_label:
		hp_value_label.text = "%d / %d" % [ceili(clamped), ceili(hp_bar.max_value)]


func _on_phase_changed(new_phase: int) -> void:
	_update_phase(new_phase)
	if root_panel != null and is_inside_tree():
		var tw := create_tween()
		tw.tween_property(root_panel, "modulate", Color(1.6, 1.3, 0.8, 1.0), 0.12)
		tw.tween_property(root_panel, "modulate", Color.WHITE, 0.35)


func _update_phase(phase: int) -> void:
	if phase_label == null:
		return
	phase_label.text = "PHASE %d / 3" % clampi(phase, 1, 3)
	match phase:
		1:
			phase_label.modulate = Color(0.42, 1.0, 0.45, 1.0)
		2:
			phase_label.modulate = Color(1.0, 0.78, 0.28, 1.0)
		_:
			phase_label.modulate = Color(1.0, 0.32, 0.36, 1.0)


func _on_boss_defeated() -> void:
	visible = false


func _on_boss_died(_enemy: Variant) -> void:
	visible = false
