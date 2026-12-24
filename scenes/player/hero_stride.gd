class_name HeroStride
extends SkeletonModifier3D
## Удлиняет шаг: шире разводит ноги вдоль движения. Благодаря этому на
## большой скорости герой делает длинные шаги, а не частит ногами.

const HIPS_BONE: String = "hips"
const THIGH_BONES: Array[String] = ["thigh.L", "thigh.R"]
const FOOT_BONES: Array[String] = ["foot.L", "foot.R"]
## Дальше ногу не отводим, в радианах.
const MAX_EXTRA_ANGLE: float = 0.6
## Какую часть поворота ноги стопа возвращает обратно, чтобы не задиралась.
const FOOT_LEVEL: float = 0.6

## Во сколько раз шаг длиннее, чем в анимации. 1 — без изменений.
var stretch: float = 1.0
## Куда движется герой относительно модели.
var direction: Vector3 = Vector3.BACK

var _hips: int
var _thighs: Array[int] = []
var _feet: Array[int] = []

@onready var _skeleton: Skeleton3D = get_skeleton()


func _ready() -> void:
	_hips = _skeleton.find_bone(HIPS_BONE)
	for i in 2:
		_thighs.append(_skeleton.find_bone(THIGH_BONES[i]))
		_feet.append(_skeleton.find_bone(FOOT_BONES[i]))


func _process_modification_with_delta(_delta: float) -> void:
	if stretch <= 1.01:
		return
	var height_before: float = _get_lowest_foot()
	var axis: Vector3 = Vector3.DOWN.cross(direction).normalized()
	for i in 2:
		var hip: Vector3 = _skeleton.get_bone_global_pose(_thighs[i]).origin
		var leg: Vector3 = _skeleton.get_bone_global_pose(_feet[i]).origin - hip
		# Насколько нога уже отведена вперёд или назад: отводим ещё дальше.
		var angle: float = atan2(leg.dot(direction), -leg.y)
		var extra: float = clampf(angle * (stretch - 1.0), -MAX_EXTRA_ANGLE, MAX_EXTRA_ANGLE)
		_rotate_bone(_thighs[i], Quaternion(axis, extra))
		_rotate_bone(_feet[i], Quaternion(axis, -extra * FOOT_LEVEL))
	# Разведённые ноги не достают до пола, поэтому опускаем всё тело.
	var hips: Transform3D = _skeleton.get_bone_global_pose(_hips)
	hips.origin.y -= _get_lowest_foot() - height_before
	_skeleton.set_bone_global_pose(_hips, hips)


func _get_lowest_foot() -> float:
	return minf(
		_skeleton.get_bone_global_pose(_feet[0]).origin.y,
		_skeleton.get_bone_global_pose(_feet[1]).origin.y)


func _rotate_bone(bone: int, turn: Quaternion) -> void:
	var pose: Transform3D = _skeleton.get_bone_global_pose(bone)
	pose.basis = Basis(turn) * pose.basis
	_skeleton.set_bone_global_pose(bone, pose)
