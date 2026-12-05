# RIFTBOUND

**RIFTBOUND** là tựa game hành động bắn súng góc nhìn từ trên xuống (*top-down action roguelike*) hỗ trợ **Chơi đơn (Solo)** và **Co-op 2 người qua mạng LAN**, được phát triển bằng **Godot Engine 4.7** (GDScript).

Người chơi vào vai chiến binh thám hiểm **Nova** đột kích vào **Trạm Lò Phản Ứng Bị Bỏ Hoang Asterion** qua 3 tầng dungeon được sinh bán ngẫu nhiên, thu thập vũ khí & module nâng cấp, giải mã các nhật ký dữ liệu (*Data Logs*), đánh bại **Rift Guardian** tại Khu Lõi và phong ấn **Thiết bị Rift**.

---

## Tính năng chính

- **Dungeon 3 tầng bán ngẫu nhiên (5–7 phòng/tầng):**
  - **Tầng 1 — Khu Tiếp Cận**
  - **Tầng 2 — Khu Nghiên Cứu**
  - **Tầng 3 — Khu Lõi Phản Ứng** (Phòng Boss & Thiết bị Rift)
  - Gồm các loại phòng: Spawn, Combat, Elite, Shop, Boss/Exit cùng hệ thống Minimap theo dõi trực tiếp.
- **Hệ thống chiến đấu & trang bị:**
  - **4 vũ khí:** Pistol, Shotgun, Rifle, Burst Rifle.
  - **8 module lắp ghép** theo 4 khe (*Barrel, Magazine, Core, Trigger*) để tùy biến lối chơi.
  - **Kỹ năng cơ động:** Dash né đạn và Pulse Dash gây sát thương năng lượng.
  - **Trạm Shop & tài nguyên:** Thu thập Scrap, HP Cell, Shield Cell và mua nâng cấp trong lượt chơi.
- **Kẻ địch đa dạng & Boss 3 phase:**
  - Melee Drone, Ranger Drone, Brute Golem, biến thể Elite và Boss **Rift Guardian** nhiều giai đoạn.
- **Cốt truyện & Lưu tiến trình:**
  - 3 **Data Logs** nằm rải rác trên các tầng, lưu vào **Lore Codex**.
  - Lưu cài đặt người dùng độc lập (âm lượng Master/BGM/SFX, rung màn hình, toàn màn hình).
- **Chơi đơn & Co-op 2 người (ENet UDP):**
  - Hỗ trợ tạo phòng Host / tham gia theo IP LAN, tham gia trễ (*late-join sync*) và chuyển quyền Host (*host migration*).
- **Chế độ Toàn màn hình mặc định:**
  - Khởi chạy toàn màn hình, hỗ trợ chuyển đổi nhanh giữa toàn màn hình và cửa sổ bằng `F11` hoặc `Alt + Enter`.

---

## Yêu cầu hệ thống

