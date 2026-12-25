class_name HeroFall
extends SkeletonModifier3D
## Падение погибшего героя. Готовой анимации у модели нет, поэтому позу задаём
## сами: колени подгибаются (это делает HeroCrouch), тело валится на спину или
## на живот и ложится вдоль земли, даже на склоне. Пушка выпадает из руки.
## Стоит последним, после HeroAim.

## Сколько длится падение и когда тело касается земли, в секундах.
const TIME: float = 0.85
const HIT_TIME: float = 0.62
## Высота таза над землёй, в единицах скелета (одна — это 0.8 метра).
const HEIGHT_BACK: float = 0.17
const HEIGHT_FRONT: float = 0.24
## Куда смотрит каждая кость лежащего: X — влево от героя, Y — вверх, Z — к ногам.
## Записано для позы на спине.
const LIMBS_BACK: Dictionary[String, Array] = {
	"thigh.L": ["knee.L", Vector3(0.32, 0.62, 1.0)], "shin.L": ["foot.L", Vector3(0.1, -0.85, 0.75)],
	"thigh.R": ["knee.R", Vector3(-0.3, 0.02, 1.0)], "shin.R": ["foot.R", Vector3(-0.42, -0.05, 1.0)],
	"upper_arm.L": ["forearm.L", Vector3(1.0, -0.42, -0.15)], "forearm.L": ["hand.L", Vector3(0.75, -0.08, -0.85)],
	"upper_arm.R": ["forearm.R", Vector3(-1.0, -0.42, 0.45)], "forearm.R": ["hand.R", Vector3(-0.65, -0.08, 1.0)],
}
const LIMBS_FRONT: Dictionary[String, Array] = {
	"thigh.L": ["knee.L", Vector3(0.42, 0.0, 1.0)], "shin.L": ["foot.L", Vector3(0.05, 0.04, 1.0)],
	"thigh.R": ["knee.R", Vector3(-0.16, 0.0, 1.0)], "shin.R": ["foot.R", Vector3(-0.24, 0.04, 1.0)],
	"upper_arm.L": ["forearm.L", Vector3(1.0, -0.05, -0.45)], "forearm.L": ["hand.L", Vector3(0.15, -0.08, -1.0)],
	"upper_arm.R": ["forearm.R", Vector3(-0.8, -0.05, 0.6)], "forearm.R": ["hand.R", Vector3(-0.35, -0.08, 1.0)],
}
const BODY: Array[String] = ["hips", "spine1", "spine2", "chest", "neck", "neck.001"]

var is_down: bool = false

var _time: float = 0.0
var _is_front: bool = false
## Наклон земли под телом и её высота под тазом, в единицах скелета.
var _slope: float = 0.0
var _ground: float = 0.0
var _gun: RigidBody3D
## Позы костей, в которых сделана модель: стоит прямо, руки в стороны.
var _rest: Dictionary[String, Transform3D] = {}

@onready var _skeleton: Skeleton3D = get_skeleton()
@onready var _crouch: HeroCrouch = _skeleton.get_node("Crouch")


func _ready() -> void:
	active = false


## Начинает падение. want_front — герой бежал вперёд или уже лежал на животе.
func drop(hero: Player, want_front: bool) -> void:
	if _rest.is_empty():
		for bone: String in BODY + LIMBS_BACK.keys():
			_rest[bone] = _get_rest(bone)
			if LIMBS_BACK.has(bone):
				_rest[LIMBS_BACK[bone][0]] = _get_rest(LIMBS_BACK[bone][0])
	_time = 0.0
	is_down = true
	active = true
	_is_front = want_front
	# За спиной стена — падаем в другую сторону.
	if not hero.is_prone and _is_blocked(hero, _is_front) and not _is_blocked(hero, not _is_front):
		_is_front = not _is_front
	_drop_gun(hero)


func stand_up() -> void:
	is_down = false
	active = false
	_crouch.amount = 0.0
	if is_instance_valid(_gun):
		_gun.queue_free()
	var mount: Node3D = _skeleton.get_node_or_null("WeaponMount")
	if mount:
		mount.show()


func _process(delta: float) -> void:
	if not is_down:
		return
	_time += delta
	if _crouch.prone < 0.5:
		_crouch.amount = move_toward(_crouch.amount, 1.0, delta * 4.0)
	_feel_ground(delta)


