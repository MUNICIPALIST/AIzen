class_name Raider
extends WarMachine
## Налётчик на багги: носится вокруг цели по кругу и стреляет на ходу.

const CIRCLE: float = 12.0
const WHEEL_NAMES: Array[String] = ["WheelFL", "WheelFR", "WheelBL", "WheelBR"]

var _wheels: Array[Node3D] = []


func _add_parts(shown: Node3D) -> void:
	_wheels.clear()
	for wheel: String in WHEEL_NAMES:
		_wheels.append(shown.find_child(wheel))


func _move_parts(delta: float, speed: float, _turned: float) -> void:
	for wheel: Node3D in _wheels:
		wheel.rotate(Vector3.RIGHT, -speed * delta / 0.5)


## Едет по кругу вокруг цели. Упёрся — едет в другую сторону.
func _get_strafe(delta: float) -> Vector3:
	_strafe_time -= delta
	if _strafe_time <= 0.0 and is_on_wall():
		_strafe_time = 1.0
		_strafe_side = -_strafe_side
	var away: Vector3 = (global_position - _target.global_position) * Vector3(1, 0, 1)
	var wish: float = CIRCLE + (_target.radius if _target is Structure else 0.0)
	return (away.normalized().cross(Vector3.UP) * _strafe_side + away.normalized() * clampf((wish - away.length()) * 0.3, -0.8, 0.8)).normalized()


## Нос смотрит туда, куда едет, а стреляет пулемёт на крыше.
func _turn_to(direction: Vector3, delta: float) -> void:
	var flat := Vector3(velocity.x, 0.0, velocity.z)
	super(flat if state == State.ATTACK and flat.length() > 1.0 else direction, delta)
