# BẢN QUY ƯỚC KỸ THUẬT PHÒNG, MẠNG VÀ TÍN HIỆU (M1 CONTRACT)
**Người phụ trách:** Thành viên C (Khung xương, Dungeon, Mạng & Luồng chơi)  
**Các bên xác nhận:** Thành viên A (Player & Kinh tế), Thành viên B (Enemy & AI)

---

## 1. Quy chuẩn Grid, Kích thước phòng và Mỹ thuật
* **Viewport gốc:** 1280 x 720 (16:9, pixel-art Nearest filter).
* **Tile Grid:** $32 \times 32$ px.
* **Kích thước phòng tiêu chuẩn:** $40 \times 23$ tiles ($1280 \times 736$ px, tương đương 1 màn hình camera).
* **Bề dày tường va chạm:** Tối thiểu 2 tiles ($64$ px) để chống hiện tượng xuyên tường (tunneling) khi dash/knockback.
* **Nhận diện Co-op:**
  * Player 1 (Host): Màu Cyan / Xanh lam (`#00D2FF`).
  * Player 2 (Client): Màu Amber / Cam vàng (`#FF9F00`).

---

## 2. Quy ước Vị trí Cửa & Điểm Neo (Door Anchors)
Mỗi phòng hỗ trợ tối đa 4 hướng cửa chuẩn theo Enum `DoorDirection`:
* `NORTH`: Tọa độ $(x = \text{Center}, y = \text{Top})$
* `SOUTH`: Tọa độ $(x = \text{Center}, y = \text{Bottom})$
* `WEST`:  Tọa độ $(x = \text{Left},   y = \text{Center})$
* `EAST`:  Tọa độ $(x = \text{Right},  y = \text{Center})$

Khi người chơi đi qua cửa hướng `NORTH` của phòng hiện tại, người chơi sẽ xuất hiện tại vị trí trước cửa hướng `SOUTH` của phòng kế tiếp (và ngược lại).

---

## 3. Cấu trúc Signal & Vòng đời Phòng (Room Lifecycle)

### A. Chu kỳ trạng thái (`RoomState` Enum):
1. `UNVISITED`: Phòng khởi tạo, chưa có người chơi đặt chân vào.
2. `ENTERED`: Ít nhất một người chơi bước vào phòng.
3. `COMBAT`: Đang giao tranh. Toàn bộ cửa bị khóa cứng.
4. `CLEARED`: Đã dọn sạch quái/Boss. Cửa mở khóa, hòm thưởng xuất hiện.

### B. Tín hiệu phòng phát ra (`RoomBase` Outputs):
* `player_entered(player: Node2D, room: RoomBase)`: Báo cho Camera focus và Encounter B chuẩn bị.
* `room_state_changed(old_state: RoomState, new_state: RoomState)`: Báo khi trạng thái phòng thay đổi.
* `door_traversed(direction: int, player: Node2D)`: Báo khi người chơi bước qua cửa mở để sang phòng khác.

### C. Tín hiệu phòng nhận vào (Inputs từ A và B):
* `on_encounter_started()` (Gọi bởi B): Khóa tất cả cửa, chuyển state sang `COMBAT`.
* `on_encounter_cleared()` (Gọi bởi B): Mở khóa tất cả cửa, chuyển state sang `CLEARED`.
* `request_spawn_loot()` (C gửi tọa độ `Marker2D` cho A sinh vật phẩm).

---

## 4. Cơ chế Dịch chuyển tức thời vào Combat (Combat Teleport)
* Khi **Host kích hoạt Combat** trong một phòng (bước vào phòng chưa dọn hoặc kích hoạt trigger giao tranh):
  * Host phát lệnh RPC tin cậy (`@rpc("call_local", "reliable")`): `teleport_all_to_room(target_room_id, spawn_offsets)`.
  * Toàn bộ Client ở các phòng khác lập tức được dịch chuyển về vị trí an toàn bên trong phòng combat đang diễn ra.
  * Tránh tình trạng một người chơi bị kẹt bên ngoài cửa khóa hoặc bị chia cắt đội hình khi combat bắt đầu.

---

## 5. Cơ chế Mạng & Chuyển quyền Host khi Host ngắt kết nối (Host Migration)
* **Quyền Host (Host Authority):**
  * Host (Peer ID 1) nắm toàn quyền quyết định về: Trạng thái phòng (`RoomState`), danh sách cửa khóa/mở, sinh dungeon, vị trí spawn và xác thực combat.
  * Client gửi yêu cầu thao tác (Request RPC), Host xác thực và phát lệnh cập nhật (State Sync RPC).
* **Đo lường độ ổn định mạng (Ping & Stability Tracking):**
  * `NetworkManager` định kỳ đo Round-Trip Time (RTT/Ping) và độ trôi dạt (Jitter) của từng Client qua heartbeat/ping.
  * Mỗi Client tính điểm ổn định: $\text{Score} = \text{AvgPing} + (\text{Jitter} \times 2)$. Điểm càng thấp, mạng càng ổn định.
* **Quy trình Chuyển quyền Host (Host Migration Protocol):**
  1. Khi Host chủ động thoát (Graceful Exit): Host gửi broadcast chỉ định Client có `Stability Score` tốt nhất làm Host kế nhiệm.
  2. Khi Host mất kết nối đột ngột (Ungraceful Crash/Timeout):
     * Tín hiệu `server_disconnected` được kích hoạt trên tất cả Client còn lại.
     * Các Client so sánh danh sách điểm ổn định đã được đồng bộ gần nhất (hoặc Client có Peer ID nhỏ nhất nếu điểm bằng nhau).
     * Client chiến thắng chuyển đổi sang chế độ Host (`create_server`), nạp lại snapshot trạng thái dungeon hiện tại.
     * Các Client còn lại tự động kết nối lại (`create_client`) tới địa chỉ của Host mới.
     * Nếu chỉ còn lại 1 Client (co-op 2 người), Client đó tự động thăng cấp thành Host tiếp tục phiên chơi đơn mà không mất tiến trình.
