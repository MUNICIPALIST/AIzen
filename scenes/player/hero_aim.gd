class_name HeroAim
extends SkeletonModifier3D
## Доворачивает руку с пушкой точно по прицелу, а голову — немного следом.
## Срабатывает после анимации, поэтому верно и на бегу, и в прыжке.

const HAND_BONE: String = "hand.R"
const ARM_BONE: String = "upper_arm.R"
const NECK_BONE: String = "neck.001"
## Конец ствола относительно кисти. Ствол смотрит вдоль её оси Y.
const BARREL_TIP := Vector3(0.0, 0.32, 0.017)
## Какую часть наклона повторяет голова.
const HEAD_FOLLOW: float = 0.5

## Расстояние от кисти до конца ствола: у насадок оно разное.
var barrel_length: float = BARREL_TIP.y
## 0 — рука свободна, 1 — целится.
var weight: float = 0.0
## Наклон прицела в радианах, вверх — плюс.
var pitch: float = 0.0
## От первого лица камера стоит на месте головы, поэтому голову прячем.
var is_head_hidden: bool = false

@onready var _skeleton: Skeleton3D = get_skeleton()
@onready var _hand: int = _skeleton.find_bone(HAND_BONE)
@onready var _arm: int = _skeleton.find_bone(ARM_BONE)
@onready var _neck: int = _skeleton.find_bone(NECK_BONE)


func _process_modification_with_delta(_delta: float) -> void:
	if is_head_hidden:
		_skeleton.set_bone_pose_scale(_neck, Vector3.ONE * 0.001)
	if weight <= 0.001:
		return
	var turn: Quaternion = _get_arm_turn()
	_rotate_bone(_arm, turn)
	# Модель смотрит вдоль плюс Z, поэтому «вверх» — это минус вокруг X.
	_rotate_bone(_neck, Quaternion(Vector3.RIGHT, -pitch * HEAD_FOLLOW * weight))


## Конец ствола в мире с учётом доворота: отсюда рисуем лазер.
func get_barrel_tip() -> Vector3:
	var shoulder: Vector3 = _skeleton.get_bone_global_pose(_arm).origin
	var tip: Vector3 = _skeleton.get_bone_global_pose(_hand) * Vector3(BARREL_TIP.x, barrel_length, BARREL_TIP.z)
	return _skeleton.global_transform * (shoulder + _get_arm_turn() * (tip - shoulder))


## На сколько повернуть руку, чтобы ствол смотрел туда же, куда прицел.
func _get_arm_turn() -> Quaternion:
	var barrel: Vector3 = _skeleton.get_bone_global_pose(_hand).basis.y.normalized()
	var target := Vector3(0.0, sin(pitch), cos(pitch))
	return Quaternion.IDENTITY.slerp(Quaternion(barrel, target), weight)


func _rotate_bone(bone: int, turn: Quaternion) -> void:
	var pose: Transform3D = _skeleton.get_bone_global_pose(bone)
	pose.basis = Basis(turn) * pose.basis
	_skeleton.set_bone_global_pose(bone, pose)
