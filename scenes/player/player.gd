class_name Player
extends CharacterBody3D
## Герой от третьего лица: ходьба, бег, прыжок, камера за спиной и стрельба.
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
## Сдвиг камеры вправо, чтобы герой не закрывал прицел.
@export var shoulder_offset: float = 0.65

@export_group("Прицеливание")
## Скорость шага с зажатой правой кнопкой мыши.
@export var aim_walk_speed: float = 3.0
## Расстояние от камеры до героя: обычное и при прицеливании.
@export var camera_distance: float = 3.5
@export var aim_camera_distance: float = 1.8
## Угол обзора в градусах. Меньше угол — сильнее приближение.
@export var camera_fov: float = 70.0
@export var aim_camera_fov: float = 50.0
## Как быстро камера приближается и отдаляется.
@export var aim_blend_speed: float = 12.0

## Ниже этой высоты считаем, что герой выпал с уровня.
const FALL_LIMIT: float = -20.0
## Сколько секунд после выстрела герой ещё смотрит туда, куда целился.
const COMBAT_STANCE_TIME: float = 0.6
## Дальность, на которой ищем точку под прицелом.
const AIM_RANGE: float = 100.0
## Слой физики «мир»: стены и блоки. Роботы на другом слое.
const WORLD_LAYER: int = 1

var _spawn_transform: Transform3D
## Курсор захвачен игрой, значит, игрок управляет героем.
var _is_controlled: bool = false
var _is_aiming: bool = false
var _stance_time_left: float = 0.0
## Клик по кнопке меню не должен стрелять, когда игра продолжится.
var _wait_for_trigger_release: bool = false
## Насколько камеру можно сдвинуть вбок, не задев стену.
var _free_shoulder_offset: float = 0.0

@onready var health: Health = $Health
@onready var _visual: Node3D = $Visual
@onready var _camera_pivot: Node3D = $CameraPivot
@onready var _spring_arm: SpringArm3D = $CameraPivot/SpringArm3D
@onready var _camera: Camera3D = $CameraPivot/SpringArm3D/Camera3D
@onready var _blaster: Blaster = $Visual/Blaster
@onready var _animation: HeroAnimation = $AnimationTree


## Вызывается один раз, когда герой появился в игре.
func _ready() -> void:
	_spawn_transform = global_transform
	# Камера не должна упираться в самого героя.
	_spring_arm.add_excluded_object(get_rid())
	_free_shoulder_offset = shoulder_offset
	set_controlled(true)
	health.died.connect(_die)


## Вызывается на каждое событие ввода: движение мыши, клик, клавиша.
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and _is_controlled:
		_rotate_camera(event.screen_relative)


## Вызывается каждый кадр (на твоём мониторе до 180 раз в секунду).
func _process(delta: float) -> void:
	# Физика считается 60 раз в секунду, а кадров больше. Берём сглаженное
	# положение героя, чтобы камера не дёргалась.
	var body_position: Vector3 = get_global_transform_interpolated().origin
	_camera_pivot.global_position = body_position + Vector3.UP * camera_height
	_update_camera_zoom(delta)


## Вызывается ровно 60 раз в секунду. Всё движение считаем здесь.
func _physics_process(delta: float) -> void:
	if not health.is_alive():
		return

	_is_aiming = _is_controlled and Input.is_action_pressed("aim")
	_stance_time_left -= delta
	_measure_shoulder_space()

	_apply_gravity_and_jump(delta)
	_apply_movement(delta)
	# Двигает тело по velocity и само обрабатывает стены, пол и склоны.
	move_and_slide()
	_update_weapon(delta)
	_update_animation(delta)

	if global_position.y < FALL_LIMIT:
		_respawn()


## Этот метод вызывает заряд робота.
func take_damage(amount: int) -> void:
	health.take_damage(amount)


## Точка, в которую целятся враги: грудь героя.
func get_aim_point() -> Vector3:
	return global_position + Vector3.UP * 1.1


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

	var speed: float = walk_speed
	if _is_aiming:
		speed = aim_walk_speed
	elif Input.is_action_pressed("sprint"):
		speed = sprint_speed
	var acceleration: float = ground_acceleration if is_on_floor() else air_acceleration

	# Меняем только горизонтальную скорость, вертикальной занят прыжок.
	var horizontal := Vector3(velocity.x, 0.0, velocity.z)
	horizontal = horizontal.move_toward(direction * speed, acceleration * delta)
	velocity.x = horizontal.x
	velocity.z = horizontal.z

	var is_in_stance: bool = _is_in_combat_stance()
	if is_in_stance or not direction.is_zero_approx():
		# Целится — смотрит вслед за камерой, просто бежит — куда бежит.
		# В Godot «вперёд» — это минус Z, отсюда минусы.
		var target_angle: float = _camera_pivot.rotation.y if is_in_stance else atan2(-direction.x, -direction.z)
		var weight: float = 1.0 - exp(-turn_speed * delta)
		_visual.rotation.y = lerp_angle(_visual.rotation.y, target_angle, weight)


