class_name HeroSlide
extends SkeletonModifier3D
## Поза подката. Герой садится на бедро: правая нога вытянута вперёд и едет на
## пятке, левая подогнута под неё, корпус откинут назад. Пушка при этом целится,
## как обычно: руками занимается HeroAim, он стоит после этого узла.
## Углы считаем от позы, в которой сделана модель, поэтому бег сквозь позу не виден.

## Сколько секунд садимся и сколько встаём.
const DOWN_TIME: float = 0.2
const UP_TIME: float = 0.3
## Место таза, в единицах скелета (одна — 0.8 метра). Плюс Z — вперёд.
const HIPS := Vector3(0.07, 0.2, -0.3)
## Куда встают щиколотки и в какую сторону смотрят колени и носки.
const FOOT_FRONT := Vector3(-0.1, 0.1, 0.57)
const KNEE_FRONT := Vector3(-0.15, 1.0, 0.0)
const TOE_FRONT := Vector3(-0.12, 0.75, 0.6)
const FOOT_BACK := Vector3(0.0, 0.1, 0.12)
const KNEE_BACK := Vector3(1.0, 0.32, 0.45)
const TOE_BACK := Vector3(-0.85, 0.02, 0.35)
## На сколько откинуты назад таз, поясница, рёбра и грудь, в радианах.
const LEAN: Dictionary[String, float] = {"hips": 0.95, "spine1": 0.8, "spine2": 0.6, "chest": 0.42}
## Больше ноги вбок не увести: дальше таз вывернулся бы.
const MAX_YAW: float = 1.35
## Куда свободная рука касается земли.
const HAND := Vector3(0.52, 0.03, -0.5)
const LEGS: Array[Array] = [["thigh.R", "knee.R", "shin.R", "foot.R", "toe.R"], ["thigh.L", "knee.L", "shin.L", "foot.L", "toe.L"]]

## 0 — на ногах, 1 — едет.
var amount: float = 0.0
## Куда едем относительно взгляда фигуры, в радианах.
var yaw: float = 0.0

var _is_sliding: bool = false
var _time: float = 0.0
var _speed: float = 0.0
var _rest: Dictionary[String, Transform3D] = {}
var _skin_of_rest: String = "?"
var _dust: GPUParticles3D

@onready var _skeleton: Skeleton3D = get_skeleton()


func _ready() -> void:
	active = false


## Зовёт HeroMoves каждый шаг. velocity — скорость относительно фигуры, минус Z вперёд.
func advance(is_sliding: bool, velocity: Vector3, delta: float) -> void:
	if is_sliding and not _is_sliding:
		_measure()
		_time = 0.0
	_is_sliding = is_sliding
	_time += delta
	amount = move_toward(amount, float(is_sliding), delta / (DOWN_TIME if is_sliding else UP_TIME))
	_speed = Vector2(velocity.x, velocity.z).length()
	if is_sliding and _speed > 1.0:
		# Модель повёрнута к фигуре спиной, поэтому знаки обратные.
		var target: float = clampf(atan2(-velocity.x, -velocity.z), -MAX_YAW, MAX_YAW)
		yaw = target if _time < 0.05 else lerp_angle(yaw, target, 1.0 - exp(-12.0 * delta))
	active = amount > 0.001
	if _dust == null and is_sliding:
		_make_dust()
	if _dust:
		_dust.emitting = is_sliding and _speed > 3.0 and _time > 0.08


## Свободная рука едет ладонью по земле. Место в мире.
func get_hand_place() -> Vector3:
	return _skeleton.global_transform * (Basis(Vector3.UP, yaw) * HAND)


