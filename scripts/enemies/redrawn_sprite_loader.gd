class_name RedrawnSpriteLoader
extends RefCounted
## Tải và cache SpriteFrames 8 hướng từ `assets/sprites/enemies/sheet-index.json`.
## Tên animation sinh ra theo dạng `<state>_<dir_lower>` (vd. `idle_s`, `move_ne`, `attack_e`, `death_w`).

const INDEX_PATH := "res://assets/sprites/enemies/sheet-index.json"
const SHEET_DIR := "res://assets/sprites/enemies/"
const DEFAULT_DIRS: PackedStringArray = ["s", "sw", "w", "nw", "n", "ne", "e", "se"]

const DEFAULT_FPS := {
	"idle": 6.0,
	"move": 10.0,
	"death": 10.0,
}
const DEFAULT_ATTACK_FPS: float = 10.0

## Hệ số chuẩn hóa chiều cao hiển thị theo từng state (đo từ bounding-box pixel thực tế so với `idle`).
## Giữ `death = 1.0` để nhân vật đổ xuống tự nhiên mà không bị phóng to.
const STATE_SCALE_FACTORS := {
	"melee": {
		"idle": 1.0,
		"move": 1.113,
		"attack": 1.208,
		"death": 1.0,
	},
	"ranger": {
		"idle": 1.0,
		"move": 1.039,
		"attack": 1.066,
		"death": 1.0,
	},
	"golem": {
		"idle": 1.0,
		"move": 1.026,
		"attack": 1.152,
		"death": 1.0,
	},
	"elite": {
		"idle": 1.0,
		"move": 0.892,
		"attack_claw_combo": 1.045,
		"attack_core_burst": 1.114,
		"death": 1.0,
	},
	"boss": {
		"idle": 1.0,
		"move": 1.043,
		"attack_bullet_ring": 1.284,
		"attack_line_dash": 1.285,
		"attack_summon_drones": 1.285,
		"death": 1.0,
	},
}

static var _index_loaded: bool = false
static var _direction_order: PackedStringArray = DEFAULT_DIRS
static var _sheets_by_enemy: Dictionary = {}        # enemy_key -> Array[Dictionary]
static var _frames_cache: Dictionary = {}           # cache_key -> SpriteFrames
static var _meta_cache: Dictionary = {}             # cache_key -> Dictionary


## Áp SpriteFrames 8 hướng lên AnimatedSprite2D, căn offset từ anchor, chỉnh scale theo pixelBlockSize
## và tắt flip_h. Trả về metadata (cell_size, anchor, pixel_block_size, states -> phases/fps/duration).
static func apply_to_visual(visual: AnimatedSprite2D, enemy_key: String, anim_fps_overrides: Dictionary = {}) -> Dictionary:
	if visual == null or enemy_key.is_empty():
		return {}
	_ensure_index_loaded()
	if not _sheets_by_enemy.has(enemy_key):
		push_warning("RedrawnSpriteLoader: không tìm thấy enemy_key '%s' trong sheet-index.json." % enemy_key)
		return {}

	var cache_key := _make_cache_key(enemy_key, anim_fps_overrides)
	if not _frames_cache.has(cache_key):
		_build_enemy_cache(enemy_key, anim_fps_overrides, cache_key)

	var frames: SpriteFrames = _frames_cache.get(cache_key)
	var meta: Dictionary = _meta_cache.get(cache_key, {})
	if frames == null:
		return {}

	visual.sprite_frames = frames
	visual.centered = true
	visual.flip_h = false
	visual.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	apply_state_transform(visual, meta, &"idle")
	return meta


## Tách tên state gốc từ tên animation có thể kèm hậu tố 8 hướng (vd. `attack_claw_combo_sw` -> `attack_claw_combo`).
static func extract_state_name(anim_or_state_name: StringName) -> String:
	var raw := String(anim_or_state_name)
	if raw.is_empty():
		return ""
	for d in _direction_order:
		var suffix := "_" + d
		if raw.ends_with(suffix) and raw.length() > suffix.length():
			return raw.substr(0, raw.length() - suffix.length())
	return raw