func _is_in_combat_stance() -> bool:
	return _is_aiming or _stance_time_left > 0.0


func _update_weapon(delta: float) -> void:
	# Невидимая линия выстрела наклоняется вверх и вниз вслед за камерой.
	var target_pitch: float = _spring_arm.rotation.x if _is_in_combat_stance() else 0.0
	_blaster.rotation.x = lerp_angle(_blaster.rotation.x, target_pitch, 1.0 - exp(-turn_speed * delta))

	if not Input.is_action_pressed("shoot"):
		_wait_for_trigger_release = false
		return
	if not _is_controlled or _wait_for_trigger_release:
		return

	_stance_time_left = COMBAT_STANCE_TIME
	if _blaster.can_shoot():
		# Перед выстрелом сразу разворачиваемся, чтобы не стрелять из-за спины.
		_visual.rotation.y = _camera_pivot.rotation.y
		_blaster.rotation.x = _spring_arm.rotation.x
		var body_point: Vector3 = global_position + Vector3.UP * _blaster.position.y
		_animation.raise_gun(_spring_arm.rotation.x)
		_blaster.shoot(_find_aim_point(), body_point, _animation.get_barrel_tip(), [get_rid()])


## Рассказывает анимациям, что сейчас делает герой.
func _update_animation(delta: float) -> void:
	var local_velocity: Vector3 = _visual.global_basis.inverse() * velocity
	_animation.update(local_velocity, is_on_floor(), _is_in_combat_stance(), _spring_arm.rotation.x, delta)


## Находит точку в мире, на которую указывает прицел.
func _find_aim_point() -> Vector3:
	# Луч начинаем рядом с героем, а не от камеры: иначе можно «попасть»
	# в предмет, который стоит между камерой и героем.
	var from: Vector3 = _spring_arm.global_position
	var to: Vector3 = from - _camera.global_basis.z * AIM_RANGE
	var query := PhysicsRayQueryParameters3D.create(from, to, Blaster.HIT_LAYERS, [get_rid()])
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	return hit.position if hit else to


## Проверяет, сколько места справа от героя: камера не должна уйти в стену.
func _measure_shoulder_space() -> void:
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = _spring_arm.shape
	query.transform.origin = global_position + Vector3.UP * camera_height
	query.motion = _camera_pivot.global_basis.x * shoulder_offset
	query.exclude = [get_rid()]
	# Роботы камере не мешают, только стены.
	query.collision_mask = WORLD_LAYER
	var safe_part: float = get_world_3d().direct_space_state.cast_motion(query)[0]
	_free_shoulder_offset = shoulder_offset * safe_part


func _update_camera_zoom(delta: float) -> void:
	var weight: float = 1.0 - exp(-aim_blend_speed * delta)
	var distance: float = aim_camera_distance if _is_aiming else camera_distance
	_spring_arm.spring_length = lerpf(_spring_arm.spring_length, distance, weight)
	_camera.fov = lerpf(_camera.fov, aim_camera_fov if _is_aiming else camera_fov, weight)
	# От стены отодвигаемся сразу, обратно возвращаемся плавно.
	var offset: float = lerpf(_spring_arm.position.x, _free_shoulder_offset, weight)
	_spring_arm.position.x = minf(offset, _free_shoulder_offset)


## Захватывает курсор для игры или отпускает его. Вызывает меню.
func set_controlled(value: bool) -> void:
	_is_controlled = value
	_wait_for_trigger_release = value
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if value else Input.MOUSE_MODE_VISIBLE


func _rotate_camera(mouse_delta: Vector2) -> void:
	# При приближении мышь замедляется, чтобы было легче целиться.
	mouse_delta *= _camera.fov / camera_fov
	# Влево/вправо крутим опору, вверх/вниз — только «палку» с камерой.
	_camera_pivot.rotation.y -= deg_to_rad(mouse_delta.x * mouse_sensitivity)
	var pitch: float = _spring_arm.rotation.x - deg_to_rad(mouse_delta.y * mouse_sensitivity)
	_spring_arm.rotation.x = clampf(pitch, deg_to_rad(min_pitch), deg_to_rad(max_pitch))


func _respawn() -> void:
	global_transform = _spawn_transform
	velocity = Vector3.ZERO
	# Это мгновенный перенос, сглаживать его не нужно.
	reset_physics_interpolation()


## Герой падает. Меню поражения откроет GameMenu.
func _die() -> void:
	_is_aiming = false
	# Замирает в последней позе и падает.
	_animation.active = false
	var tween: Tween = create_tween()
	tween.tween_property(_visual, "rotation:x", PI / 2.0, 0.4).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
