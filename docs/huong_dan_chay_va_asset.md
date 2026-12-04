# Hướng dẫn chạy, kết nối Co-op & Nguồn Asset (M5 - Người C)

## 1. Hướng dẫn điều khiển (Dưới 2 phút làm quen)
* **WASD:** Di chuyển nhân vật Nova
* **Chuột & Chuột trái:** Ngắm và bắn vũ khí
* **Space:** Dash (lướt né đạn)
* **R:** Nạp đạn
* **E:** Tương tác (Mở trạm Data Log, Kích hoạt Thang máy chuyển tầng, Phong ấn Rift)
* **M:** Mở rộng / Thu nhỏ bản đồ Minimap
* **ESC:** Mở Menu tạm dừng (Codex, Cài đặt, Chơi lại, Về Menu)
* **F1:** Bật / Tắt bảng điều khiển kiểm thử mạng & cheat

---

## 2. Hướng dẫn chạy & kết nối Co-op 2 máy

### Chế độ Chơi đơn (Solo)
1. Mở game (`Riftbound.exe` hoặc chạy scene `res://scenes/test/test_m3_c.tscn` / `res://scenes/ui/main_menu.tscn`).
2. Chọn **CHƠI ĐƠN (SOLO RUN)**. Phiên chơi chạy hoàn toàn cục bộ, không mở cổng mạng.

### Chế độ Co-op 2 người (LAN / Localhost)
* **Máy 1 (Host):**
  1. Chọn **PHÒNG CHỜ CO-OP (LOBBY)** $\rightarrow$ Nhấn **Mở phòng Host (P1)** (cổng mặc định `7777` UDP).
  2. Nhấn **SẴN SÀNG**. Khi Client đã vào và sẵn sàng, nhấn **BẮT ĐẦU CHUYẾN ĐI**.
* **Máy 2 (Client):**
  1. Chọn **PHÒNG CHỜ CO-OP (LOBBY)**.
  2. Nhập địa chỉ IP của Host (`127.0.0.1` nếu chạy 2 cửa sổ trên cùng máy, hoặc IPv4 LAN như `192.168.1.x` nếu chạy 2 máy khác nhau).
  3. Nhấn **Tham gia (P2)** $\rightarrow$ Nhấn **SẴN SÀNG**.
  4. *(Nếu Host đã vào trận trước, Client vẫn có thể tham gia trễ và sẽ tự đồng bộ tầng, quái và dịch chuyển đến cạnh Host).*

---

## 3. Hướng dẫn Export Build Windows & Linux
Dự án đã cấu hình sẵn [export_presets.cfg](../export_presets.cfg) với 2 preset:
1. Mở **Project $\rightarrow$ Export...** trong Godot 4 Editor.
2. Chọn **Windows Desktop** $\rightarrow$ **Export Project...** để xuất `builds/windows/Riftbound.exe` (đã bật `embed_pck = true`, chỉ cần gửi 1 file `.exe` duy nhất).
3. Chọn **Linux** $\rightarrow$ **Export Project...** để xuất `builds/linux/Riftbound.x86_64` (trên Linux nhớ `chmod +x Riftbound.x86_64` trước khi chạy).

---

## 4. Kiểm thử mục tiêu 60 FPS
* Cấu hình mục tiêu: Viewport `1280x720`, `Forward Plus`, không sử dụng shader nặng trong phòng mẫu.
* Minimap vẽ trực tiếp bằng `Control._draw()`, âm thanh dùng pool 6 `AudioStreamPlayer` tái sử dụng, toàn bộ node phòng tầng cũ được giải phóng bằng `queue_free()` khi chuyển tầng.
* Cách kiểm tra trực tiếp: Bật **Debugger $\rightarrow$ Monitors $\rightarrow$ FPS** trong Godot Editor khi chạy Co-op 2 cửa sổ trên máy thử nghiệm.

---

## 5. Nguồn và Giấy phép Asset (Phần C)

| Hạng mục | Đường dẫn | Nguồn / Giấy phép |
| :--- | :--- | :--- |
| BGM Menu (`bgm_menu.wav`) | `assets/audio/bgm/bgm_menu.wav` | Tự tổng hợp bằng script Python PCM (`CC0` / Nội bộ dự án) |
| BGM Dungeon (`bgm_dungeon.wav`) | `assets/audio/bgm/bgm_dungeon.wav` | Tự tổng hợp bằng script Python PCM (`CC0` / Nội bộ dự án) |
| BGM Khu Lõi/Boss (`bgm_boss.wav`) | `assets/audio/bgm/bgm_boss.wav` | Tự tổng hợp bằng script Python PCM (`CC0` / Nội bộ dự án) |
| SFX UI Click (`ui_click.wav`) | `assets/audio/sfx/ui_click.wav` | Tự tổng hợp bằng script Python PCM (`CC0` / Nội bộ dự án) |
| SFX Mở/Khóa cửa (`door_open.wav`, `door_lock.wav`) | `assets/audio/sfx/door_*.wav` | Tự tổng hợp bằng script Python PCM (`CC0` / Nội bộ dự án) |
| SFX Thang máy (`elevator.wav`) | `assets/audio/sfx/elevator.wav` | Tự tổng hợp bằng script Python PCM (`CC0` / Nội bộ dự án) |
| SFX Data Log (`data_log.wav`) | `assets/audio/sfx/data_log.wav` | Tự tổng hợp bằng script Python PCM (`CC0` / Nội bộ dự án) |
| SFX Phong ấn Rift (`rift_seal.wav`) | `assets/audio/sfx/rift_seal.wav` | Tự tổng hợp bằng script Python PCM (`CC0` / Nội bộ dự án) |
| Môi trường phòng & UI | `scenes/rooms/`, `scenes/ui/`, `scenes/lore/` | Tự thiết kế bằng node hình học Godot (`CC0` / Nội bộ dự án) |
