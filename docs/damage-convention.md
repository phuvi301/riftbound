# Quy ước sát thương và chết

Đồng bộ với contract của A (`scripts/components/damageable.gd`, branch `nam`).
B dùng lại đúng contract này, không có hệ thống damage riêng.

## Collision layer (2D Physics, theo `project.godot`)

| # | Giá trị | Tên | Dùng cho |
|---|---|---|---|
| 1 | 1 | Environment | tường, vật cản |
| 2 | 2 | Player | thân Nova |
| 3 | 4 | Enemy | thân enemy |
| 4 | 8 | PlayerProjectile | đạn người chơi (mask 5 = Environment + Enemy) |
| 5 | 16 | EnemyProjectile | đạn địch (B tạo, mask = Environment + Player = 3) |
| 6 | 32 | Pickup | vật phẩm |

- Enemy: `collision_layer = 4`, `collision_mask = 1`.
- Không có layer hurtbox riêng: đạn va thẳng thân (body) rồi tìm node con `Damageable`.

## Nhận sát thương

Đối tượng nhận damage có node con tên **`Damageable`** (class `Damageable`), đặt `team`:
`&"player"` hoặc `&"enemy"`. Cùng team thì bỏ qua.

```gdscript
var hit_info := {
	"amount": 10.0,
	"team": &"enemy",        # team của NGƯỜI GÂY sát thương
	"is_crit": false,
	"hit_id": 123,           # mỗi viên đạn / mỗi lần vung đòn một id riêng; 0 = không chống trùng
	"knockback": Vector2.ZERO,
}
target.get_node("Damageable").take_damage(hit_info)
```

- Công thức: `max(1, amount - armor)`, crit nhân `crit_multiplier`.
- Signal: `damaged(final, hit_info)`, `hp_changed(cur, max)`, `died(hit_info)`.
- `heal()`, `reset_hp()`, `set_temporary_invulnerable()`.

## Phía B

- `BaseEnemy` tự dùng/tạo `Damageable`, vào group `"enemies"`, phát `died(enemy)` và `health_changed`.
- `BaseEnemy.take_hit(hit_info)` để test nhanh.
- Đạn địch / đòn cận chiến: tạo `hit_info` với `team = &"enemy"` và `hit_id` mới mỗi đòn
  (dùng `get_instance_id()` của đạn, hoặc bộ đếm tăng dần cho đòn cận chiến).

## Thông báo chết

- `Damageable.died` rồi `BaseEnemy.died(enemy)`; Encounter lắng nghe `BaseEnemy.died`.
- Guardian phát thêm `boss_defeated` (C dùng để mở khóa Rift).

## Quyền host (co-op)

Chỉ host gọi `take_damage` thật. Client không tự trừ HP.
