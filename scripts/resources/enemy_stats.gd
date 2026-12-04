class_name EnemyStats
extends Resource
## Chỉ số dữ liệu cho một loại enemy (gắn vào BaseEnemy.stats).

@export var id: StringName = &"enemy"
@export var display_name: String = "Enemy"

@export_group("Stats")
@export var max_health: float = 100.0
@export var armor: float = 0.0
@export var move_speed: float = 100.0

@export_group("AI")
@export var detect_range: float = 250.0
@export var lose_range: float = 350.0
@export var attack_range: float = 30.0
@export var attack_cooldown: float = 1.0
@export var attack_duration: float = 0.3
@export var recover_time: float = 0.4
@export var require_line_of_sight: bool = true

@export_group("Combat")
@export var attack_damage: float = 10.0

@export_group("Avoidance")
@export var avoidance_radius: float = 14.0
