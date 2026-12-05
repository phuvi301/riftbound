class_name PlayerCrosshair
extends CanvasLayer
## Tâm ngắm pixel-art tùy biến cho người chơi cục bộ.
## Theo sát chuột theo thời gian thực, nảy nhẹ theo độ giật/tản khi bắn,
## và tự ẩn + trả lại con trỏ hệ thống khi bất kỳ menu/UI nào đang mở.

const BASE_SCALE: float = 1.15
const PULSE_DECAY_RATE: float = 3.6
const MAX_PULSE: float = 0.42
const RELOAD_ROT_SPEED: float = 2.8

const BLOCKING_UI_NAMES: Array[StringName] = [
	&"MainMenu",
	&"PauseMenu",
	&"SettingsUI",
	&"ShopPanel",
	&"InventoryPanel",
	&"DataLogViewer",
	&"VictoryScreen",
	&"DefeatScreen",
	&"ControlPanel",
]

@onready var reticle_sprite: Sprite2D = $ReticleSprite

var _player: Player = null
var _weapon_controller: WeaponController = null
var _pulse: float = 0.0
var _is_reloading: bool = false
var _hardware_cursor_hidden: bool = false
var _is_active: bool = false
var _cached_scene: Node = null
var _cached_overlays: Array[Node] = []


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Tâm ngắm cập nhật theo chuột mỗi khung _process nên tắt nội suy vật lý để không bị trễ 60Hz
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	if reticle_sprite != null:
		reticle_sprite.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		reticle_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		reticle_sprite.scale = Vector2(BASE_SCALE, BASE_SCALE)
		reticle_sprite.visible = false
	_update_crosshair_visibility()


func _exit_tree() -> void:
	_set_hardware_cursor_hidden(false)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_set_hardware_cursor_hidden(false)


## Gắn tâm ngắm với nhân vật cục bộ và lắng nghe sự kiện bắn / nạp đạn.
func bind_player(player_node: Player) -> void:
	if _weapon_controller != null and is_instance_valid(_weapon_controller):
		if _weapon_controller.shot_fired.is_connected(_on_shot_fired):
			_weapon_controller.shot_fired.disconnect(_on_shot_fired)
		if _weapon_controller.reload_started.is_connected(_on_reload_started):
			_weapon_controller.reload_started.disconnect(_on_reload_started)
		if _weapon_controller.reload_finished.is_connected(_on_reload_finished):
			_weapon_controller.reload_finished.disconnect(_on_reload_finished)

	_player = player_node
	_weapon_controller = player_node.weapon_controller if player_node != null else null
	_is_reloading = _weapon_controller.is_reloading if _weapon_controller != null else false

	if _weapon_controller != null:
		if not _weapon_controller.shot_fired.is_connected(_on_shot_fired):
			_weapon_controller.shot_fired.connect(_on_shot_fired)
		if not _weapon_controller.reload_started.is_connected(_on_reload_started):
			_weapon_controller.reload_started.connect(_on_reload_started)
		if not _weapon_controller.reload_finished.is_connected(_on_reload_finished):
			_weapon_controller.reload_finished.connect(_on_reload_finished)

	_update_crosshair_visibility()


func is_crosshair_active() -> bool:
	return _is_active


func get_pulse_amount() -> float:
	return _pulse


func _process(delta: float) -> void:
	_update_crosshair_visibility()
	if not _is_active or reticle_sprite == null:
		return

	reticle_sprite.position = get_viewport().get_mouse_position()

	if _pulse > 0.0:
		_pulse = maxf(0.0, _pulse - PULSE_DECAY_RATE * delta)

	var s: float = BASE_SCALE * (1.0 + _pulse)
	reticle_sprite.scale = Vector2(s, s)

	if _is_reloading:
		reticle_sprite.modulate = Color(1.0, 0.82, 0.35, 0.85)
		reticle_sprite.rotation = wrapf(reticle_sprite.rotation + RELOAD_ROT_SPEED * delta, -PI, PI)
	else:
		reticle_sprite.modulate = Color.WHITE
		reticle_sprite.rotation = 0.0


func _on_shot_fired(spread_deg: float) -> void:
	var kick: float = 0.14 + clampf(spread_deg * 0.012, 0.0, 0.24)
	_pulse = minf(MAX_PULSE, _pulse + kick)


func _on_reload_started(_duration: float) -> void:
	_is_reloading = true


func _on_reload_finished() -> void:
	_is_reloading = false


func _update_crosshair_visibility() -> void:
	var should_show: bool = _should_show_custom_crosshair()
	_is_active = should_show
	if reticle_sprite != null:
		reticle_sprite.visible = should_show
		if should_show:
			reticle_sprite.position = get_viewport().get_mouse_position()
	_set_hardware_cursor_hidden(should_show)


func _should_show_custom_crosshair() -> bool:
	if not is_inside_tree():
		return false
	if get_tree().paused:
		return false
	if DisplayServer.get_name() != "headless" and not get_window().has_focus():
		return false
	if _player == null or not is_instance_valid(_player):
		return false
	if _player.is_ui_open:
		return false
	if _player.damageable != null and _player.damageable.is_dead:
		return false
	if _has_visible_blocking_overlay():
		return false
	return true


func _get_search_root() -> Node:
	if not is_inside_tree():
		return null
	return get_tree().current_scene if get_tree().current_scene != null else get_tree().root


func _is_overlay_visible(node: Node) -> bool:
	if node is CanvasItem:
		return (node as CanvasItem).is_visible_in_tree()
	if node is CanvasLayer:
		return (node as CanvasLayer).visible
	return false


func _refresh_overlay_cache() -> void:
	var cur_scene: Node = _get_search_root()
	if cur_scene == _cached_scene and not _cached_overlays.is_empty():
		return
	_cached_scene = cur_scene
	_cached_overlays.clear()
	if cur_scene == null:
		return
	for ui_name: StringName in BLOCKING_UI_NAMES:
		var found: Node = cur_scene.find_child(String(ui_name), true, false)
		if found is CanvasItem or found is CanvasLayer:
			_cached_overlays.append(found)


func _has_visible_blocking_overlay() -> bool:
	_refresh_overlay_cache()
	var need_prune: bool = false
	for item: Node in _cached_overlays:
		if not is_instance_valid(item):
			need_prune = true
			continue
		if _is_overlay_visible(item):
			return true
	if need_prune:
		_cached_scene = null
	# Kiểm tra thêm các panel động (CanvasLayer / CanvasItem như ShopPanel, InventoryPanel, SettingsUI)
	var cur_scene: Node = _get_search_root()
	if cur_scene != null:
		for dyn_name: StringName in [&"ShopPanel", &"InventoryPanel", &"SettingsUI"]:
			var dyn_node: Node = cur_scene.find_child(String(dyn_name), true, false)
			if dyn_node != null and _is_overlay_visible(dyn_node):
				return true
	return false


func _set_hardware_cursor_hidden(hidden: bool) -> void:
	if DisplayServer.get_name() == "headless":
		_hardware_cursor_hidden = hidden
		return
	if _hardware_cursor_hidden == hidden:
		return
	_hardware_cursor_hidden = hidden
	Input.set_mouse_mode(Input.MOUSE_MODE_HIDDEN if hidden else Input.MOUSE_MODE_VISIBLE)
