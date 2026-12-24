class_name HeroCrouch
extends SkeletonModifier3D
## Приседание. Готовой анимации у модели нет, поэтому опускаем таз
## и сгибаем колени так, чтобы ступни остались там, где их поставил шаг.
## Стоит после HeroStride и до HeroAim: рука целится уже из приседа.

const LEGS: Array[Array] = [["thigh.L", "shin.L", "foot.L"], ["thigh.R", "shin.R", "foot.R"]]
## На сколько опускается таз, в единицах скелета (одна — это 0.8 метра).
const DROP: float = 0.5
## Наклон корпуса вперёд, в радианах.
const LEAN: float = 0.35

## 0 — стоит, 1 — полностью присел.
var amount: float = 0.0

var _legs: Array[PackedInt32Array] = []

@onready var _skeleton: Skeleton3D = get_skeleton()
@onready var _hips: int = _skeleton.find_bone("hips")
@onready var _spine: int = _skeleton.find_bone("spine1")
@onready var _neck: int = _skeleton.find_bone("neck.001")


func _ready() -> void:
	for leg: Array in LEGS:
		var bones := PackedInt32Array()
		for bone: String in leg:
			bones.append(_skeleton.find_bone(bone))
		_legs.append(bones)


func _process_modification_with_delta(_delta: float) -> void:
	if amount <= 0.001:
		return
	# Запоминаем, где стояли ступни, пока таз ещё не опустился.
	var feet: Array[Transform3D] = []
	for leg: PackedInt32Array in _legs:
		feet.append(_skeleton.get_bone_global_pose(leg[2]))
	var hips: Transform3D = _skeleton.get_bone_global_pose(_hips)
	hips.origin.y -= DROP * amount
	_skeleton.set_bone_global_pose(_hips, hips)
	for i in _legs.size():
		_bend_leg(_legs[i], feet[i])
	_turn(_spine, Quaternion(Vector3.RIGHT, LEAN * amount))
	_turn(_neck, Quaternion(Vector3.RIGHT, -LEAN * amount))


## Ставит ступню на прежнее место. Где при этом окажется колено, подсказывает
## треугольник: длины бедра и голени известны, колено всегда впереди.
func _bend_leg(leg: PackedInt32Array, foot: Transform3D) -> void:
	var hip: Vector3 = _skeleton.get_bone_global_pose(leg[0]).origin
	var knee: Vector3 = _skeleton.get_bone_global_pose(leg[1]).origin
	var thigh_length: float = hip.distance_to(knee)
	var shin_length: float = knee.distance_to(_skeleton.get_bone_global_pose(leg[2]).origin)
	var reach: Vector3 = foot.origin - hip
	var distance: float = clampf(reach.length(), absf(thigh_length - shin_length) + 0.01, thigh_length + shin_length - 0.001)
	var down: Vector3 = reach.normalized()
	var forward: Vector3 = Vector3.BACK.slide(down).normalized()
	var along: float = (thigh_length ** 2 - shin_length ** 2 + distance ** 2) / (2.0 * distance)
	var side: float = sqrt(maxf(thigh_length ** 2 - along ** 2, 0.0))
	var new_knee: Vector3 = hip + down * along + forward * side

	_turn(leg[0], Quaternion((knee - hip).normalized(), (new_knee - hip).normalized()))
	knee = _skeleton.get_bone_global_pose(leg[1]).origin
	var shin: Vector3 = _skeleton.get_bone_global_pose(leg[2]).origin - knee
	_turn(leg[1], Quaternion(shin.normalized(), (foot.origin - knee).normalized()))
	# Ступня остаётся ровно стоять на полу.
	foot.origin = _skeleton.get_bone_global_pose(leg[2]).origin
	_skeleton.set_bone_global_pose(leg[2], foot)


func _turn(bone: int, turn: Quaternion) -> void:
	var pose: Transform3D = _skeleton.get_bone_global_pose(bone)
	pose.basis = Basis(turn) * pose.basis
	_skeleton.set_bone_global_pose(bone, pose)
