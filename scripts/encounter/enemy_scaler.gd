class_name EnemyScaler
extends RefCounted
## Cân bằng chỉ số enemy theo tầng (Floor 1-3+) và số người chơi co-op (1-4+).
## Gọi `EnemyScaler.apply_scaling(enemy, floor_num, player_count)` SAU `add_child(enemy)`
## (sau khi BaseEnemy._ready() đã áp EnemyStats và hệ số Elite).

## Hệ số theo tầng: floor_num -> {hp, damage, speed}.
const FLOOR_CURVE := {
	1: {"hp": 1.0, "damage": 1.0, "speed": 1.0},
	2: {"hp": 1.35, "damage": 1.2, "speed": 1.08},
	3: {"hp": 1.75, "damage": 1.45, "speed": 1.15},
}

## Hệ số co-op theo số người chơi: player_count -> {hp, damage, speed}.
const COOP_CURVE := {
	1: {"hp": 1.0, "damage": 1.0, "speed": 1.0},
	2: {"hp": 1.5, "damage": 1.1, "speed": 1.0},
	3: {"hp": 2.0, "damage": 1.2, "speed": 1.05},
	4: {"hp": 2.5, "damage": 1.3, "speed": 1.05},
}

const MAX_SPEED_MULT: float = 1.5
const _META_SCALED := &"_enemy_scaler_applied"


## Trả về hệ số riêng theo tầng (`{"hp", "damage", "speed"}`).
static func get_floor_multipliers(floor_num: int) -> Dictionary:
	var f := maxi(floor_num, 1)
	if FLOOR_CURVE.has(f):
		return FLOOR_CURVE[f].duplicate()
	# Tầng > 3: tăng tuyến tính, giới hạn tốc độ để tránh quá nhanh.
	var extra := float(f - 3)
	return {
		"hp": 1.75 + 0.4 * extra,
		"damage": 1.45 + 0.25 * extra,
		"speed": minf(1.15 + 0.05 * extra, MAX_SPEED_MULT),
	}


## Trả về hệ số riêng theo số người chơi co-op (`{"hp", "damage", "speed"}`).
static func get_coop_multipliers(player_count: int) -> Dictionary:
	var p := maxi(player_count, 1)
	if COOP_CURVE.has(p):
		return COOP_CURVE[p].duplicate()
	var extra := float(p - 1)
	return {
		"hp": 1.0 + 0.5 * extra,
		"damage": 1.0 + 0.1 * extra,
		"speed": 1.05,
	}


## Trả về tổng hệ số sau khi nhân cả tầng và co-op (`{"hp", "damage", "speed"}`).
static func get_multipliers(floor_num: int = 1, player_count: int = 1) -> Dictionary:
	var fm := get_floor_multipliers(floor_num)
	var cm := get_coop_multipliers(player_count)
	return {
		"hp": float(fm["hp"]) * float(cm["hp"]),
		"damage": float(fm["damage"]) * float(cm["damage"]),
		"speed": minf(float(fm["speed"]) * float(cm["speed"]), MAX_SPEED_MULT),
	}


## Áp dụng scaling HP, sát thương và tốc độ lên một BaseEnemy (gọi sau add_child).
## Tự chống áp dụng trùng nếu gọi nhiều lần trên cùng một enemy.
static func apply_scaling(enemy: BaseEnemy, floor_num: int = 1, player_count: int = 1) -> void:
	if enemy == null or not is_instance_valid(enemy):
		return
	if enemy.get_meta(_META_SCALED, false):
		return
	enemy.set_meta(_META_SCALED, true)

	var mult := get_multipliers(floor_num, player_count)
	var hp_mult: float = mult["hp"]
	var dmg_mult: float = mult["damage"]
	var spd_mult: float = mult["speed"]

	if is_equal_approx(hp_mult, 1.0) and is_equal_approx(dmg_mult, 1.0) and is_equal_approx(spd_mult, 1.0):
		return

	enemy.max_health = maxf(1.0, roundf(enemy.max_health * hp_mult))
	enemy.attack_damage = maxf(1.0, roundf(enemy.attack_damage * dmg_mult * 10.0) / 10.0)
	enemy.move_speed = maxf(10.0, enemy.move_speed * spd_mult)

	if enemy.nav_agent != null:
		enemy.nav_agent.max_speed = enemy.move_speed

	if enemy.damageable != null:
		enemy.damageable.max_hp = enemy.max_health
		enemy.damageable.current_hp = enemy.max_health
		enemy.damageable.hp_changed.emit(enemy.damageable.current_hp, enemy.damageable.max_hp)
