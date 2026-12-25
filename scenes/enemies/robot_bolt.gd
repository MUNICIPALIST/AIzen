class_name RobotBolt
extends Node3D
## Медленный светящийся заряд робота. От него можно увернуться.

## Скорость полёта, метров в секунду.
@export var speed: float = SPEED
## Через сколько метров заряд исчезает.
@export var max_distance: float = 60.0

const SPEED: float = 14.0
const IMPACT: PackedScene = preload("res://scenes/weapons/impact.tscn")

## Стены (слой 1), корпуса роботов (слой 2) и герои (слой 4). Точный хитбокс роботов
## на слое 3 заряд не замечает, иначе застревал бы в щитах своего же робота.
const HIT_LAYERS: int = 1 | 2 | 8

var _direction: Vector3
var _damage: int
var _shooter: RID
var _team: int
var _travelled: float = 0.0
## Кто выстрелил: для экрана смерти.
var shooter_title: String = "Робот"


## body_point: точка внутри робота. Проверяем путь от неё до дула,
## чтобы заряд не появился по другую сторону стены.
func launch(body_point: Vector3, from: Vector3, target: Vector3, damage: int, shooter: RID, team: int = Team.RED) -> void:
	_direction = from.direction_to(target)
	_damage = damage
	_shooter = shooter
	_team = team
	var up: Vector3 = Vector3.RIGHT if absf(_direction.y) > 0.99 else Vector3.UP
	look_at_from_position(from, from + _direction, up)
	reset_physics_interpolation()
	_check_path(body_point, from)


func _physics_process(delta: float) -> void:
	var from: Vector3 = global_position
	var to: Vector3 = from + _direction * speed * delta
	# Проверяем весь отрезок за шаг, иначе быстрый заряд проскочит сквозь стену.
	if _check_path(from, to):
		return
	global_position = to
	_travelled += speed * delta
	if _travelled >= max_distance:
		queue_free()


## Возвращает true, если заряд во что-то попал.
func _check_path(from: Vector3, to: Vector3) -> bool:
	var hit: Dictionary = Team.cast_ray(get_world_3d(), from, to, HIT_LAYERS, [_shooter], _team)
	if hit.is_empty():
		return false
	# В обороне ранит только героя и постройки: роботы друг другу не вредят. В сетевой игре попадание
	# засчитывает сам игрок: увернулся на своём экране — значит, увернулся.
	if hit.collider is EnergyDome:
		hit.collider.show_hit(hit.position)
		if Network.is_host():
			hit.collider.absorb(_damage)
	elif hit.collider is Player and hit.collider.is_local:
		hit.collider.feel_threat(from - from.direction_to(to) * 6.0)
		hit.collider.take_damage(_damage, Player.Source.SHOT, shooter_title)
	elif hit.collider is Cover and Network.is_host():
		hit.collider.take_damage(_damage * 2)
	elif hit.collider is Structure and Network.is_host():
		hit.collider.take_robot_damage(_damage)
	elif hit.collider is Robot and hit.collider.team != _team and Network.is_host():
		hit.collider.take_damage(_damage)
	var impact: Impact = IMPACT.instantiate()
	get_parent().add_child(impact)
	impact.play(hit.position, hit.normal)
	set_physics_process(false)
	queue_free()
	return true
