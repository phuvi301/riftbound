class_name MetaProgression
extends RefCounted
## Lưu và tải tiến trình Data Shards + mở khóa khởi đầu của Thành viên A (tách riêng với LoreManager của C).

const SAVE_PATH: String = "user://meta_progression_a.json"

var data_shards: int = 0
var unlocked_modules: Array[String] = []


func load_data() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var file: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if parsed is Dictionary:
		data_shards = int(parsed.get("data_shards", 0))
		var mods: Variant = parsed.get("unlocked_modules", [])
		unlocked_modules.clear()
		if mods is Array:
			for m: Variant in mods:
				unlocked_modules.append(str(m))


func save_data() -> void:
	var file: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		return
	var payload: Dictionary = {
		"data_shards": data_shards,
		"unlocked_modules": unlocked_modules,
	}
	file.store_string(JSON.stringify(payload, "\t"))


func award_shards_for_run(rooms_cleared: int, victory: bool) -> int:
	var earned: int = maxi(1, rooms_cleared * 2) + (10 if victory else 0)
	data_shards += earned
	save_data()
	return earned


func unlock_module(module_id: String, cost: int) -> bool:
	if module_id in unlocked_modules or data_shards < cost:
		return false
	data_shards -= cost
	unlocked_modules.append(module_id)
	save_data()
	return true