- **Hệ điều hành:** Windows 10/11 (64-bit) hoặc Linux (64-bit).
- **Chạy từ mã nguồn:** [Godot Engine 4.7.2 (Standard / GDScript)](https://godotengine.org/download/) trở lên.
- **Đồ họa:** GPU hỗ trợ Vulkan / Direct3D 12 (Godot Forward Plus).

---

## Hướng dẫn cài đặt & khởi chạy

### Cách 1: Chạy trực tiếp bản build Windows (`.exe`)

1. Tải hoặc sử dụng file `Riftbound.exe` (đã tích hợp sẵn `.pck`, không cần cài thêm thư viện).
   - Nếu tự export từ mã nguồn, file đầu ra mặc định nằm tại `builds/windows/Riftbound.exe`.
2. Nhấp đúp `Riftbound.exe` để vào game ngay ở chế độ toàn màn hình.

### Cách 2: Chạy từ mã nguồn bằng Godot Editor

1. Clone repository:
   ```bash
   git clone https://github.com/phuvi301/riftbound.git
   cd riftbound
   ```
2. Mở **Godot Engine 4.7.2** → chọn **Import** → chọn file `project.godot` trong thư mục dự án.
3. Nhấn **F5** (hoặc nút **Play**) để khởi chạy scene chính `res://scenes/levels/riftbound_complete_map.tscn`.

### Export bản build độc lập

Dự án đã cấu hình sẵn `export_presets.cfg` với 2 preset (`Windows Desktop` và `Linux`, bật `embed_pck = true`):

1. Trong Godot Editor, vào **Editor → Manage Export Templates** và tải template cho bản `4.7.2.stable` (nếu chưa cài).
2. Vào **Project → Export...** → chọn **Windows Desktop** → **Export Project...** để xuất `builds/windows/Riftbound.exe` (hoặc dùng dòng lệnh):
   ```bash
   Godot.exe --headless --path . --export-release "Windows Desktop" "builds/windows/Riftbound.exe"
   ```

### Build & Phát hành tự động bằng GitHub Actions (CI/CD)

Workflow `.github/workflows/release.yml` tự động cài Godot `4.7.2-stable`, export bản **Windows** và **Linux**, kiểm thử headless, nén thành file `.zip` (`Riftbound-Windows-x86_64.zip`, `Riftbound-Linux-x86_64.zip`) kèm `SHA256SUMS.txt` và đăng lên **GitHub Releases**:

- **Tự động khi đẩy tag phiên bản (`v*`):**
  ```bash
  git tag v1.0.0
  git push origin v1.0.0
  ```
- **Chạy thủ công trên GitHub:** Vào tab **Actions** → chọn **Build & Release RIFTBOUND** → **Run workflow**:
  - Nhập `release_tag` (vd: `v1.0.0`) để tạo/cập nhật GitHub Release ngay.
  - Để trống `release_tag` nếu chỉ muốn build thử và tải file `.zip` ở mục **Artifacts**.

---

## Hướng dẫn điều khiển

| Phím | Chức năng |
| :--- | :--- |
| `W` `A` `S` `D` | Di chuyển |
| `Chuột` / `Chuột trái` | Ngắm và bắn |
| `1` – `4` / `Cuộn chuột` | Đổi vũ khí |
| `R` | Nạp đạn |
| `Space` | Dash (lướt né đạn) |
| `Q` | Pulse Dash (kỹ năng lướt gây sát thương) |
| `Tab` | Mở kho đồ & lắp/gỡ Module |
| `E` | Tương tác (Shop, Data Log, Thang máy, Thiết bị Rift) |
| `M` | Mở rộng / thu gọn Minimap |
| `F11` / `Alt + Enter` | Bật / tắt Toàn màn hình (Fullscreen) |
| `ESC` | Mở / đóng Menu tạm dừng |

---

## Hướng dẫn chơi

### Chế độ Chơi đơn (Solo)

1. Tại **Main Menu**, chọn **CHƠI ĐƠN (SOLO RUN)**.
2. Khám phá từng phòng trên **Tầng 1** và **Tầng 2**:
   - Tiêu diệt toàn bộ kẻ địch để mở khóa cửa phòng chiến đấu và nhận Scrap / vật phẩm.
   - Ghé **Trạm Shop** (`E`) để mua vũ khí, module hoặc vật phẩm hồi phục, sau đó nhấn `Tab` để gắn module vào súng.
   - Tương tác với **Data Log Terminal** (`E`) để mở khóa cốt truyện trong Codex.
   - Tìm phòng **Thang máy** (`E`) để xuống tầng tiếp theo.
3. Tại **Tầng 3 (Khu Lõi Phản Ứng)**, tiến vào phòng Boss hạ gục **Rift Guardian**, sau đó nhấn `E` tại **Thiết bị Rift** để phong ấn và giành chiến thắng.

### Chế độ Co-op 2 người (LAN / Localhost)

- **Người chơi 1 (Host):**
  1. Chọn **PHÒNG CHỜ CO-OP (LOBBY)** → nhấn **Mở phòng Host (P1)** (mặc định cổng `7777` UDP).
  2. Nhấn **SẴN SÀNG**. Khi người chơi 2 đã vào và sẵn sàng, nhấn **BẮT ĐẦU CHUYẾN ĐI**.
- **Người chơi 2 (Client):**
  1. Chọn **PHÒNG CHỜ CO-OP (LOBBY)**.
  2. Nhập IP của Host (`127.0.0.1` nếu chạy 2 cửa sổ trên cùng máy, hoặc IPv4 LAN như `192.168.1.x` khi chơi 2 máy cùng mạng).
  3. Nhấn **Tham gia (P2)** → nhấn **SẴN SÀNG**.

---

## Cấu trúc thư mục chính

```text
riftbound/
├── assets/          # Sprite, tileset, font và âm thanh (BGM/SFX)
├── resources/       # Dữ liệu vũ khí, module, kẻ địch, tileset và UI theme (.tres)
├── scenes/
│   ├── levels/      # Scene chính hoàn chỉnh (riftbound_complete_map.tscn)
│   ├── rooms/       # Prefab phòng Spawn, Combat, Elite, Shop, Boss
│   ├── player/      # Nhân vật Nova và đạn
│   ├── enemies/     # Drone, Golem, Elite, Boss Guardian
│   └── ui/          # MainMenu, Lobby, PauseMenu, Settings, HUD, Minimap, Shop
├── scripts/         # Mã nguồn GDScript tương ứng với từng hệ thống
├── export_presets.cfg
└── project.godot
```

---

## Credits & Bản quyền Asset

- **Âm thanh SFX (`ui_click.wav` / `Menu.wav`, `gun_shot.wav` / `Shoot.wav`, `coin_collect.wav` / `CoinCollect.wav`):** **3booodpro** — [3booodpro's First Asset (itch.io)](https://3boood-pro.itch.io/3booodpros-first-asset)
- **Font chữ (`ChakraPetch-Medium.ttf`, `ChakraPetch-Bold.ttf`):** SIL Open Font License 1.1 (`assets/fonts/OFL.txt`)