func _process_modification_with_delta(_delta: float) -> void:
	# Ноги выстреливают вперёд раньше, чем опускается таз. Встаём наоборот.
	var legs: float = smoothstep(0.0, 0.75, amount)
	var body: float = smoothstep(0.1 if _is_sliding else 0.0, 1.0, amount)
	var turn := Basis(Vector3.UP, yaw)
	# Неровности земли: чем быстрее едем, тем сильнее трясёт.
	var shake: float = (sin(_time * 47.0) + sin(_time * 31.0 + 1.3)) * 0.006 * clampf(_speed / 10.0, 0.0, 1.0)
	# Коснулся земли, чуть просел и выровнялся.
	var bump: float = -0.05 * sin(clampf((_time - DOWN_TIME) / 0.22, 0.0, 1.0) * PI) if _is_sliding else 0.0
	var hips: int = _skeleton.find_bone("hips")
	var neck: int = _skeleton.find_bone("neck.001")
	var gaze: Basis = _skeleton.get_bone_global_pose(neck).basis
	var pose: Transform3D = _skeleton.get_bone_global_pose(hips)
	pose.origin = pose.origin.lerp(turn * (HIPS + Vector3.UP * (shake - bump * 0.4)), body)
	_skeleton.set_bone_global_pose(hips, pose)
	for bone: String in LEAN:
		var lean: float = LEAN[bone] - bump * 1.6 + shake
		# Таз смотрит туда, куда едем, а грудь — туда, куда целимся.
		var own_yaw: float = yaw * (0.25 + 0.75 * inverse_lerp(LEAN.chest, LEAN.hips, LEAN[bone]))
		var side: float = 0.24 * LEAN[bone]
		_set_turn(bone, Basis(Vector3.UP, own_yaw) * Basis(Vector3.BACK, -side) * Basis(Vector3.RIGHT, -lean) * _rest[bone].basis, body)
	if not _is_sliding:
		# Встаёт рывком: корпус вперёд, таз догоняет.
		var push: float = sin(amount * PI)
		pose = _skeleton.get_bone_global_pose(hips)
		pose.origin += turn * Vector3(0.0, -0.17, -0.06) * push
		_skeleton.set_bone_global_pose(hips, pose)
		var bow := Quaternion(Vector3.RIGHT, 0.42 * push)
		for bone: String in ["spine1", "chest"]:
			var index: int = _skeleton.find_bone(bone)
			pose = _skeleton.get_bone_global_pose(index)
			pose.basis = Basis(bow) * pose.basis
			_skeleton.set_bone_global_pose(index, pose)
	# Корпус откинулся, а голова смотрит туда же, куда смотрела.
	pose = _skeleton.get_bone_global_pose(neck)
	pose.basis = gaze
	_skeleton.set_bone_global_pose(neck, pose)
	_place_leg(LEGS[0], turn * (FOOT_FRONT + Vector3.UP * shake), turn * KNEE_FRONT, turn * TOE_FRONT, legs)
	_place_leg(LEGS[1], turn * (FOOT_BACK + Vector3.UP * shake), turn * KNEE_BACK, turn * TOE_BACK, legs)


## Сгибает ногу так, чтобы щиколотка встала в точку foot, а колено смотрело в сторону pole.
func _place_leg(leg: Array, foot: Vector3, pole: Vector3, toe: Vector3, weight: float) -> void:
	var hip: Vector3 = _skeleton.get_bone_global_pose(_skeleton.find_bone(leg[0])).origin
	var thigh: float = _rest[leg[0]].origin.distance_to(_rest[leg[2]].origin)
	var shin: float = _rest[leg[2]].origin.distance_to(_rest[leg[3]].origin)
	var reach: Vector3 = foot - hip
	var distance: float = clampf(reach.length(), absf(thigh - shin) + 0.02, (thigh + shin) * 0.985)
	var way: Vector3 = reach.normalized()
	var along: float = (thigh ** 2 - shin ** 2 + distance ** 2) / (2.0 * distance)
	var out: float = sqrt(maxf(thigh ** 2 - along ** 2, 0.0))
	var bend: Vector3 = pole.slide(way).normalized()
	var knee: Vector3 = way * along + bend * out
	var upper: Basis = _aim_leg(leg[0], leg[2], knee, bend)
	_set_turn(leg[0], upper * _rest[leg[0]].basis, weight)
	_set_turn(leg[1], upper * _rest[leg[1]].basis, weight)
	_set_turn(leg[2], _aim_leg(leg[2], leg[3], way * distance - knee, bend) * _rest[leg[2]].basis, weight)
	var step: Basis = _aim_leg(leg[3], leg[4], toe, pole)
	_set_turn(leg[3], step * _rest[leg[3]].basis, weight)
	_set_turn(leg[4], step * _rest[leg[4]].basis, weight)


