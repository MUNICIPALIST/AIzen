class_name MortarShell
extends Node3D
## Снаряд мортиры: летит по дуге и взрывается, раня всех рядом.

const FLIGHT_TIME: float = 1.3
const RADIUS: float = 4.0

## У гранаты полёт короче и ниже.
var flight_time: float = FLIGHT_TIME
var arc_height: float = 9.0
var radius: float = RADIUS

## Ранит ли взрыв. У остальных игроков тот же снаряд летит только для вида.
var is_real: bool = true
## Больше нуля — снаряд моба: ранит героев и башни в обороне.
var hero_damage: int = 0
var shooter_title: String = "Взрыв"
## Кто стрелял: своих взрыв не трогает.
var team: int = Team.BLUE
## Граната отбрасывает мобов, а башня — нет: иначе они бы не дошли.
var has_push: bool = false
## Ядерный заряд: ломает всё вокруг, достаёт и летающих.
var is_nuke: bool = false
## Урон стенам, когда он больше обычного.
var ruin_damage: int = 0

var _from: Vector3
var _to: Vector3
var _damage: int
var _time: float = 0.0


static var _scene: PackedScene


## Как и у взрыва, preload здесь замкнул бы круг.
static func create() -> MortarShell:
	if _scene == null:
		_scene = load("res://scenes/defense/mortar_shell.tscn")
	return _scene.instantiate()


func launch(from: Vector3, to: Vector3, damage: int) -> void:
	_from = from
	_to = to
	_damage = damage
	global_position = from
	reset_physics_interpolation()


func _physics_process(delta: float) -> void:
	_time += delta / flight_time
	var previous: Vector3 = global_position
	global_position = _from.lerp(_to, _time) + Vector3.UP * arc_height * 4.0 * _time * (1.0 - _time)
	# Чужой купол снаряд не пробивает: он взрывается на его поверхности.
	var dome: Dictionary = EnergyDome.find_hit(get_tree(), previous, global_position, team)
	if dome:
		_to = dome.position + dome.normal * 0.2
		global_position = _to
		dome.collider.show_hit(_to)
		_explode()
		return
	if global_position.distance_to(previous) > 0.01:
		var direction: Vector3 = previous.direction_to(global_position)
		var size: Vector3 = scale
		look_at(global_position + direction, Vector3.RIGHT if absf(direction.y) > 0.99 else Vector3.UP)
		scale = size
	if _time >= 1.0:
		_explode()


func _explode() -> void:
	for node: Node in get_tree().get_nodes_in_group("enemies") if is_real else []:
		var robot := node as Robot
		if robot == null or robot.team == team or not robot.health.is_alive() or (robot.is_flying and not is_nuke):
			continue
		if robot.global_position.distance_to(_to) < radius and not EnergyDome.is_covered(get_tree(), _to, robot.get_aim_point(), team):
			if has_push:
				robot.feel_hit(Robot.Part.BLAST, _to.direction_to(robot.get_aim_point()), _damage)
			robot.take_damage(_damage)
	if is_real and hero_damage > 0:
		Team.hurt_by_mob(get_tree(), _to, radius, team, hero_damage, shooter_title)
	elif is_real:
		Team.hurt_others(get_tree(), _to, radius, team, _damage / 2, mini(_damage, 45), mini(_damage, 45))
	if is_real:
		Cover.hurt_all(get_tree(), _to, radius * 0.8, maxi(maxi(_damage, ruin_damage), hero_damage * 6))
	if is_nuke:
		NukeBlast.show_at(get_parent(), _to)
	else:
		Blast.burst(get_parent(), _to, radius / RADIUS)
	queue_free()
