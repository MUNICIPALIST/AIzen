class_name FighterView
extends Node3D
## Камера за спиной бойца, в которого вселился игрок, и его кнопки.
## Боец у игрока один, поэтому такая камера тоже одна: её держит Commander.

const HIT_LAYERS: int = 1 | 4 | 8
const AIM_RANGE: float = 70.0

var robot: Robot
## Открыто меню паузы или окно — боец стоит и ждёт.
var is_controlled: bool = true

var _arm := SpringArm3D.new()
var _camera := Camera3D.new()
var _wait_for_trigger: bool = false


func _init() -> void:
	name = "FighterView"
	top_level = true


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var shape := SphereShape3D.new()
	shape.radius = 0.25
	_arm.shape = shape
	_arm.collision_mask = 1
	_camera.fov = 70.0
	_arm.add_child(_camera)
	add_child(_arm)
	stop()


func start(value: Robot) -> void:
	robot = value
	robot.pilot.request(true)
	rotation = Vector3(0.0, robot.get_node("Visual").global_rotation.y, 0.0)
	_arm.rotation.x = -0.2
	_arm.spring_length = 2.4 + robot.aim_height * 2.0
	_wait_for_trigger = true
	_follow()
	_camera.make_current()
	_set_active(true)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func stop() -> void:
	if is_instance_valid(robot) and robot.is_inside_tree():
		robot.pilot.request(false)
	robot = null
	_set_active(false)


## Боец погиб, или его занял товарищ.
func is_lost(peer: int) -> bool:
	return not is_instance_valid(robot) or not robot.is_inside_tree() or not robot.health.is_alive() or robot.pilot.is_refused or robot.pilot.driver not in [0, peer]


func _set_active(value: bool) -> void:
	set_process(value)
	set_physics_process(value)
	set_process_unhandled_input(value)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and is_controlled:
		var turn: Vector2 = event.screen_relative * deg_to_rad(0.1) * GameSettings.mouse_speed
		rotation.y -= turn.x
		_arm.rotation.x = clampf(_arm.rotation.x - turn.y, deg_to_rad(-65.0), deg_to_rad(45.0))


func _process(_delta: float) -> void:
	if is_instance_valid(robot) and robot.is_inside_tree():
		_follow()


func _follow() -> void:
	global_position = robot.get_global_transform_interpolated().origin + Vector3.UP * (robot.aim_height * 1.5 + 0.6)


func _physics_process(delta: float) -> void:
	if not is_instance_valid(robot) or not robot.is_inside_tree():
		return
	var input: Vector2 = Input.get_vector("move_left", "move_right", "move_forward", "move_back") if is_controlled else Vector2.ZERO
	var is_pulled: bool = is_controlled and Input.is_action_pressed("shoot")
	if not is_pulled:
		_wait_for_trigger = false
	var way: Vector3 = Vector3(input.x, 0.0, input.y).rotated(Vector3.UP, rotation.y)
	robot.pilot.send(way, _find_aim(), is_pulled and not _wait_for_trigger, is_controlled and Input.is_action_just_pressed("jump"), delta)


## Куда смотрит прицел. Своих не замечаем: заряд пролетит сквозь них.
func _find_aim() -> Vector3:
	var from: Vector3 = global_position
	var to: Vector3 = from - _camera.global_basis.z * AIM_RANGE
	var hit: Dictionary = Team.cast_ray(get_world_3d(), from, to, HIT_LAYERS, [robot.get_rid()], robot.team)
	if hit.is_empty():
		return to
	# Заряды бойцов замечают только круглое тело врага, а не точную форму,
	# поэтому по врагу целимся в его середину.
	var victim: Variant = hit.collider.get("robot")
	return victim.get_aim_point() if victim is Robot else hit.position
