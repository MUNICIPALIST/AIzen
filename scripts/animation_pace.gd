class_name AnimationPace
extends RefCounted
## Как часто двигать модель врага. Анимация — самая дорогая для процессора
## часть толпы, а у далёкого врага частоту движений на глаз не заметить.
## Поэтому близкие двигаются плавно, далёкие реже, а те, кого не видно, — изредка.

## До какого расстояния какая пауза между движениями, в секундах.
const NEAR: float = 18.0
const MIDDLE: float = 38.0
const FAR: float = 75.0
const NEAR_STEP: float = 0.0
const MIDDLE_STEP: float = 1.0 / 32.0
const FAR_STEP: float = 1.0 / 20.0
const HORIZON_STEP: float = 1.0 / 12.0
const UNSEEN_STEP: float = 0.2
## Обычный угол камеры: в прицеле далёкие враги становятся близкими.
const USUAL_FOV: float = 75.0

var _mixer: AnimationMixer
## Сколько времени накопилось с прошлого движения.
var _time: float = 0.0
var _step: float = 0.0


func take(mixer: AnimationMixer) -> void:
	_mixer = mixer
	if _mixer:
		_mixer.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		# Чтобы вся толпа не двигалась в один и тот же кадр.
		_time = -randf() * 0.05


func advance(body: Node3D, delta: float) -> void:
	if not is_instance_valid(_mixer) or not _mixer.active:
		return
	_time += delta
	if _time < _step:
		return
	_mixer.advance(maxf(_time, 0.0))
	_time = 0.0
	_step = _get_step(body)


func _get_step(body: Node3D) -> float:
	if Network.mode == Network.Mode.SERVER:
		return UNSEEN_STEP
	var camera: Camera3D = body.get_viewport().get_camera_3d()
	if camera == null:
		return UNSEEN_STEP
	var point: Vector3 = body.global_position + Vector3.UP
	var distance: float = camera.global_position.distance_to(point)
	if distance > 10.0 and not camera.is_position_in_frustum(point):
		return UNSEEN_STEP
	distance *= tan(deg_to_rad(camera.fov * 0.5)) / tan(deg_to_rad(USUAL_FOV * 0.5))
	if distance < NEAR:
		return NEAR_STEP
	if distance < MIDDLE:
		return MIDDLE_STEP
	return FAR_STEP if distance < FAR else HORIZON_STEP
