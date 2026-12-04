class_name EnemyFeedback
extends Node
## Hỗ trợ phản hồi hình ảnh và âm thanh cho enemy (hit flash, telegraph pulse, death burst/fade, SFX).
## Có thể gắn làm node con của BaseEnemy (tự nối signal sau _ready) hoặc gọi trực tiếp từng hàm.
## Mọi hook SFX tự bỏ qua an toàn khi chưa gán AudioStream (chạy headless không lỗi).

@export_group("Visual")
## Node hình ảnh để đổi màu/fade. Để trống sẽ tự tìm Visual / Sprite2D của node cha.
@export var visual_path: NodePath
@export var auto_connect_parent: bool = true
@export var hit_flash_color: Color = Color(2.5, 2.5, 2.5, 1.0)
@export var hit_flash_duration: float = 0.08
@export var telegraph_color: Color = Color(1.5, 0.45, 0.45, 1.0)
@export var telegraph_pulse_duration: float = 0.18
@export var death_fade_duration: float = 0.25
@export var spawn_death_burst: bool = true
## Màu hạt nổ khi chết (mặc định: xanh lá neon theo bảng màu Riftbound Tech).
@export var death_burst_color: Color = Color(0.42, 1.0, 0.25, 1.0)

@export_group("SFX")
@export var sfx_attack: AudioStream
@export var sfx_hit: AudioStream
@export var sfx_death: AudioStream
@export var sfx_volume_db: float = 0.0
@export var sfx_pitch_jitter: float = 0.08
@export var sfx_bus: StringName = &"Master"

var _enemy: BaseEnemy
var _visual: CanvasItem
var _base_modulate: Color = Color.WHITE
var _flash_tween: Tween
var _telegraph_tween: Tween
var _sfx_player: AudioStreamPlayer2D


func _ready() -> void:
	# Gọi trễ 1 nhịp để BaseEnemy._ready() kịp khởi tạo visual, damageable và is_elite.
	_setup.call_deferred()


func _setup() -> void:
	if not is_inside_tree():
		return
	_resolve_visual()
	if not auto_connect_parent:
		return
	var parent := get_parent()
	if parent is BaseEnemy:
		_enemy = parent as BaseEnemy
		if not _enemy.state_changed.is_connected(_on_enemy_state_changed):
			_enemy.state_changed.connect(_on_enemy_state_changed)
		if not _enemy.died.is_connected(_on_enemy_died):
			_enemy.died.connect(_on_enemy_died)
		if _enemy.damageable and not _enemy.damageable.damaged.is_connected(_on_enemy_damaged):
			_enemy.damageable.damaged.connect(_on_enemy_damaged)


func _resolve_visual() -> void:
	if not visual_path.is_empty():
		_visual = get_node_or_null(visual_path) as CanvasItem
	if _visual == null:
		var parent := get_parent()
		if parent != null:
			_visual = parent.get_node_or_null("Visual") as CanvasItem
			if _visual == null:
				_visual = parent.get_node_or_null("Sprite2D") as CanvasItem
			if _visual == null and parent is CanvasItem:
				_visual = parent as CanvasItem
	if _visual != null:
		_base_modulate = _visual.modulate


# ---------------------------------------------------------------- Phản hồi hình ảnh

## Chớp trắng ngắn khi enemy trúng đòn.
func play_hit_flash(duration: float = -1.0) -> void:
	if not is_inside_tree():
		return
	if _visual == null:
		_resolve_visual()
	if _visual == null or not is_instance_valid(_visual):
		return
	var dur := hit_flash_duration if duration < 0.0 else duration
	if _flash_tween and _flash_tween.is_valid():
		_flash_tween.kill()
	_visual.modulate = hit_flash_color
	_flash_tween = create_tween()
	_flash_tween.tween_property(_visual, "modulate", _base_modulate, maxf(dur, 0.01))


## Nhấp nháy màu cảnh báo trước khi ra đòn (lặp cho tới khi gọi stop_telegraph_pulse hoặc hết thời gian).
func play_telegraph_pulse(total_duration: float = 0.0) -> void:
	if not is_inside_tree():
		return
	if _visual == null:
		_resolve_visual()
	if _visual == null or not is_instance_valid(_visual):
		return
	stop_telegraph_pulse()
	var half := maxf(telegraph_pulse_duration * 0.5, 0.02)
	_telegraph_tween = create_tween()
	if total_duration > 0.0:
		var loops := maxi(1, int(ceilf(total_duration / maxf(telegraph_pulse_duration, 0.04))))
		_telegraph_tween.set_loops(loops)
	else:
		_telegraph_tween.set_loops()
	_telegraph_tween.tween_property(_visual, "modulate", telegraph_color, half)
	_telegraph_tween.tween_property(_visual, "modulate", _base_modulate, half)


