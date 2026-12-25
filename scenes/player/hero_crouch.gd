class_name HeroCrouch
extends SkeletonModifier3D
## Приседание и положение лёжа. Готовой анимации у модели нет, поэтому опускаем таз
## и сгибаем колени так, чтобы ступни остались там, где их поставил шаг.
## Стоит после HeroStride и до HeroAim: рука целится уже из приседа.

const LEGS: Array[Array] = [["thigh.L", "shin.L", "foot.L"], ["thigh.R", "shin.R", "foot.R"]]
## На сколько опускается таз, в единицах скелета (одна — это 0.8 метра).
const DROP: float = 0.5
## Наклон корпуса вперёд, в радианах.
const LEAN: float = 0.35
## Лёжа: высота таза над полом и на сколько он позади, в единицах скелета.
const PRONE_HEIGHT: float = 0.2
const PRONE_BACK: float = 0.55
## Грудь приподнята на локтях, а голова смотрит вперёд.
const PRONE_CHEST: float = 0.45
const PRONE_NECK: float = 0.95

## 0 — стоит, 1 — полностью присел.
var amount: float = 0.0
## 0 — на ногах, 1 — лежит на животе.
var prone: float = 0.0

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
	if amount > 0.001:
		_crouch()
	if prone > 0.001:
		_lie_down()


## Кладёт тело на живот: таз поворачивается вперёд и опускается к полу,
## ноги тянутся назад, грудь приподнята.
func _lie_down() -> void:
	var hips: Transform3D = _skeleton.get_bone_global_pose(_hips)
	hips.basis = Basis(Vector3.RIGHT, PI / 2.0 * prone) * hips.basis
	hips.origin = hips.origin.lerp(Vector3(hips.origin.x, PRONE_HEIGHT, -PRONE_BACK), prone)
	_skeleton.set_bone_global_pose(_hips, hips)
	for i in _legs.size():
		var side: float = 1.0 if i == 0 else -1.0
		_point(_legs[i][0], _legs[i][1], Vector3(side * 0.28, -0.02, -1.0))
		_point(_legs[i][1], _legs[i][2], Vector3(side * 0.12, -0.06, -1.0))
	_turn(_spine, Quaternion(Vector3.RIGHT, -PRONE_CHEST * prone))
	_turn(_neck, Quaternion(Vector3.RIGHT, -PRONE_NECK * prone))


## Вытягивает кость в эту сторону, но оставляет немного движения из шага:
## тогда видно, что герой ползёт.
func _point(bone: int, next: int, direction: Vector3) -> void:
	var now: Vector3 = _skeleton.get_bone_global_pose(next).origin - _skeleton.get_bone_global_pose(bone).origin
	_turn(bone, Quaternion.IDENTITY.slerp(Quaternion(now.normalized(), direction.normalized()), prone * 0.8))


func _crouch() -> void:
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
