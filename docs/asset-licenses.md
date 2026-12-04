# Danh mục Asset & Giấy phép (M5 — Riftbound)

Tài liệu ghi nhận nguồn gốc, định dạng và giấy phép của toàn bộ tài nguyên hình ảnh và âm thanh hiện có trong `assets/` phục vụ nghiệm thu M5.

## 1. Spritesheet Enemy 8 Hướng (Phần B — Riftbound Tech)

Toàn bộ 5 loại enemy dùng bộ spritesheet 8 hướng (`S, SW, W, NW, N, NE, E, SE`) đặt tại `assets/sprites/enemies/<tên_enemy>/` cùng tệp chỉ mục `assets/sprites/enemies/sheet-index.json`, dựng theo bảng màu Riftbound Tech từng enemy (tạo bằng Codex ImageGen, lắp ghép pose-sheet và hoàn thiện lưới pixel cục bộ). Các asset bên thứ ba (như pack *Tech Dungeon* trên itch.io) chỉ dùng làm tham khảo phong cách, không sao chép hay trace pixel.

| Enemy | Đường dẫn trong `assets/sprites/enemies/` | Kích thước ô / Logical | Số frame mỗi hướng | Nguồn & Giấy phép |
|---|---|---|---|---|
| Melee Drone (`melee`) | `melee_drone/melee_idle.png`<br>`melee_drone/melee_move.png`<br>`melee_drone/melee_attack.png`<br>`melee_drone/melee_death.png` | 96×96 px (`pixelBlockSize = 2`, logical 48×48) | idle 4, move 6, attack 6, death 6 | Tài sản gốc của dự án Riftbound (AI-assisted + hoàn thiện cục bộ, Project Original) |
| Ranger Drone (`ranger`) | `ranger_drone/ranger_idle.png`<br>`ranger_drone/ranger_move.png`<br>`ranger_drone/ranger_attack.png`<br>`ranger_drone/ranger_death.png` | 96×96 px (`pixelBlockSize = 2`, logical 48×48) | idle 4, move 6, attack 8, death 8 | Tài sản gốc của dự án Riftbound (AI-assisted + hoàn thiện cục bộ, Project Original) |
| Brute Golem (`golem`) | `brute_golem/golem_idle.png`<br>`brute_golem/golem_move.png`<br>`brute_golem/golem_attack.png`<br>`brute_golem/golem_death.png` | 320×320 px (`pixelBlockSize = 4`, logical 80×80) | idle 6, move 8, attack 10, death 10 | Tài sản gốc của dự án Riftbound (AI-assisted + hoàn thiện cục bộ, Project Original) |
| Elite Enemy (`elite`) | `elite/elite_idle.png`<br>`elite/elite_move.png`<br>`elite/elite_attack_claw_combo.png`<br>`elite/elite_attack_core_burst.png`<br>`elite/elite_death.png` | 320×320 px (`pixelBlockSize = 4`, logical 80×80) | idle 6, move 8, claw_combo 8, core_burst 8, death 8 | Tài sản gốc của dự án Riftbound (AI-assisted + hoàn thiện cục bộ, Project Original) |
| Guardian Boss (`boss`) | `guardian/boss_idle.png`<br>`guardian/boss_move.png`<br>`guardian/boss_attack_bullet_ring.png`<br>`guardian/boss_attack_line_dash.png`<br>`guardian/boss_attack_summon_drones.png`<br>`guardian/boss_death.png` | 384×384 px (`pixelBlockSize = 4`, logical 96×96) | idle 6, move 8, bullet_ring 10, line_dash 10, summon_drones 10, death 12 | Tài sản gốc của dự án Riftbound (AI-assisted + hoàn thiện cục bộ, Project Original) |
| Metadata chỉ mục | `sheet-index.json` | JSON (`directionOrder`, `cellSize`, `anchor`, `phases`) | — | Tài sản gốc của dự án Riftbound |

## 2. Sprite Đạn địch (Phần B — Aseprite)

| Asset | Đường dẫn | Kích thước / Bố cục | Nguồn & Tác giả | Giấy phép |
|---|---|---|---|---|
| Enemy Bolt (sheet + nguồn) | `assets/sprites/projectiles/enemy_bolt/enemy_bolt_sheet.png`<br>`assets/sprites/projectiles/enemy_bolt/enemy_bolt.aseprite` | 48×24 px (4×2 ô, 12×12/frame) | Tự vẽ mới bằng Aseprite (nhóm Riftbound — Phần B) | Tài sản gốc của dự án (Project Original / All Rights Reserved) |

## 3. Sprite Nhân vật & Vũ khí (Phần A)

| Asset | Đường dẫn | Kích thước | Nguồn & Tác giả | Giấy phép |
|---|---|---|---|---|
| Nova (nhân vật chính) | `assets/sprites/player/nova_base.png` | 32×32 px | Nhóm Riftbound — Phần A (tài sản dự án) | Tài sản gốc của dự án (Project Original / All Rights Reserved) |
| Pistol | `assets/sprites/weapons/pistol.png` | 32×32 px | Nhóm Riftbound — Phần A (tài sản dự án) | Tài sản gốc của dự án (Project Original / All Rights Reserved) |
| Rifle | `assets/sprites/weapons/rifle.png` | 32×32 px | Nhóm Riftbound — Phần A (tài sản dự án) | Tài sản gốc của dự án (Project Original / All Rights Reserved) |
| Burst Rifle | `assets/sprites/weapons/burst_rifle.png` | 32×32 px | Nhóm Riftbound — Phần A (tài sản dự án) | Tài sản gốc của dự án (Project Original / All Rights Reserved) |
| Shotgun | `assets/sprites/weapons/shotgun.png` | 32×32 px | Nhóm Riftbound — Phần A (tài sản dự án) | Tài sản gốc của dự án (Project Original / All Rights Reserved) |

## 4. Âm thanh (SFX) & Hiệu ứng (VFX)

- **VFX enemy:** Sinh thủ tục bằng code trong `scripts/enemies/enemy_feedback.gd` (`EnemyFeedback`: hit flash, telegraph pulse, `CPUParticles2D` death burst và fade-out) — không dùng texture ngoài.
- **SFX enemy:** Đã có sẵn các hook `sfx_attack`, `sfx_hit`, `sfx_death` trên `EnemyFeedback` (tự bỏ qua an toàn khi chưa gán `AudioStream`). Hiện chưa có tệp âm thanh bên thứ ba nào được thêm vào `assets/audio/`. Khi bổ sung SFX (CC0 / Freesound / tự tạo bằng jsfxr/bfxr), ghi rõ đường dẫn, tác giả và đường link giấy phép vào bảng dưới đây:

| Asset | Đường dẫn | Nguồn & Tác giả | Giấy phép |
|---|---|---|---|
| *(Chưa có tệp âm thanh ngoài)* | — | — | — |

## 5. Ghi chú tuân thủ

- Không sử dụng tài nguyên có bản quyền hạn chế hoặc không rõ nguồn gốc trong repo.
- `assets/sprites/projectiles/enemy_bolt/enemy_bolt.aseprite` giữ kèm file PNG để tiện chỉnh sửa.
