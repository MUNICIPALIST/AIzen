class_name HeroAim
extends SkeletonModifier3D
## Руки героя с пушкой. Сначала решаем, где пушка: у плеча и точно по прицелу
## или опущена на бегу. Потом обе руки сами сгибаются так, чтобы ладони легли
## на рукоять и на цевьё. Срабатывает после анимации, шага и приседа.

const HAND_BONE: String = "hand.R"
## Где рукоять относительно правого плеча, в единицах скелета (одна — 0.8 м).
## Модель смотрит вдоль плюс Z, поэтому её правая сторона — минус X.
const AIM_PLACE := Vector3(0.1, -0.2, 0.3)
const CARRY_PLACE := Vector3(0.12, -0.4, 0.24)
## Куда смотрит ствол, когда пушка опущена.
const CARRY_DIRECTION := Vector3(0.62, -0.42, 0.66)
## Поворот груди: левое плечо вперёд, иначе рука не достанет до цевья.
const TWIST: float = 0.5
## На сколько ближе к себе держим цевьё, чем при виде из глаз, в метрах.
const SUPPORT_SHIFT: float = 0.08
## Какую часть наклона повторяет голова.
const HEAD_FOLLOW: float = 0.5
## Как согнуты пальцы, в градусах: рукоять и цевьё.
const GRIPS: Dictionary[String, Dictionary] = {
	"R": {"f_index": [22, 45, 30], "f_middle": [70, 75, 45], "f_ring": [74, 78, 45], "thumb": [62, 30, 0]},
	"L": {"f_index": [38, 62, 42], "f_middle": [38, 62, 42], "f_ring": [38, 62, 42], "thumb": [58, 20, 0]},
}


## Одна рука: кости и то, как ладонь лежит на пушке.
class Arm:
	var upper: int
	var lower: int
	var hand: int
	## Лишние суставы робота между локтем и кистью. У людей предплечье цельное,
	## поэтому под костюмом их держим прямыми.
	var links: Dictionary[int, Quaternion] = {}
	## Кисть относительно пушки.
	var hold: Transform3D
	## Кости ладони и пальцев и их согнутое положение.
	var fingers: Dictionary[int, Transform3D] = {}


## 0 — пушка опущена, 1 — герой целится.
var weight: float = 0.0
## Наклон прицела в радианах, вверх — плюс.
var pitch: float = 0.0
## От первого лица камера стоит на месте головы, поэтому голову прячем.
var is_head_hidden: bool = false
## Отдача: насколько пушку толкнуло к плечу. Пружина, поэтому возвращается сама.
var _kick: float = 0.0
var _kick_speed: float = 0.0
## Конец ствола и место левой ладони относительно рукояти, в метрах.
var barrel_tip := Vector3(0.0, 0.146, -0.735)
var support := Vector3(0.0, 0.072, -0.4)

## Край, за который герой держится левой рукой, в мире, и насколько рука уже там.
var _grip: Vector3
var _grip_weight: float = 0.0

var _right: Arm
var _left: Arm
var _shoulder: Vector3
var _scale: float = 1.0

@onready var _skeleton: Skeleton3D = get_skeleton()
@onready var _chest: int = _skeleton.find_bone("spine2")
@onready var _neck: int = _skeleton.find_bone("neck.001")
@onready var _cannon: int = _skeleton.find_bone("cannon.R")


func _ready() -> void:
	measure()


## Запоминает длину рук и хватку. Зовём заново, когда боец сменил костюм:
## суставы у него на других местах.
func measure() -> void:
	if not is_node_ready() and _skeleton == null:
		return
	_right = _create_arm("R")
	_left = _create_arm("L")
	_shoulder = _skeleton.get_bone_global_pose(_right.upper).origin
	var mount: Node = _skeleton.get_node_or_null("WeaponMount")
	for model: Node3D in mount.get_children() if mount else []:
		model.transform = get_gun_in_hand()


## Выстрел толкает пушку, а она — плечо. strength: 0.5 — бластер, 2 — снайперка.
func kick(strength: float) -> void:
	_kick_speed += 7.0 + strength * 9.0