## Dừng nhấp nháy cảnh báo và khôi phục màu gốc.
func stop_telegraph_pulse() -> void:
	if _telegraph_tween and _telegraph_tween.is_valid():
		_telegraph_tween.kill()
	_telegraph_tween = null
	if _visual != null and is_instance_valid(_visual):
		_visual.modulate = _base_modulate


## Hiệu ứng chết: dừng telegraph, phát SFX chết, tạo hạt nổ ngắn và làm mờ sprite.
func play_death_feedback() -> void:
	stop_telegraph_pulse()
	if _flash_tween and _flash_tween.is_valid():
		_flash_tween.kill()
	play_death_sfx()
	if not is_inside_tree():
		return
	if spawn_death_burst:
		_spawn_death_particles()
	if _visual == null:
		_resolve_visual()
	if _visual != null and is_instance_valid(_visual) and not (_enemy and _enemy._directional_art):
		var fade := create_tween()
		fade.tween_property(_visual, "modulate:a", 0.0, maxf(death_fade_duration, 0.01))


func _spawn_death_particles() -> void:
	var host := get_parent() as Node2D
	if host == null or not is_instance_valid(host):
		return
	var container := host.get_parent()
	if container == null:
		return
	var burst := CPUParticles2D.new()
	burst.one_shot = true
	burst.explosiveness = 0.9
	burst.amount = 10
	burst.lifetime = 0.3
	burst.spread = 180.0
	burst.gravity = Vector2.ZERO
	burst.initial_velocity_min = 35.0
	burst.initial_velocity_max = 95.0
	burst.scale_amount_min = 2.0
	burst.scale_amount_max = 4.0
	burst.color = death_burst_color
	burst.global_position = host.global_position
	container.add_child(burst)
	burst.emitting = true
	burst.finished.connect(burst.queue_free)


# ---------------------------------------------------------------- Hook âm thanh (SFX)

func play_attack_sfx() -> void:
	_play_stream(sfx_attack, false)


func play_hit_sfx() -> void:
	_play_stream(sfx_hit, false)


func play_death_sfx() -> void:
	# Tách ra node cha để âm thanh không bị cắt khi enemy queue_free().
	_play_stream(sfx_death, true)


func _play_stream(stream: AudioStream, detached: bool) -> void:
	if stream == null or not is_inside_tree():
		return
	var pitch := 1.0 + randf_range(-sfx_pitch_jitter, sfx_pitch_jitter)
	if detached:
		var host := get_parent() as Node2D
		var container := host.get_parent() if host != null else get_parent()
		if container == null:
			return
		var one_shot := AudioStreamPlayer2D.new()
		one_shot.stream = stream
		one_shot.volume_db = sfx_volume_db
		one_shot.pitch_scale = pitch
		one_shot.bus = sfx_bus
		if host != null:
			one_shot.global_position = host.global_position
		container.add_child(one_shot)
		one_shot.finished.connect(one_shot.queue_free)
		one_shot.play()
		return
	if _sfx_player == null or not is_instance_valid(_sfx_player):
		_sfx_player = AudioStreamPlayer2D.new()
		_sfx_player.name = "FeedbackSfxPlayer"
		add_child(_sfx_player)
	_sfx_player.stream = stream
	_sfx_player.volume_db = sfx_volume_db
	_sfx_player.pitch_scale = pitch
	_sfx_player.bus = sfx_bus
	_sfx_player.play()


# ---------------------------------------------------------------- Signal từ BaseEnemy

func _on_enemy_damaged(_amount: float, _hit_info: Dictionary) -> void:
	play_hit_flash()
	play_hit_sfx()


func _on_enemy_state_changed(old_state: int, new_state: int) -> void:
	if new_state == BaseEnemy.State.ATTACK:
		play_attack_sfx()
	elif old_state == BaseEnemy.State.ATTACK:
		stop_telegraph_pulse()


func _on_enemy_died(_enemy_node: Variant) -> void:
	play_death_feedback()
