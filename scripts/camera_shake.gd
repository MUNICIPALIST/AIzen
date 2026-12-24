class_name CameraShake
extends Node
## Трясёт ту камеру, через которую сейчас смотрит игрок.
## Направление взгляда не меняется, только наклон и сдвиг картинки,
## поэтому прицел остаётся точным. Выключается в настройках.

## Дальше этого расстояния взрыв не чувствуется.
const MAX_DISTANCE: float = 45.0

static var _power: float = 0.0

var _camera: Camera3D
var _time: float = 0.0


## strength: 0.2 — слабый толчок, 1 — взрыв под ногами.
static func add(camera: Camera3D, point: Vector3, strength: float) -> void:
	if camera and GameSettings.shake:
		var distance: float = camera.global_position.distance_to(point)
		_power = clampf(maxf(_power, strength * (1.0 - distance / MAX_DISTANCE)), 0.0, 1.0)


func _process(delta: float) -> void:
	if get_tree().paused:
		return
	var camera: Camera3D = get_viewport().get_camera_3d()
	if is_instance_valid(_camera) and _camera != camera:
		_apply(_camera, 0.0)
	_camera = camera
	if camera == null or (_power <= 0.0 and camera.h_offset == 0.0):
		return
	_time += delta * 26.0
	_power = maxf(_power - delta * 1.7, 0.0)
	_apply(camera, _power * _power)


func _apply(camera: Camera3D, amount: float) -> void:
	camera.h_offset = sin(_time * 1.1) * 0.16 * amount
	camera.v_offset = sin(_time * 1.7 + 1.0) * 0.16 * amount
	camera.rotation.z = sin(_time * 0.8 + 2.0) * 0.035 * amount