func _process_modification_with_delta(delta: float) -> void:
	var step: float = minf(delta, 0.05) / 4.0
	for i in 4:
		_kick_speed += (-_kick * 420.0 - _kick_speed * 27.0) * step
		_kick += _kick_speed * step
	if is_head_hidden:
		_skeleton.set_bone_pose_scale(_neck, Vector3.ONE * 0.001)
	_turn(_chest, Quaternion(Vector3.UP, -TWIST - _kick * 0.12) * Quaternion(Vector3.RIGHT, -_kick * 0.07))
	# Модель смотрит вдоль плюс Z, поэтому «вверх» — это минус вокруг X.
	_turn(_neck, Quaternion(Vector3.UP, TWIST) * Quaternion(Vector3.RIGHT, -pitch * HEAD_FOLLOW * weight))
	_shoulder = _skeleton.get_bone_global_pose(_right.upper).origin
	var gun: Transform3D = _get_gun_pose()
	_reach(_right, gun * _right.hold, Vector3(-0.7, -1.0, -0.2))
	var forward := Transform3D(Basis.IDENTITY, support + Vector3(0.0, 0.0, SUPPORT_SHIFT))
	var left: Transform3D = gun * forward * _left.hold
	if _grip_weight > 0.01:
		var local: Vector3 = _skeleton.global_transform.affine_inverse() * _grip
		# Ладонь сверху на краю, пальцами вперёд.
		var turn := Basis(Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(0, -1, 0)) * _left.hold.basis.orthonormalized()
		left = left.orthonormalized().interpolate_with(Transform3D(turn.orthonormalized(), local + Vector3(0.12, 0.04, -0.05)), _grip_weight)
	_reach(_left, left, Vector3(0.6, -1.0, 0.0))
	# Вместо пушки, встроенной в руку, показываем настоящую кисть.
	_skeleton.set_bone_pose_scale(_cannon, Vector3.ONE * 0.001)


## Залезаем: левая рука держится за край. INF — отпустила.
func set_grip(point: Vector3, delta: float) -> void:
	if point != Vector3.INF:
		_grip = point
	_grip_weight = move_toward(_grip_weight, float(point != Vector3.INF), delta * 9.0)


## Конец ствола в мире: отсюда рисуем лазер.
func get_barrel_tip() -> Vector3:
	return _skeleton.global_transform * (_get_gun_pose() * barrel_tip)


## Где пушка относительно кисти: сюда её вешает HeroGear.
func get_gun_in_hand() -> Transform3D:
	return _right.hold.affine_inverse()


func _get_gun_pose() -> Transform3D:
	var lifted: float = pitch + _kick * 0.2
	var aimed := Basis.looking_at(Vector3(0.0, sin(lifted), cos(lifted)))
	var carried := Basis.looking_at(CARRY_DIRECTION)
	var turn := Basis(Quaternion(carried).slerp(Quaternion(aimed), weight))
	# Плечо — ось: при наклоне пушка идёт по дуге вокруг него.
	var lean := Basis(Vector3.RIGHT, -pitch * weight)
	return Transform3D(turn.scaled_local(Vector3.ONE / _scale), _shoulder + lean * (CARRY_PLACE.lerp(AIM_PLACE, weight) + Vector3(0.0, 0.02, -0.14) * _kick))


## Сгибает руку так, чтобы кисть оказалась в нужном месте. pole — куда локоть.
func _reach(arm: Arm, target: Transform3D, pole: Vector3) -> void:
	for link: int in arm.links:
		_skeleton.set_bone_pose_rotation(link, arm.links[link])
	var start: Vector3 = _skeleton.get_bone_global_pose(arm.upper).origin
	var elbow: Vector3 = _skeleton.get_bone_global_pose(arm.lower).origin
	var hand: Vector3 = _skeleton.get_bone_global_pose(arm.hand).origin
	var upper_length: float = start.distance_to(elbow)
	var lower_length: float = elbow.distance_to(hand)
	var way: Vector3 = target.origin - start
	var distance: float = clampf(way.length(), absf(upper_length - lower_length) + 0.01, upper_length + lower_length - 0.001)
	way = way.normalized()
	# Треугольник: длины плеча и предплечья известны, находим локоть.
	var along: float = (upper_length ** 2 - lower_length ** 2 + distance ** 2) / (2.0 * distance)
	var side: float = sqrt(maxf(upper_length ** 2 - along ** 2, 0.0))
	var new_elbow: Vector3 = start + way * along + pole.slide(way).normalized() * side
	_turn(arm.upper, Quaternion((elbow - start).normalized(), (new_elbow - start).normalized()))
	elbow = _skeleton.get_bone_global_pose(arm.lower).origin
	hand = _skeleton.get_bone_global_pose(arm.hand).origin
	_turn(arm.lower, Quaternion((hand - elbow).normalized(), (start + way * distance - elbow).normalized()))
	target.origin = _skeleton.get_bone_global_pose(arm.hand).origin
	_skeleton.set_bone_global_pose(arm.hand, target.orthonormalized())
	for bone: int in arm.fingers:
		_skeleton.set_bone_pose(bone, arm.fingers[bone])


