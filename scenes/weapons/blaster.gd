class_name Blaster
extends Node3D
## Бластер: выпускает мгновенный луч и показывает лазер, вспышку и искры.
## Куда стрелять, решает тот, кто держит оружие.

## Урон одного выстрела.
@export var damage: int = 1
## Пауза между выстрелами в секундах.
@export var fire_interval: float = 0.16
## Дальность в метрах.
@export var max_range: float = 100.0

const LASER_BEAM: PackedScene = preload("res://scenes/weapons/laser_beam.tscn")
const IMPACT: PackedScene = preload("res://scenes/weapons/impact.tscn")
## Стены (слой 1) и точный хитбокс роботов (слой 3). Слой 2 нужен роботам
## только для ходьбы: он круглый и шире модели, по нему не стреляем.
const HIT_LAYERS: int = 1 | 4

var _cooldown: float = 0.0
var _flash_tween: Tween

@onready var _muzzle: Marker3D = $Muzzle
@onready var _flash: Node3D = $Flash


func _ready() -> void:
	_flash.hide()


func _physics_process(delta: float) -> void:
	_cooldown -= delta


func can_shoot() -> bool:
	return _cooldown <= 0.0


## Стреляет из дула в точку aim_point.
## body_point: точка внутри стрелка, exclude: в кого луч не попадает (сам стрелок).
## barrel_tip: откуда рисовать лазер и вспышку. Рука качается на бегу, поэтому
## попадание считаем от неподвижной точки Muzzle, а рисуем от настоящего ствола.
func shoot(aim_point: Vector3, body_point: Vector3, barrel_tip: Vector3, exclude: Array[RID]) -> void:
	_cooldown = fire_interval
	var from: Vector3 = _muzzle.global_position

	# Если дуло просунулось сквозь стену, выстрел должен попасть в эту стену.
	var hit: Dictionary = _cast_ray(body_point, from, exclude)
	if hit:
		from = hit.position
	else:
		var forward: Vector3 = -_muzzle.global_basis.z
		var direction: Vector3 = from.direction_to(aim_point)
		# Цель вплотную или за дулом: стреляем просто вперёд, а не назад.
		if direction.dot(forward) < 0.2:
			direction = forward
		var end: Vector3 = from + direction * max_range
		hit = _cast_ray(from, end, exclude)
		_spawn_beam(barrel_tip, hit.position if hit else end)

	_flash.global_position = barrel_tip
	_show_flash()
	if hit:
		_spawn_impact(hit.position, hit.normal)
		# Урон получает любой объект, у которого есть такой метод.
		if hit.collider.has_method("take_damage"):
			hit.collider.take_damage(damage)


## Невидимый луч: что первым встретится на пути? Пустой словарь — ничего.
func _cast_ray(from: Vector3, to: Vector3, exclude: Array[RID]) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(from, to, HIT_LAYERS)
	query.exclude = exclude
	return get_world_3d().direct_space_state.intersect_ray(query)


func _spawn_beam(from: Vector3, to: Vector3) -> void:
	var beam: LaserBeam = LASER_BEAM.instantiate()
	add_child(beam)
	beam.show_between(from, to)


func _spawn_impact(point: Vector3, normal: Vector3) -> void:
	var impact: Impact = IMPACT.instantiate()
	add_child(impact)
	impact.play(point, normal)


func _show_flash() -> void:
	if _flash_tween:
		_flash_tween.kill()
	_flash.show()
	_flash.rotation.z = randf() * TAU
	_flash_tween = create_tween()
	_flash_tween.tween_interval(0.05)
	_flash_tween.tween_callback(_flash.hide)