## Поворот, который направляет кость вдоль way, а её переднюю сторону — к front.
func _aim_leg(bone: String, next: String, way: Vector3, front: Vector3) -> Basis:
	var was: Vector3 = (_rest[next].origin - _rest[bone].origin).normalized()
	var face: Vector3 = Vector3.UP if bone.begins_with("foot") else Vector3.BACK
	return _frame(way, front) * _frame(was, face).inverse()


func _frame(way: Vector3, front: Vector3) -> Basis:
	var y: Vector3 = way.normalized()
	var z: Vector3 = front.slide(y).normalized()
	return Basis(y.cross(z), y, z)


func _set_turn(bone: String, target: Basis, weight: float) -> void:
	var index: int = _skeleton.find_bone(bone)
	var pose: Transform3D = _skeleton.get_bone_global_pose(index)
	var size: Vector3 = pose.basis.get_scale()
	var now: Quaternion = pose.basis.orthonormalized().get_rotation_quaternion()
	pose.basis = Basis(now.slerp(target.orthonormalized().get_rotation_quaternion(), weight)).scaled_local(size)
	_skeleton.set_bone_global_pose(index, pose)


## Поза, в которой сделана модель. У разных бойцов суставы на разных местах.
func _measure() -> void:
	var suit: Node = _skeleton.get_node_or_null(HeroSkins.SUIT)
	var who: String = suit.get_meta("file") if suit else ""
	if who == _skin_of_rest:
		return
	_skin_of_rest = who
	for bone: String in LEAN.keys() + LEGS[0] + LEGS[1]:
		_rest[bone] = HeroGear.get_bind_pose(_skeleton, bone).affine_inverse()


## Пыль из-под пятки, цвета здешней земли.
func _make_dust() -> void:
	if Network.mode == Network.Mode.SERVER:
		return
	var motion := ParticleProcessMaterial.new()
	motion.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	motion.emission_box_extents = Vector3(0.22, 0.02, 0.3)
	motion.direction = Vector3(0.0, 0.6, 1.0)
	motion.spread = 38.0
	motion.initial_velocity_min = 0.6
	motion.initial_velocity_max = 2.2
	motion.gravity = Vector3(0.0, 0.35, 0.0)
	motion.damping_min = 1.5
	motion.damping_max = 3.0
	motion.scale_min = 0.5
	motion.scale_max = 1.2
	motion.anim_offset_max = 1.0
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.12, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0.75), Color(1, 1, 1, 0)])
	var ramp := GradientTexture1D.new()
	ramp.gradient = fade
	motion.color_ramp = ramp
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 0.85
	var puff: ShaderMaterial = MobSmoke.create_material(Color(0.62, 0.59, 0.55), 0.7)
	puff.set_shader_parameter("use_ground", 0.6)
	puff.set_shader_parameter("soft", 1.0)
	quad.material = puff
	_dust = GPUParticles3D.new()
	_dust.amount = 28
	_dust.lifetime = 0.75
	_dust.process_material = motion
	_dust.draw_pass_1 = quad
	_dust.local_coords = false
	_dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_dust.visibility_range_end = 60.0
	_dust.position = Vector3(0.0, 0.12, 0.35)
	_dust.emitting = false
	_skeleton.add_child(_dust)
