class_name Player
extends CharacterBody3D
## Герой от третьего лица: ходьба, бег, прыжок и камера за спиной.
##
## Переменные с @export видны в редакторе: выбери узел Player и меняй их
## в панели «Инспектор» справа, код трогать не нужно.

@export_group("Движение")
## Скорость шага, метров в секунду.
@export var walk_speed: float = 5.0
## Скорость бега (с зажатым Shift).
@export var sprint_speed: float = 8.5
## Как быстро герой разгоняется и тормозит на земле.
@export var ground_acceleration: float = 50.0
## То же в воздухе. Меньше, поэтому в прыжке труднее сменить направление.
@export var air_acceleration: float = 15.0
## Как быстро фигура поворачивается туда, куда бежит.
@export var turn_speed: float = 12.0

@export_group("Прыжок")
## Высота прыжка в метрах.
@export var jump_height: float = 1.3
## Во сколько раз гравитация сильнее обычной. С 1.0 прыжок кажется «лунным».
@export var gravity_scale: float = 2.0

@export_group("Камера")
## Поворот в градусах на один пиксель движения мыши.
@export var mouse_sensitivity: float = 0.1
## Насколько низко и высоко можно смотреть, в градусах.
@export var min_pitch: float = -70.0
@export var max_pitch: float = 60.0
## Высота точки, вокруг которой вращается камера.
@export var camera_height: float = 1.55

## Ниже этой высоты считаем, что герой выпал с уровня.
const FALL_LIMIT: float = -20.0

var _spawn_transform: Transform3D

@onready var _visual: Node3D = $Visual
@onready var _camera_pivot: Node3D = $CameraPivot
@onready var _spring_arm: SpringArm3D = $CameraPivot/SpringArm3D


## Вызывается один раз, когда герой появился в игре.
func _ready() -> void:
	_spawn_transform = global_transform
	# Камера не должна упираться в самого героя.
	_spring_arm.add_excluded_object(get_rid())
	# Прячем курсор и «запираем» его в окне.
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## Вызывается на каждое событие ввода: движение мыши, клик, клавиша.
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseButton and event.pressed:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_rotate_camera(event.screen_relative)


## Вызывается каждый кадр (на твоём мониторе до 180 раз в секунду).
func _process(_delta: float) -> void:
	# Физика считается 60 раз в секунду, а кадров больше. Берём сглаженное
	# положение героя, чтобы камера не дёргалась.
	var body_position: Vector3 = get_global_transform_interpolated().origin
	_camera_pivot.global_position = body_position + Vector3.UP * camera_height


## Вызывается ровно 60 раз в секунду. Всё движение считаем здесь.
func _physics_process(delta: float) -> void:
	_apply_gravity_and_jump(delta)
	_apply_movement(delta)
	# Двигает тело по velocity и само обрабатывает стены, пол и склоны.
	move_and_slide()

	if global_position.y < FALL_LIMIT:
		_respawn()


func _apply_gravity_and_jump(delta: float) -> void:
	var gravity: Vector3 = get_gravity() * gravity_scale
	if not is_on_floor():
		velocity += gravity * delta
	elif Input.is_action_just_pressed("jump"):
		# Формула из школьной физики: какая скорость нужна для такой высоты.
		velocity.y = sqrt(2.0 * gravity.length() * jump_height)


func _apply_movement(delta: float) -> void:
	# x: влево/вправо, y: вперёд/назад. По диагонали не быстрее, чем прямо.
	var input: Vector2 = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	# Поворачиваем направление вслед за камерой: W всегда «от камеры».
	var direction: Vector3 = Vector3(input.x, 0.0, input.y).rotated(Vector3.UP, _camera_pivot.rotation.y)

	var speed: float = sprint_speed if Input.is_action_pressed("sprint") else walk_speed
	var acceleration: float = ground_acceleration if is_on_floor() else air_acceleration

	# Меняем только горизонтальную скорость, вертикальной занят прыжок.
	var horizontal := Vector3(velocity.x, 0.0, velocity.z)
	horizontal = horizontal.move_toward(direction * speed, acceleration * delta)
	velocity.x = horizontal.x
	velocity.z = horizontal.z

	if not direction.is_zero_approx():
		# В Godot «вперёд» — это минус Z, отсюда минусы.
		var target_angle: float = atan2(-direction.x, -direction.z)
		var weight: float = 1.0 - exp(-turn_speed * delta)
		_visual.rotation.y = lerp_angle(_visual.rotation.y, target_angle, weight)


func _rotate_camera(mouse_delta: Vector2) -> void:
	# Влево/вправо крутим опору, вверх/вниз — только «палку» с камерой.
	_camera_pivot.rotation.y -= deg_to_rad(mouse_delta.x * mouse_sensitivity)
	var pitch: float = _spring_arm.rotation.x - deg_to_rad(mouse_delta.y * mouse_sensitivity)
	_spring_arm.rotation.x = clampf(pitch, deg_to_rad(min_pitch), deg_to_rad(max_pitch))


func _respawn() -> void:
	global_transform = _spawn_transform
	velocity = Vector3.ZERO
	# Это мгновенный перенос, сглаживать его не нужно.
	reset_physics_interpolation()