## Trả về `{scale, offset, scale_factor}` chuẩn hóa cho một state hoặc tên animation có hướng.
static func get_state_transform(meta: Dictionary, anim_or_state_name: StringName) -> Dictionary:
	var cell_size: Vector2 = meta.get("cell_size", Vector2.ZERO)
	var anchor: Vector2 = meta.get("anchor", cell_size * 0.5)
	var pixel_block: int = maxi(1, int(meta.get("pixel_block_size", 1)))
	var base_scale := Vector2.ONE / float(pixel_block)
	var base_offset := (cell_size * 0.5) - anchor

	var states: Dictionary = meta.get("states", {})
	var state_name := extract_state_name(anim_or_state_name)
	if states.has(state_name):
		var st: Dictionary = states[state_name]
		return {
			"scale": st.get("scale", base_scale),
			"offset": st.get("offset", base_offset),
			"scale_factor": float(st.get("scale_factor", 1.0)),
		}
	return {
		"scale": base_scale,
		"offset": base_offset,
		"scale_factor": 1.0,
	}


## Áp `visual.scale` và `visual.offset` chuẩn hóa theo state hiện tại (gọi khi đổi animation).
static func apply_state_transform(visual: AnimatedSprite2D, meta: Dictionary, anim_or_state_name: StringName) -> void:
	if visual == null or meta.is_empty():
		return
	var tr := get_state_transform(meta, anim_or_state_name)
	visual.offset = tr["offset"]
	visual.scale = tr["scale"]


## Lấy metadata của enemy_key (không cần truyền AnimatedSprite2D).
static func get_sheet_metadata(enemy_key: String, anim_fps_overrides: Dictionary = {}) -> Dictionary:
	_ensure_index_loaded()
	if not _sheets_by_enemy.has(enemy_key):
		return {}
	var cache_key := _make_cache_key(enemy_key, anim_fps_overrides)
	if not _meta_cache.has(cache_key):
		_build_enemy_cache(enemy_key, anim_fps_overrides, cache_key)
	return _meta_cache.get(cache_key, {})


## Trả về thông tin phase (`first_frame`, `last_frame`, `start_time`, `end_time`) từ metadata.
static func get_phase_window(meta: Dictionary, state_name: String, phase_name: String) -> Dictionary:
	var states: Dictionary = meta.get("states", {})
	if not states.has(state_name):
		return {}
	var phases: Dictionary = states[state_name].get("phases", {})
	return phases.get(phase_name, {})


## Trả về tổng thời lượng (giây) của một state animation từ metadata.
static func get_state_duration(meta: Dictionary, state_name: String) -> float:
	var states: Dictionary = meta.get("states", {})
	if not states.has(state_name):
		return 0.0
	return float(states[state_name].get("duration", 0.0))


static func _ensure_index_loaded() -> void:
	if _index_loaded:
		return
	_index_loaded = true
	if not FileAccess.file_exists(INDEX_PATH):
		push_warning("RedrawnSpriteLoader: không tìm thấy file '%s'." % INDEX_PATH)
		return
	var text := FileAccess.get_file_as_string(INDEX_PATH)
	var parsed: Variant = JSON.parse_string(text)
	if not (parsed is Dictionary):
		push_warning("RedrawnSpriteLoader: JSON không hợp lệ tại '%s'." % INDEX_PATH)
		return
	var data: Dictionary = parsed
	var raw_dirs: Variant = data.get("directionOrder", [])
	if raw_dirs is Array and not raw_dirs.is_empty():
		var dirs := PackedStringArray()
		for d in raw_dirs:
			dirs.append(String(d).to_lower())
		_direction_order = dirs

	var sheets: Variant = data.get("sheets", [])
	if sheets is Array:
		for entry in sheets:
			if not (entry is Dictionary):
				continue
			var enemy_key := String(entry.get("enemy", ""))
			if enemy_key.is_empty():
				continue
			if not _sheets_by_enemy.has(enemy_key):
				_sheets_by_enemy[enemy_key] = []
			(_sheets_by_enemy[enemy_key] as Array).append(entry)


static func _make_cache_key(enemy_key: String, overrides: Dictionary) -> String:
	if overrides.is_empty():
		return enemy_key
	var keys := overrides.keys()
	keys.sort()
	var parts := PackedStringArray([enemy_key])
	for k in keys:
		parts.append("%s=%.3f" % [String(k), float(overrides[k])])
	return "|".join(parts)


static func _default_fps_for_state(state_name: String) -> float:
	if DEFAULT_FPS.has(state_name):
		return float(DEFAULT_FPS[state_name])
	return DEFAULT_ATTACK_FPS


static func _get_state_scale_factor(enemy_key: String, state_name: String) -> float:
	if STATE_SCALE_FACTORS.has(enemy_key):
		var per_enemy: Dictionary = STATE_SCALE_FACTORS[enemy_key]
		if per_enemy.has(state_name):
			return float(per_enemy[state_name])
	return 1.0


