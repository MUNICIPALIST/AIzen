class_name MortarShell
extends Node3D
## Снаряд мортиры: летит по дуге и взрывается, раня всех рядом.

const FLIGHT_TIME: float = 1.3
const RADIUS: float = 4.0
const BLAST: PackedScene = preload("res://scenes/defense/blast.tscn")

## У гранаты полёт короче и ниже.
var flight_time: float = FLIGHT_TIME
var arc_height: float = 9.0

## Ранит ли взрыв. У остальных игроков тот же снаряд летит только для вида.
var is_real: bool = true
## Кто стрелял: своих взрыв не трогает.
var team: int = Team.BLUE

var _from: Vector3
var _to: Vector3
var _damage: int
var _time: float = 0.0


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
		if robot == null or robot.team == team or not robot.health.is_alive() or robot.is_flying:
			continue
		if robot.global_position.distance_to(_to) < RADIUS:
			robot.take_damage(_damage)
	if is_real:
		Team.hurt_others(get_tree(), _to, RADIUS, team, _damage / 2, _damage, _damage)
	var blast: Blast = BLAST.instantiate()
	get_parent().add_child(blast)
	blast.play(_to, 1.0)
	queue_free()
