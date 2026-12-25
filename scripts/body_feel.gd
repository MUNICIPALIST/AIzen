class_name BodyFeel
extends RefCounted
## Вес тела у врагов: разгоняясь, он наклоняется вперёд, на повороте кренится,
## от выстрела его дёргает назад, а от попадания — в ту сторону, куда летел луч.
## Готовые анимации об этом не знают, поэтому наклон добавляется поверх них.

## Дальше этого наклонов не видно, и считать их незачем.
const FAR: float = 45.0
const STIFFNESS: float = 130.0
const DAMPING: float = 13.0
const MOST: float = 0.42

## Есть ли что показывать: стоящего врага не трогаем.
var is_moving: bool = false
## Наклон вперёд-назад и вбок, в радианах, и скорость этого наклона.
var _tilt := Vector2.ZERO
var _speed := Vector2.ZERO
var _way := Vector3.ZERO
var _yaw: float = 0.0
var _has_yaw: bool = false


func advance(body: CharacterBody3D, visual: Node3D, delta: float) -> Transform3D:
	var camera: Camera3D = body.get_viewport().get_camera_3d()
	if camera == null or camera.global_position.distance_to(body.global_position) > FAR:
		is_moving = is_moving and _tilt != Vector2.ZERO
		_tilt = Vector2.ZERO
		_speed = Vector2.ZERO
		return Transform3D.IDENTITY
	var flat: Vector3 = body.velocity * Vector3(1, 0, 1)
	var push: Vector3 = ((flat - _way) / delta).limit_length(40.0)
	_way = _way.lerp(flat, 0.25)
	var turn: float = angle_difference(_yaw, visual.global_rotation.y) / delta if _has_yaw else 0.0
	_yaw = visual.global_rotation.y
	_has_yaw = true
	var side: Basis = visual.global_basis.orthonormalized()
	# Великаны тяжелее и качаются меньше.
	var weight: float = clampf(1.4 / maxf(body.aim_height, 0.7), 0.35, 1.0)
	var goal := Vector2(push.dot(side.z), -push.dot(side.x)) * 0.012 * weight
	goal.y += clampf(turn, -6.0, 6.0) * flat.length() * 0.007 * weight
	_speed += ((goal - _tilt) * STIFFNESS - _speed * DAMPING) * minf(delta, 0.03)
	_tilt = (_tilt + _speed * minf(delta, 0.03)).limit_length(MOST)
	is_moving = _tilt.length() > 0.002 or _speed.length() > 0.02
	if not is_moving:
		_tilt = Vector2.ZERO
	return Transform3D(Basis.from_euler(Vector3(_tilt.x, 0.0, _tilt.y)), Vector3.ZERO)


## Отдача: дёргает назад.
func kick(power: float) -> void:
	_speed.x += power * 14.0


## Толчок от попадания. Направление берём от камеры: стрелял почти всегда тот, кто смотрит.
func feel_hit(body: Node3D, visual: Node3D, share: float) -> void:
	var camera: Camera3D = body.get_viewport().get_camera_3d()
	if camera == null:
		return
	var way: Vector3 = ((body.global_position - camera.global_position) * Vector3(1, 0, 1)).normalized()
	var side: Basis = visual.global_basis.orthonormalized()
	_speed += Vector2(way.dot(side.z), -way.dot(side.x)) * clampf(share * 9.0, 0.8, 4.0)
