extends Node
## Trình quản lý âm thanh chung (Người C - Milestone M5).
## Phát nhạc nền (bgm_1/bgm_2/bgm_3 theo tầng, boss_battle khi đấu Boss) và các SFX UI / Vũ khí / Cửa / Thang máy / Data Log / Rift.

const BGM_TRACKS: Dictionary = {
	"menu": "res://assets/audio/bgm/bgm_1.ogg",
	"dungeon": "res://assets/audio/bgm/bgm_1.ogg",
	"floor_1": "res://assets/audio/bgm/bgm_1.ogg",
	"floor_2": "res://assets/audio/bgm/bgm_2.ogg",
	"floor_3": "res://assets/audio/bgm/bgm_3.ogg",
	"bgm_1": "res://assets/audio/bgm/bgm_1.ogg",
	"bgm_2": "res://assets/audio/bgm/bgm_2.ogg",
	"bgm3": "res://assets/audio/bgm/bgm_3.ogg",
	"bgm_3": "res://assets/audio/bgm/bgm_3.ogg",
	"boss": "res://assets/audio/bgm/boss_battle.ogg",
	"boss_battle": "res://assets/audio/bgm/boss_battle.ogg",
}

const SFX_CLIPS: Dictionary = {
	"ui_click": "res://assets/audio/sfx/ui_click.wav",
	"door_open": "res://assets/audio/sfx/door_open.wav",
	"door_lock": "res://assets/audio/sfx/door_lock.wav",
	"elevator": "res://assets/audio/sfx/elevator.wav",
	"data_log": "res://assets/audio/sfx/datalog_open.wav",
	"datalog_open": "res://assets/audio/sfx/datalog_open.wav",
	"rift_seal": "res://assets/audio/sfx/rift_seal.wav",
	"gun_shot": "res://assets/audio/sfx/gun_shot.wav",
	"shoot": "res://assets/audio/sfx/gun_shot.wav",
	"coin_collect": "res://assets/audio/sfx/coin_collect.wav",
	"pickup": "res://assets/audio/sfx/coin_collect.wav",
}

const SFX_POOL_SIZE: int = 12
## Giảm nền BGM mặc định (-9 dB) và bù riêng từng bản theo độ lớn RMS để không át SFX.
const BGM_BASE_VOLUME_DB: float = -9.0
const BGM_PATH_VOLUME_DB: Dictionary = {
	"res://assets/audio/bgm/bgm_1.ogg": -9.0,
	"res://assets/audio/bgm/bgm_2.ogg": -9.0,
	"res://assets/audio/bgm/bgm_3.ogg": -8.0,
	"res://assets/audio/bgm/boss_battle.ogg": -6.0,
}
const SFX_BASE_VOLUME_DB: Dictionary = {
	"ui_click": 5.0,
	"gun_shot": 4.0,
	"shoot": 4.0,
	"coin_collect": 2.0,
	"pickup": 2.0,
	"datalog_open": 2.0,
	"data_log": 2.0,
}

var _bgm_player: AudioStreamPlayer
var _sfx_pool: Array[AudioStreamPlayer] = []
var _current_bgm_key: String = ""
var _current_bgm_path: String = ""
var _stream_cache: Dictionary = {}


func _ready() -> void:
	_bgm_player = AudioStreamPlayer.new()
	_bgm_player.bus = &"BGM" if AudioServer.get_bus_index("BGM") != -1 else &"Master"
	_bgm_player.volume_db = BGM_BASE_VOLUME_DB
	_bgm_player.finished.connect(_on_bgm_finished)
	add_child(_bgm_player)

	for i in range(SFX_POOL_SIZE):
		var p := AudioStreamPlayer.new()
		p.bus = &"SFX" if AudioServer.get_bus_index("SFX") != -1 else &"Master"
		add_child(p)
		_sfx_pool.append(p)


func play_bgm(track_key: String) -> void:
	var path: String = BGM_TRACKS.get(track_key, "")
	if path.is_empty():
		return
	if _current_bgm_path == path and _bgm_player.playing:
		_current_bgm_key = track_key
		return
	var stream: AudioStream = _get_stream(path)
	if stream == null:
		return
	_configure_bgm_loop(stream)
	_current_bgm_key = track_key
	_current_bgm_path = path
	_bgm_player.stream = stream
	_bgm_player.volume_db = float(BGM_PATH_VOLUME_DB.get(path, BGM_BASE_VOLUME_DB))
	_bgm_player.play()


func stop_bgm() -> void:
	_current_bgm_key = ""
	_current_bgm_path = ""
	if _bgm_player:
		_bgm_player.stop()


func play_sfx(sfx_key: String, volume_db_offset: float = 0.0, pitch_scale: float = 1.0) -> void:
	var path: String = SFX_CLIPS.get(sfx_key, "")
	if path.is_empty():
		return
	var stream: AudioStream = _get_stream(path)
	if stream == null:
		return
	if stream is AudioStreamMP3:
		(stream as AudioStreamMP3).loop = false
	var target_volume: float = float(SFX_BASE_VOLUME_DB.get(sfx_key, 0.0)) + volume_db_offset
	var target_pitch: float = clampf(pitch_scale, 0.5, 2.0)
	for p in _sfx_pool:
		if not p.playing:
			p.stream = stream
			p.volume_db = target_volume
			p.pitch_scale = target_pitch
			p.play()
			return
	# Nếu tất cả đang bận, dùng player đầu tiên
	if not _sfx_pool.is_empty():
		_sfx_pool[0].stream = stream
		_sfx_pool[0].volume_db = target_volume
		_sfx_pool[0].pitch_scale = target_pitch
		_sfx_pool[0].play()


func _on_bgm_finished() -> void:
	if not _current_bgm_key.is_empty() and _bgm_player != null and _bgm_player.stream != null:
		_bgm_player.play()


func _configure_bgm_loop(stream: AudioStream) -> void:
	if stream is AudioStreamWAV:
		var wav := stream as AudioStreamWAV
		if wav.loop_mode == AudioStreamWAV.LOOP_DISABLED:
			if wav.loop_end > 0:
				wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
			elif wav.format == AudioStreamWAV.FORMAT_8_BITS or wav.format == AudioStreamWAV.FORMAT_16_BITS:
				var bytes_per_sample: int = 2 if wav.format == AudioStreamWAV.FORMAT_16_BITS else 1
				var channels: int = 2 if wav.stereo else 1
				var frame_count: int = wav.data.size() / (bytes_per_sample * channels)
				if frame_count > 0:
					wav.loop_begin = 0
					wav.loop_end = frame_count
					wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	elif stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = true
	elif stream is AudioStreamMP3:
		(stream as AudioStreamMP3).loop = true


func _get_stream(path: String) -> AudioStream:
	if _stream_cache.has(path):
		return _stream_cache[path]
	var loaded: AudioStream = null
	if ResourceLoader.exists(path):
		loaded = load(path) as AudioStream
	elif path.ends_with(".ogg") and FileAccess.file_exists(path):
		loaded = AudioStreamOggVorbis.load_from_file(path)
	elif path.ends_with(".wav") and FileAccess.file_exists(path):
		loaded = AudioStreamWAV.load_from_file(path)
	elif path.ends_with(".mp3") and FileAccess.file_exists(path):
		loaded = AudioStreamMP3.load_from_file(path)
	if loaded != null:
		_stream_cache[path] = loaded
		return loaded
	return null
