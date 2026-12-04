extends Node
## Trình quản lý cốt truyện & lưu trữ 3 Data Logs độc lập cho Người C (Milestone M3).
## Lưu tách biệt tại user://data_logs.json, không đè lên dữ liệu nâng cấp của A.

signal log_unlocked(log_id: String)

const SAVE_PATH: String = "user://data_logs.json"

const LOG_DATABASE: Dictionary = {
	"log_01": {
		"title": "NHẬT KÝ #01: SỰ CỐ MỞ RIFT",
		"content": "Trạm Asterion ghi nhận dị thường không-thời gian tại Khu Lõi Phản Ứng.\n\nVết nứt Rift mở rộng vượt ngưỡng kiểm soát, phát ra xung bức xạ làm quá tải toàn bộ hệ thống từ trường. Toàn bộ nhân sự khu tiếp cận đã được lệnh sơ tán khẩn cấp."
	},
	"log_02": {
		"title": "NHẬT KÝ #02: DRONE BỊ CHIẾM QUYỀN",
		"content": "Toàn bộ hệ thống AI phòng thủ tầng nghiên cứu đã bị mã độc bức xạ Rift tha hóa.\n\nCác Drone tuần tra và Brute Golem không còn nhận diện được mã nhân viên Frontier. Mọi hành lang đều đã chuyển sang trạng thái báo động đỏ."
	},
	"log_03": {
		"title": "NHẬT KÝ #03: VỤ TẤN CÔNG LÕI & GUARDIAN",
		"content": "Thực thể bảo vệ Guardian đã chiếm giữ hoàn toàn Buồng Lõi. Thiết bị phong ấn Rift chỉ có thể kích hoạt sau khi Guardian bị vô hiệu hóa hoàn toàn.\n\nCảnh báo: Guardian có 3 giai đoạn biến đổi và khả năng triệu hồi Drone tiếp viện!"
	}
}

var unlocked_logs: Dictionary = {
	"log_01": false,
	"log_02": false,
	"log_03": false
}


func _ready() -> void:
	load_logs()


func unlock_log(log_id: String, sync_network: bool = true) -> void:
	if not LOG_DATABASE.has(log_id):
		return

	if not unlocked_logs.get(log_id, false):
		unlocked_logs[log_id] = true
		save_logs()
		log_unlocked.emit(log_id)

	# Đồng bộ mở khóa cho đồng đội trong co-op
	if sync_network and NetworkManager.connection_state != NetworkManager.ConnectionState.DISCONNECTED:
		rpc("_rpc_sync_log_unlock", log_id)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_sync_log_unlock(log_id: String) -> void:
	unlock_log(log_id, false)


func is_log_unlocked(log_id: String) -> bool:
	return unlocked_logs.get(log_id, false)


func get_unlocked_count() -> int:
	var count: int = 0
	for k in unlocked_logs.keys():
		if unlocked_logs[k]:
			count += 1
	return count


func get_log_data(log_id: String) -> Dictionary:
	return LOG_DATABASE.get(log_id, {"title": "Không rõ", "content": ""})


func save_logs() -> void:
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(unlocked_logs, "\t"))
		file.close()


func load_logs() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file:
		var text: String = file.get_as_text()
		file.close()
		var parsed = JSON.parse_string(text)
		if parsed is Dictionary:
			for k in unlocked_logs.keys():
				if parsed.has(k):
					unlocked_logs[k] = bool(parsed[k])
