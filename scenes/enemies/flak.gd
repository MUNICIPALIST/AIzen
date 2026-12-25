class_name FlakTruck
extends WarMachine
## Зенитка: по всему, что летает, бьёт издалека разрывами в воздухе. Разрыв
## рвётся там, где герой был бы через секунду, поэтому спасает резкий поворот.
## На земле слаба: подъедь или подойди сбоку.

const SKY_RANGE: float = 70.0
const SKY_HEIGHT: float = 5.0
const SKY_INTERVAL: float = 1.5
const FUSE: float = 0.85
const BURST_RADIUS: float = 5.0
const BURSTS: int = 3
const BEAM: PackedScene = preload("res://scenes/weapons/laser_beam.tscn")
const TRACER: Material = preload("res://scenes/defense/tracer.tres")
## Оси грузовика: вперёд — минус.
const AXLES: Array[float] = [-1.9, 0.5, 1.75]

var _wheels: Array[Node3D] = []
var _is_sky_target: bool = false

@onready var _ground_range: float = attack_range
@onready var _ground_interval: float = attack_interval


func _add_parts(shown: Node3D) -> void:
	_wheels.clear()
	var joint: Node3D = shown.find_child("WheelJoint")
	for axle: float in AXLES:
		for side: float in [-1.0, 1.0]:
			var wheel: Node3D = joint.duplicate()
			joint.get_parent().add_child(wheel)
			wheel.position = Vector3(side * 1.02, joint.position.y, axle)
			wheel.rotation.y = 0.0 if side > 0.0 else PI
			_wheels.append(wheel)
	joint.hide()


func _move_parts(delta: float, speed: float, _turned: float) -> void:
	for wheel: Node3D in _wheels:
		wheel.rotate(Vector3.RIGHT, -speed * delta / 0.42)


## Летящий герой важнее всего остального.
func _choose_target() -> void:
	var best: Player = null
	var best_distance: float = SKY_RANGE
	for hero: Player in get_tree().get_nodes_in_group("player"):
		var distance: float = hero.global_position.distance_to(global_position)
		if hero.team != team and hero.health.is_alive() and not hero.is_inside and hero.vehicle is Flyer and hero.global_position.y > SKY_HEIGHT and distance < best_distance:
			best = hero
			best_distance = distance
	_is_sky_target = best != null
	attack_range = SKY_RANGE if best else _ground_range
	attack_interval = SKY_INTERVAL if best else _ground_interval
	if best:
		_target = best
	else:
		super()


func _find_near_hero() -> Player:
	for hero: Player in get_tree().get_nodes_in_group("player"):
		if hero.team != team and hero.vehicle is Flyer and hero.global_position.distance_to(global_position) < SKY_RANGE:
			return hero
	return super()


func _shoot() -> void:
	if not _is_sky_target or not is_instance_valid(_target):
		super()
		return
	var points := PackedVector3Array()
	for i in BURSTS:
		var spread := Vector3(randf_range(-1, 1), randf_range(-0.6, 0.6), randf_range(-1, 1)) * 3.5
		points.append(_target.get_aim_point() + _target.velocity * (FUSE + i * 0.16) + spread)
	_launch_flak.rpc(points, damage)


@rpc("authority", "call_local", "reliable")
func _launch_flak(points: PackedVector3Array, power: int) -> void:
	for i in points.size():
		$ShotSound.play()
		var beam: LaserBeam = BEAM.instantiate()
		get_parent().add_child(beam)
		beam.set_look(TRACER, 1.6)
		beam.show_between(_get_tip(), points[i])
		get_tree().create_timer(FUSE, false).timeout.connect(_burst.bind(get_parent(), points[i], power, team, get_title()))
		await get_tree().create_timer(0.16, false).timeout
		if not is_inside_tree() or state == State.DEAD:
			return


## Разрыв живёт отдельно: зенитку могли уже подбить.
static func _burst(parent: Node, point: Vector3, power: int, side: int, title: String) -> void:
	if not is_instance_valid(parent) or not parent.is_inside_tree():
		return
	Blast.burst(parent, point, 0.8)
	if not Network.is_host():
		return
	for hero: Player in parent.get_tree().get_nodes_in_group("player"):
		if hero.team != side and hero.health.is_alive() and hero.get_aim_point().distance_to(point) < BURST_RADIUS:
			hero.take_damage(power, Player.Source.SHOT, title)