static func _build_enemy_cache(enemy_key: String, anim_fps_overrides: Dictionary, cache_key: String) -> void:
	var entries: Array = _sheets_by_enemy.get(enemy_key, [])
	var frames := SpriteFrames.new()
	if frames.has_animation(&"default"):
		frames.remove_animation(&"default")

	var first_cell := Vector2.ZERO
	var first_anchor := Vector2.ZERO
	var first_logical := Vector2.ZERO
	var first_block: int = 1
	var has_first := false
	var states_meta: Dictionary = {}

	for entry_v in entries:
		var entry: Dictionary = entry_v
		var file_name := String(entry.get("file", ""))
		var state_name := String(entry.get("state", ""))
		if file_name.is_empty() or state_name.is_empty():
			continue

		var tex := load(SHEET_DIR + file_name) as Texture2D
		if tex == null:
			push_warning("RedrawnSpriteLoader: không tải được texture '%s'." % (SHEET_DIR + file_name))
			continue

		var cell_arr: Array = entry.get("cellSize", [96, 96])
		var anchor_arr: Array = entry.get("anchor", [cell_arr[0] * 0.5, cell_arr[1] * 0.5])
		var logical_arr: Array = entry.get("logicalCellSize", cell_arr)
		var cell_size := Vector2(float(cell_arr[0]), float(cell_arr[1]))
		var anchor := Vector2(float(anchor_arr[0]), float(anchor_arr[1]))
		var logical_size := Vector2(float(logical_arr[0]), float(logical_arr[1]))
		var pixel_block: int = maxi(1, int(entry.get("pixelBlockSize", 1)))
		if not has_first:
			first_cell = cell_size
			first_anchor = anchor
			first_logical = logical_size
			first_block = pixel_block
			has_first = true

		var frame_count: int = maxi(1, int(entry.get("framesPerDirection", 1)))
		var is_loop: bool = bool(entry.get("loop", false))
		var hold_last: bool = bool(entry.get("holdLastFrame", false))
		var fps: float = float(anim_fps_overrides.get(state_name, _default_fps_for_state(state_name)))
		fps = maxf(fps, 0.1)

		for row in _direction_order.size():
			var dir_name := _direction_order[row]
			var anim_name := StringName("%s_%s" % [state_name, dir_name])
			frames.add_animation(anim_name)
			frames.set_animation_loop(anim_name, is_loop)
			frames.set_animation_speed(anim_name, fps)
			for col in frame_count:
				var atlas := AtlasTexture.new()
				atlas.atlas = tex
				atlas.region = Rect2(
					float(col) * cell_size.x,
					float(row) * cell_size.y,
					cell_size.x,
					cell_size.y
				)
				atlas.filter_clip = true
				frames.add_frame(anim_name, atlas, 1.0)

		var phases_dict: Dictionary = {}
		var raw_phases: Array = entry.get("phases", [])
		for phase_v in raw_phases:
			if not (phase_v is Dictionary):
				continue
			var p: Dictionary = phase_v
			var p_name := String(p.get("name", ""))
			var first_f: int = int(p.get("firstFrame", 1))
			var last_f: int = int(p.get("lastFrame", first_f))
			if p_name.is_empty():
				continue
			phases_dict[p_name] = {
				"name": p_name,
				"first_frame": first_f,
				"last_frame": last_f,
				"start_time": float(first_f - 1) / fps,
				"end_time": float(last_f) / fps,
			}

		var scale_factor := _get_state_scale_factor(enemy_key, state_name)
		var state_scale := (Vector2.ONE / float(pixel_block)) * scale_factor
		var state_offset := (cell_size * 0.5) - anchor
		states_meta[state_name] = {
			"file": file_name,
			"frames_per_direction": frame_count,
			"fps": fps,
			"loop": is_loop,
			"hold_last_frame": hold_last,
			"phases": phases_dict,
			"phases_list": raw_phases,
			"duration": float(frame_count) / fps,
			"scale_factor": scale_factor,
			"scale": state_scale,
			"offset": state_offset,
		}

	_frames_cache[cache_key] = frames
	_meta_cache[cache_key] = {
		"enemy": enemy_key,
		"direction_order": _direction_order,
		"cell_size": first_cell,
		"anchor": first_anchor,
		"logical_cell_size": first_logical,
		"pixel_block_size": first_block,
		"states": states_meta,
	}
