class_name NetMotion
extends MultiplayerSynchronizer
## Передаёт движение по сети. Хозяин узла сообщает, где он, 30 раз в секунду,
## а у остальных этот же узел плавно ведёт фигуру к полученным данным.

## Насколько быстро фигура догоняет полученное положение.
const CATCH_UP_SPEED: float = 15.0
## Столько секунд продолжаем движение по прямой, если данные опаздывают.
const MAX_PREDICTION: float = 0.15
## Если разница больше, это не движение, а перенос. Сглаживать не нужно.
const TELEPORT_DISTANCE: float = 3.0

## Эти переменные передаются по сети, список лежит в net_motion.tres.
var net_position: Vector3:
	set(value):
		net_position = value
		_age = 0.0
var net_velocity: Vector3
var net_yaw: float
var net_pitch: float
## Мелкие признаки, упакованные в одно число: прицел, прыжок и подобное.
var net_flags: int

var _age: float = 0.0
var _has_followed: bool = false


## Вызывает хозяин: записывает, что отправить.
func publish(body: CharacterBody3D, yaw: float, pitch: float, flags: int) -> void:
	net_position = body.global_position
	net_velocity = body.velocity
	net_yaw = yaw
	net_pitch = pitch
	net_flags = flags


## Вызывают остальные: плавно подвигает тело и поворачивает фигуру.
func follow(body: CharacterBody3D, visual: Node3D, delta: float) -> void:
	_age = minf(_age + delta, MAX_PREDICTION)
	var target: Vector3 = net_position + net_velocity * _age
	var weight: float = 1.0 - exp(-CATCH_UP_SPEED * delta)
	body.velocity = net_velocity
	if not _has_followed or body.global_position.distance_to(target) > TELEPORT_DISTANCE:
		_has_followed = true
		body.global_position = target
		visual.rotation.y = net_yaw
		body.reset_physics_interpolation()
		return
	body.global_position = body.global_position.lerp(target, weight)
	visual.rotation.y = lerp_angle(visual.rotation.y, net_yaw, weight)
