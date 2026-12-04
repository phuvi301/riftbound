# Kế hoạch hiện thực phần B (Enemy, Guardian, Encounter)

Ghi lại từ session trước (20–21/11/2026), nguồn nhiệm vụ: `LTG/tasks/phan-cong-cong-viec.md`.
Dự án: Godot 4.7, GDScript, thụt lề bằng tab. Branch làm việc: `Vinh`. Contract sát thương xem `docs/damage-convention.md`.

## Mốc thời gian

| Hạn | Việc |
|---|---|
| 20/11 | Bước 0 (quy ước sát thương), Bước 1 (arena test). Gửi ghi chú cho A và C |
| 22/11 (M2) | Bước 2, Melee và Ranger, Encounter cơ bản, Guardian bản đầu (một chiêu), thử trên hai máy |
| 26/11 (M3) | Brute, Elite, Guardian đủ 3 phase, prefab phòng, độ khó theo tầng, tín hiệu dọn phòng và Boss chết chuẩn |
| 30/11 (M4) | Sửa lệch mạng: AI, mục tiêu, spawn/despawn, HP, phase Boss |
| 03/12 (M5) | Sprite, telegraph, VFX/SFX, cân bằng, kiểm tra enemy kẹt tường |
| 05/12 (M6) | Chốt. Xử lý lỗi kẹt phòng, Boss không hạ được, encounter không báo hoàn tất |
| 06/12 | Rà phần của C: dungeon, đường đi, Data Logs, Rift, thắng/thua, kết nối |

## Các bước

### Bước 0: Quy ước sát thương và chết — XONG
- Dùng contract `Damageable` của A (hit là Dictionary, `team` là StringName), bỏ `HitData`/`HealthComponent` tự làm.
- Layer: 1 Environment, 2 Player, 3 Enemy, 4 PlayerProjectile, 5 EnemyProjectile, 6 Pickup. Không thêm layer.
- Enemy: `collision_layer = 4`, `collision_mask = 1`. Đạn địch: layer 16, mask 3.
- `docs/damage-convention.md` đã viết lại theo contract thật.

### Bước 1: Arena test — XONG (đã đổi hướng)
- Ban đầu dựng `enemy_arena.tscn` riêng (FakeTarget, phím F1–F4), sau đó người dùng yêu cầu quay về arena của A.
- Hiện tại: `scenes/test/test_arena_a.tscn` có thêm `NavigationRegion2D` (gắn `scripts/test/arena_nav_bake.gd`, bake lúc chạy), `SpawnPoints/Spawn1..6`, container `Enemies`, group `nav_obstacles` cho 2 cột. Nova của A là mục tiêu thật.

### Bước 2: FSM và điều hướng cho BaseEnemy — XONG (chưa chạy thử trong Godot)
- `State { IDLE, CHASE, ATTACK, RECOVER, STUNNED, DEAD }`.
- Tìm mục tiêu bằng truy vấn vật lý layer Player (vì Nova chưa vào group `players`), bỏ qua mục tiêu đã chết. Có raycast tầm nhìn.
- `NavigationAgent2D` cập nhật mỗi 0,25 s, fallback đi thẳng nếu chưa có navmesh. Knockback đọc từ `hit_info`.
- Hook cho lớp con: `_perform_attack()`, `_on_state_entered()`, `BaseEnemy.next_hit_id()`.
- Còn thiếu: Resource `EnemyStats` (`.tres`), `avoidance_enabled` giữa các enemy.

### Bước 3: Ba quái thường và Elite — XONG (đã test headless, chưa test bằng tay trong editor)
- **Melee Drone** (`melee_drone.gd`, đã `extends BaseEnemy`): đánh cận chiến thật qua `AttackHitbox` (Area2D, `disabled` mặc định, bật trong cửa sổ đòn, mask Player), `hit_id` mới mỗi đòn. Tạo `melee_drone.tscn` kế thừa `base_enemy.tscn` (nhớ Make Unique shape).
- **Ranger Drone**: giữ khoảng cách (lùi nếu trong `min_range`, tiến nếu ngoài `max_range`), bắn loạt 3 viên rồi nghỉ, đổi vị trí khi bị áp sát. Tạo `enemy_projectile.tscn` (Area2D, layer 16, mask 3, tự hủy khi chạm tường hoặc hết giờ).
- **Brute Golem**: chậm, máu và giáp cao. Đòn lao: telegraph 0,6–0,8 s, dash theo hướng đã khóa, recover (choáng nhẹ).
- **Elite**: không tạo lớp mới, dùng cờ `is_elite` hoặc `EnemyStats` mạnh hơn kèm `modulate`/viền.

