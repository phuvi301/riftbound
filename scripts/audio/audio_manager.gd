extends Node
## Trình quản lý âm thanh chung (Người C - Milestone M5).
## Phát 3 bản BGM (menu, dungeon, boss) và các SFX UI / Cửa / Thang máy / Data Log / Rift.

const BGM_TRACKS: Dictionary = {
	"menu": "res://assets/audio/bgm/bgm_menu.wav",
	"dungeon": "res://assets/audio/bgm/bgm_dungeon.wav",
	"boss": "res://assets/audio/bgm/bgm_boss.wav",
}

const SFX_CLIPS: Dictionary = {
	"ui_click": "res://assets/audio/sfx/ui_click.wav",
	"door_open": "res://assets/audio/sfx/door_open.wav",
	"door_lock": "res://assets/audio/sfx/door_lock.wav",
	"elevator": "res://assets/audio/sfx/elevator.wav",
	"data_log": "res://assets/audio/sfx/data_log.wav",
	"rift_seal": "res://assets/audio/sfx/rift_seal.wav",
}

const SFX_POOL_SIZE: int = 6

var _bgm_player: AudioStreamPlayer
var _sfx_pool: Array[AudioStreamPlayer] = []
var _current_bgm_key: String = ""
var _stream_cache: Dictionary = {}


func _ready() -> void:
	_bgm_player = AudioStreamPlayer.new()
	_bgm_player.bus = &"BGM" if AudioServer.get_bus_index("BGM") != -1 else &"Master"
	_bgm_player.finished.connect(_on_bgm_finished)
	add_child(_bgm_player)

	for i in range(SFX_POOL_SIZE):
		var p := AudioStreamPlayer.new()
		p.bus = &"SFX" if AudioServer.get_bus_index("SFX") != -1 else &"Master"
		add_child(p)
		_sfx_pool.append(p)


func play_bgm(track_key: String) -> void:
	if _current_bgm_key == track_key and _bgm_player.playing:
		return
	var path: String = BGM_TRACKS.get(track_key, "")
	if path.is_empty():
		return
	var stream: AudioStream = _get_stream(path)
	if stream == null:
		return
	_current_bgm_key = track_key
	_bgm_player.stream = stream
	_bgm_player.play()


func stop_bgm() -> void:
	_current_bgm_key = ""
	if _bgm_player:
		_bgm_player.stop()


func play_sfx(sfx_key: String) -> void:
	var path: String = SFX_CLIPS.get(sfx_key, "")
	if path.is_empty():
		return
	var stream: AudioStream = _get_stream(path)
	if stream == null:
		return
	for p in _sfx_pool:
		if not p.playing:
			p.stream = stream
			p.play()
			return
	# Nếu tất cả đang bận, dùng player đầu tiên
	if not _sfx_pool.is_empty():
		_sfx_pool[0].stream = stream
		_sfx_pool[0].play()


func _on_bgm_finished() -> void:
	if not _current_bgm_key.is_empty() and _bgm_player.stream != null:
		_bgm_player.play()


func _get_stream(path: String) -> AudioStream:
	if _stream_cache.has(path):
		return _stream_cache[path]
	if ResourceLoader.exists(path):
		var loaded := load(path) as AudioStream
		if loaded != null:
			_stream_cache[path] = loaded
			return loaded
	return null