func _turn(bone: int, turn: Quaternion) -> void:
	var pose: Transform3D = _skeleton.get_bone_global_pose(bone)
	pose.basis = Basis(turn) * pose.basis
	_skeleton.set_bone_global_pose(bone, pose)


# --- Как ладони лежат на пушке ---

## Считаем от позы, в которой сделана модель: руки в стороны, ладони вниз.
func _create_arm(side: String) -> Arm:
	var arm := Arm.new()
	arm.upper = _skeleton.find_bone("upper_arm." + side)
	arm.lower = _skeleton.find_bone("forearm." + side)
	arm.hand = _skeleton.find_bone("hand." + side)
	var hand: Transform3D = _get_place("hand." + side)
	_scale = hand.basis.get_scale().x
	if _skeleton.has_node(HeroSkins.SUIT):
		var link: int = _skeleton.get_bone_parent(arm.hand)
		while link != arm.lower:
			var parent: int = _skeleton.get_bone_parent(link)
			var turn: Transform3D = _get_place(_skeleton.get_bone_name(parent)).affine_inverse() * _get_place(_skeleton.get_bone_name(link))
			arm.links[link] = turn.basis.orthonormalized().get_rotation_quaternion()
			link = parent
	var knuckle: Vector3 = _get_place("f_middle.01." + side).origin
	var palm: Vector3 = _get_place("palm." + side).origin
	var on_gun: Transform3D
	if side == "R":
		# Пальцы вперёд, ладонь влево, большой палец вверх.
		var center: Vector3 = palm.lerp(knuckle, 0.55) + Vector3.DOWN * 0.055
		var turn := Basis(Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 1, 0))
		on_gun = Transform3D(_rotation(-10.0, 0.0, 8.0) * turn, Vector3.ZERO) * Transform3D(Basis.IDENTITY, -center)
	else:
		# Ладонь вверх, большой палец вперёд.
		var center: Vector3 = palm.lerp(knuckle, 0.75) + Vector3.DOWN * 0.06
		var turn := Basis(Vector3(1, 0, 0), Vector3(0, -1, 0), Vector3(0, 0, -1))
		on_gun = Transform3D(_rotation(0.0, -34.0, 30.0) * turn, Vector3.ZERO) * Transform3D(Basis.IDENTITY, -center)
	arm.hold = on_gun * hand
	_add_fingers(arm, arm.hand, side)
	return arm


func _add_fingers(arm: Arm, parent: int, side: String) -> void:
	for bone: int in _skeleton.get_bone_children(parent):
		var title: String = _skeleton.get_bone_name(bone)
		if title.begins_with("cannon"):
			continue
		var place: Transform3D = _get_place(title)
		var local: Transform3D = _get_place(_skeleton.get_bone_name(parent)).affine_inverse() * place
		var turn := Quaternion.IDENTITY
		for finger: String in GRIPS[side]:
			if title.begins_with(finger + ".0"):
				var joint: int = title.get_slice(".", 1).to_int()
				turn = _get_bend(finger, joint, GRIPS[side][finger], -1.0 if side == "R" else 1.0)
		var axes: Quaternion = place.basis.orthonormalized().get_rotation_quaternion()
		local.basis = Basis(local.basis.orthonormalized().get_rotation_quaternion() * axes.inverse() * turn * axes)
		arm.fingers[bone] = local
		_add_fingers(arm, bone, side)


func _get_bend(finger: String, joint: int, angles: Array, side: float) -> Quaternion:
	if finger != "thumb":
		return Quaternion(Vector3.FORWARD, deg_to_rad(angles[joint - 1] * side))
	match joint:
		1:
			return Quaternion(Vector3.RIGHT, deg_to_rad(angles[0]))
		2:
			return Quaternion(Vector3.UP, deg_to_rad(-angles[1] * side))
	return Quaternion.IDENTITY


## Повороты в осях пушки: наклон, крен и разворот, в градусах.
func _rotation(lean: float, roll: float, yaw: float) -> Basis:
	return Basis(Vector3.UP, deg_to_rad(yaw)) * Basis(Vector3.FORWARD, deg_to_rad(roll)) * Basis(Vector3.RIGHT, deg_to_rad(lean))


func _get_place(bone: String) -> Transform3D:
	return HeroGear.get_bind_pose(_skeleton, bone).affine_inverse()