### Bước 4: Encounter — XONG (test headless đạt; test tay F1 trong arena và thử hai máy: chưa)
`scripts/encounter/encounter.gd`:
- `@export var waves: Array[WaveData]` (`WaveData` = danh sách `{scene, count}`).
- `start()` spawn đợt đầu tại `Marker2D`, kiểm tra cách người chơi tối thiểu N pixel.
- Theo dõi `BaseEnemy.died`; hết đợt thì spawn đợt kế; hết đợt cuối phát `encounter_cleared(result: Dictionary)` (loại phòng, số enemy bị hạ, có Elite/Boss không).
- Signal cho C: `lock_requested`, `unlock_requested`. C gọi `start()` khi người chơi vào phòng.

### Bước 5: Guardian (Boss 3 phase) — CHƯA LÀM
`scripts/enemies/guardian/guardian.gd`, `extends BaseEnemy`:
- Phase theo ngưỡng HP 100–66–33–0%. Qua ngưỡng thì vào trạng thái chuyển phase (bất tử ngắn) và phát `phase_changed(n)`.
- Chiêu: vòng đạn (N viên, xoay lệch giữa các đợt), lao thẳng có telegraph, gọi drone (giới hạn số sống).
- Mỗi phase tăng tốc độ ra chiêu hoặc thêm chiêu, dùng bảng pattern theo phase.
- Chết phát `boss_defeated` (C dùng mở khóa Rift). Có hàm `debug_next_phase()` và vào group `"bosses"`.

### Bước 6: Prefab phòng chiến đấu — CHƯA LÀM
`scenes/rooms/combat_room.tscn`, `elite_room.tscn`, `boss_room.tscn`: tường, vật cản, tuyến né đạn, `Marker2D` spawn, điểm gắn cửa. Hỏi C kích thước grid và palette.

### Bước 7: Đồng bộ mạng (co-op) — CHƯA LÀM
Host-authoritative: chỉ host chạy AI, chọn mục tiêu, spawn, nhận damage, chuyển phase. Dùng `MultiplayerSpawner` cho enemy, `MultiplayerSynchronizer` cho `position`, `current_health`, `state`. Mọi hit đi qua host, kết quả encounter chỉ phát từ host.

### Bước 8: Asset, SFX, cân bằng — CHƯA LÀM
- Placeholder hình khối màu trước (Melee đỏ, Ranger xanh, Brute tím), sprite thật sau bằng Aseprite MCP. Kích thước gợi ý: drone 24–32 px, Brute 48 px, Guardian 96–128 px, đạn 8 px.
- Spritesheet xuất vào `assets/sprites/enemies/<tên>/`. Ghi nguồn và giấy phép asset (yêu cầu M5).
- SFX: tấn công, bị đánh, chết, chuyển phase (cả nhóm cần 12–18 SFX).
- Cân bằng: `EnemyStats`, hệ số co-op (ví dụ HP x1,5), độ khó theo tầng, phối hợp với A.

## Việc cần thống nhất với người khác
- **A:** định dạng `result` của `encounter_cleared` để trao thưởng; layer 5 mask 3 cho đạn địch.
- **C:** tên signal `lock_requested`, `unlock_requested`, `encounter_cleared`, `boss_defeated`; kích thước grid và palette; cách C gọi `encounter.start()`.

## Nghiệm thu phần B
- Arena chạy độc lập, mọi enemy và Boss kiểm thử được.
- Không có damage lặp ngoài dự kiến, không có enemy kẹt tường.
- Hai máy thấy cùng HP, phase, kết quả encounter; client không tự quyết định damage.
- Không phát `encounter_cleared` hay `boss_defeated` hai lần.

## Lưu ý kỹ thuật / việc tồn đọng
- Chưa chạy thử trong Godot lần nào (máy không có Godot trong PATH): cần mở project, xem Output có lỗi parse, rồi F6 `test_arena_a.tscn`.
- `scenes/test/enemy_arena.tscn` và `scenes/test/fake_target.tscn` là file thừa từ lần dựng arena riêng (script tương ứng đã xóa), nên xóa hoặc kiểm tra lại.
- `test_arena_a.tscn` là file của A, đừng commit thay đổi ngoài ý muốn để tránh conflict khi pull `nam`.
- `project.godot` giữ dòng bật plugin `godot-mcp` (addons/godot-mcp). Server MCP chỉ nạp khi chạy `claude` từ thư mục `riftbound` và mở Godot trước (cổng 9876).
- Chưa commit, chưa push toàn bộ phần B (`addons/`, `docs/`, `scenes/enemies/`, `scripts/enemies/`, `scripts/test/arena_nav_bake.gd`).