func _process_modification_with_delta(_delta: float) -> void:
	if not is_down:
		return
	# Падает всё быстрее, у земли чуть подпрыгивает.
	var part: float = clampf((_time - 0.12) / (HIT_TIME - 0.12), 0.0, 1.0)
	var weight: float = part * part
	var bounce: float = 0.0
	if _time > HIT_TIME:
		bounce = sin(clampf((_time - HIT_TIME) / (TIME - HIT_TIME), 0.0, 1.0) * PI) * 0.06
	# Лежащий головой назад смотрит вверх, головой вперёд — вниз.
	var side: float = 1.0 if _is_front else -1.0
	var lean := Basis(Vector3.RIGHT, side * PI / 2.0)
	var slope := Basis(Vector3.RIGHT, _slope)
	var hips: int = _skeleton.find_bone("hips")
	var pose: Transform3D = _skeleton.get_bone_global_pose(hips)
	var height: float = _ground + (HEIGHT_FRONT if _is_front else HEIGHT_BACK) + bounce
	pose.origin = pose.origin.lerp(Vector3(pose.origin.x, height, pose.origin.z * 0.5), weight)
	_skeleton.set_bone_global_pose(hips, pose)
	for bone: String in BODY:
		var turn: Basis = slope * lean
		if not _is_front and bone != "hips":
			# Голова у героя толще туловища, поэтому плечи лежат чуть выше таза.
			turn = Basis(Vector3.RIGHT, 0.15) * turn
		if bone == "chest":
			# Грудь чуть приподнята и повёрнута: ровная доска выглядит неживой.
			turn = turn * Basis(Vector3.UP, 0.12)
		elif bone == "neck.001":
			turn = turn * Basis(Vector3.UP, 0.75) * Basis(Vector3.RIGHT, -0.12 * side)
		_set_turn(bone, turn * _rest[bone].basis.orthonormalized(), weight)
	var limbs: Dictionary[String, Array] = LIMBS_FRONT if _is_front else LIMBS_BACK
	for bone: String in limbs:
		var way: Vector3 = limbs[bone][1]
		# В таблице Z смотрит к ногам, а у лежащего на животе ноги позади.
		way.z *= -side
		var own: Basis = lean * _rest[bone].basis.orthonormalized()
		var now: Vector3 = lean * (_rest[limbs[bone][0]].origin - _rest[bone].origin)
		var turn := Basis(Quaternion(now.normalized(), way.normalized()))
		_set_turn(bone, slope * turn * own, weight)


func _set_turn(bone: String, target: Basis, weight: float) -> void:
	var index: int = _skeleton.find_bone(bone)
	var pose: Transform3D = _skeleton.get_bone_global_pose(index)
	var size: Vector3 = pose.basis.get_scale()
	var now: Quaternion = pose.basis.orthonormalized().get_rotation_quaternion()
	pose.basis = Basis(now.slerp(target.orthonormalized().get_rotation_quaternion(), weight)).scaled_local(size)
	_skeleton.set_bone_global_pose(index, pose)


func _get_rest(bone: String) -> Transform3D:
	return HeroGear.get_bind_pose(_skeleton, bone).affine_inverse()


## Мешает ли что-нибудь лечь в эту сторону.
func _is_blocked(hero: Player, to_front: bool) -> bool:
	var from: Vector3 = hero.global_position + Vector3.UP * 0.6
	var way: Vector3 = _skeleton.global_basis.z.normalized() * (1.5 if to_front else -1.5)
	return not _cast(from, from + way).is_empty()


## Смотрит, как идёт земля под головой и под ногами.
func _feel_ground(delta: float) -> void:
	var middle: Vector3 = _skeleton.global_position
	var way: Vector3 = _skeleton.global_basis.z.normalized() * 0.75
	var heights: Array[float] = []
	for point: Vector3 in [middle - way, middle + way]:
		var hit: Dictionary = _cast(point + Vector3.UP * 0.7, point + Vector3.DOWN * 0.7)
		# Край обрыва: там тело просто лежит ровно.
		heights.append(hit.position.y - middle.y if hit else 0.0)
	var weight: float = 1.0 - exp(-14.0 * delta)
	_slope = lerpf(_slope, -atan2(heights[1] - heights[0], 1.5), weight)
	_ground = lerpf(_ground, (heights[0] + heights[1]) * 0.5 / _skeleton.global_basis.get_scale().y, weight)


func _cast(from: Vector3, to: Vector3) -> Dictionary:
	return _skeleton.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 1))


## Пушка выпадает и летит как обычный предмет.
func _drop_gun(hero: Player) -> void:
	var mount: Node3D = _skeleton.get_node_or_null("WeaponMount")
	if mount == null or mount.get_child_count() == 0 or Network.mode == Network.Mode.SERVER:
		return
	var model: Node3D = mount.get_child(-1)
	mount.hide()
	_gun = RigidBody3D.new()
	_gun.collision_layer = 0
	_gun.collision_mask = 1
	_gun.mass = 3.0
	# Лёгкая и быстрая: без этого пролетала бы сквозь землю.
	_gun.continuous_cd = true
	_gun.angular_damp = 1.5
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.09, 0.2, 0.75)
	shape.shape = box
	shape.position = Vector3(0.0, 0.08, -0.25)
	_gun.add_child(shape)
	var copy: Node3D = model.duplicate()
	copy.transform = Transform3D.IDENTITY
	_gun.add_child(copy)
	for mesh: MeshInstance3D in copy.find_children("*", "MeshInstance3D", true, false):
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	hero.get_parent().add_child(_gun)
	var place: Transform3D = model.global_transform.orthonormalized()
	# Рука с пушкой могла быть у самой стены: начинаем чуть ближе к телу.
	place.origin = place.origin.lerp(hero.global_position + Vector3.UP, 0.3)
	_gun.global_transform = place
	_gun.reset_physics_interpolation()
	_gun.linear_velocity = hero.velocity * 0.4 + hero.global_basis.y * 1.8 + _skeleton.global_basis.x.normalized() * -1.2
	_gun.angular_velocity = Vector3(randf_range(-4, 4), randf_range(-3, 3), randf_range(-4, 4))


func _exit_tree() -> void:
	if is_instance_valid(_gun):
		_gun.queue_free()
