class_name HeroRider
extends HeroAim
## Герой верхом на ховербайке. Это отдельная фигура: она стоит внутри корпуса
## и кренится вместе с ним. Таз на сиденье, ступни на подножках, ладони на руле.
## Сгибать руки и пальцы умеет HeroAim, отсюда берём всё готовое.
##
## Модель повёрнута спиной: её «вперёд» — плюс Z, её правая сторона — минус X.

const MODEL: PackedScene = preload("res://assets/models/hero/hero.glb")
## Места на мотоцикле, в метрах от его середины. Вперёд — минус Z.
const SEAT := Vector3(0.0, 1.33, 0.3)
const PEG := Vector3(0.33, 0.81, 0.33)
const GRIP := Vector3(0.44, 1.31, -0.4)
## Наклон спины вперёд, в радианах: спокойно и на форсаже.
const LEAN: float = 0.62
const BOOST_LEAN: float = 0.28

## Насколько герой пригнулся на форсаже и куда поворачивает.
var tuck: float = 0.0
var steer: float = 0.0

## Из мест на мотоцикле — в места скелета.
var _to_bones: Transform3D
var _legs: Array[PackedInt32Array] = []

@onready var _hips: int = _skeleton.find_bone("hips")
@onready var _spine: int = _skeleton.find_bone("spine1")


## Ставит фигуру на мотоцикл и возвращает её наездника.
static func create(hull: Node3D) -> HeroRider:
	var model: Node3D = MODEL.instantiate()
	model.name = "Rider"
	model.rotation.y = PI
	for player: Node in model.find_children("*", "AnimationPlayer", true, false):
		player.free()
	var skeleton: Skeleton3D = model.find_children("*", "Skeleton3D", true, false)[0]
	var rider := HeroRider.new()
	rider.name = "Aim"
	skeleton.add_child(rider)
	hull.add_child(model)
	rider._to_bones = (hull.global_transform.affine_inverse() * skeleton.global_transform).affine_inverse()
	return rider


func _ready() -> void:
	super()
	for side: String in ["L", "R"]:
		_legs.append(PackedInt32Array([_skeleton.find_bone("thigh." + side), _skeleton.find_bone("shin." + side), _skeleton.find_bone("foot." + side)]))


func show_rider(value: bool) -> void:
	_skeleton.owner.visible = value


func dress(hero: Player) -> void:
	hero.paint_armor(_skeleton.owner)
	HeroGear.wear(_skeleton, hero.get_gear_levels())


func _process_modification_with_delta(_delta: float) -> void:
	var back: float = LEAN + BOOST_LEAN * tuck
	var hips: Transform3D = _skeleton.get_bone_global_rest(_hips)
	hips.basis = Basis(Vector3.RIGHT, back * 0.6) * hips.basis
	hips.origin = _to_bones * SEAT
	_skeleton.set_bone_global_pose(_hips, hips)
	_turn(_spine, Quaternion(Vector3.RIGHT, back * 0.4))
	# В поворот тело заваливается, а голова смотрит вперёд и туда, куда едем.
	_turn(_chest, Quaternion(Vector3.BACK, steer * 0.14))
	_turn(_neck, Quaternion(Vector3.UP, -steer * 0.3) * Quaternion(Vector3.RIGHT, -back * 0.75))
	for i in 2:
		var side: float = -1.0 if i == 0 else 1.0
		_put_leg(_legs[i], _to_bones * Vector3(PEG.x * side, PEG.y, PEG.z), -side)
	_put_hand(_left, "L", -1.0)
	_put_hand(_right, "R", 1.0)
	_skeleton.set_bone_pose_scale(_cannon, Vector3.ONE * 0.001)


## Колено вперёд и в сторону, ступня ровно на подножке.
func _put_leg(leg: PackedInt32Array, ankle: Vector3, out: float) -> void:
	var limb := Arm.new()
	limb.upper = leg[0]
	limb.lower = leg[1]
	limb.hand = leg[2]
	var foot: Transform3D = _skeleton.get_bone_global_rest(leg[2])
	foot.origin = ankle
	_reach(limb, foot, Vector3(out * 0.35, 0.25, 1.0))


## Ладонь сверху на ручке руля, пальцами вперёд, локоть чуть в сторону.
func _put_hand(arm: Arm, side: String, out: float) -> void:
	var bind: Basis = _get_place("hand." + side).basis.orthonormalized()
	var turn := Basis(Vector3.RIGHT, 0.35) * Basis(Vector3.UP, PI / 2.0 * out)
	var wrist: Vector3 = _to_bones * (Vector3(GRIP.x * out, GRIP.y, GRIP.z) + Vector3(0.0, 0.08, 0.13))
	_reach(arm, Transform3D(turn * bind, wrist), Vector3(-out * 0.8, -0.6, -0.2))
