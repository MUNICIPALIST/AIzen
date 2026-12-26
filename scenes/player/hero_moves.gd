class_name HeroMoves
extends Node
## Приёмы героя: подкат (Ctrl на бегу), перекат (C), бег по стене (прыжок
## вдоль стены с зажатым Shift) и удар вблизи (X). Одно движение перетекает
## в другое: из подката можно прыгнуть, со стены — оттолкнуться.

enum Kind { NONE, SLIDE, ROLL, WALL_LEFT, WALL_RIGHT, MELEE, FINISH }

const SLIDE_SPEED: float = 11.5
const SLIDE_END_SPEED: float = 5.0
## Насколько трение гасит подкат за секунду: по ровному он длится 0.8 с.
const SLIDE_FRICTION: float = 8.1
## С горы разгоняет, в гору тормозит. Быстрее и дольше этого не бывает.
const SLIDE_SLOPE: float = 20.0
const SLIDE_MAX_SPEED: float = 14.0
const SLIDE_MAX_TIME: float = 2.6
const SLIDE_WAIT: float = 0.5
## Ctrl в прыжке нажали чуть раньше земли: подкат начнётся при касании.
const SLIDE_MEMORY: float = 0.3
## Подкат начинается только с хорошего разбега.
const SLIDE_MIN_SPEED: float = 6.5
const ROLL_TIME: float = 0.5
const ROLL_SPEED: float = 9.5
const ROLL_WAIT: float = 0.9
const WALL_TIME: float = 1.3
const WALL_SPEED: float = 9.0
const WALL_REACH: float = 0.75
const WALL_JUMP: float = 6.5
const MELEE_TIME: float = 0.32
const MELEE_WAIT: float = 0.75
const MELEE_RANGE: float = 2.6
const MELEE_DAMAGE: int = 6
## Моба с такой долей здоровья удар добивает сразу.
const FINISH_SHARE: float = 0.4
## Добивание: с такого расстояния герой сам влетает в слабого врага.
## Великана можно добить, когда у него осталось совсем мало.
const FINISH_REACH: float = 5.5
const FINISH_SPEED: float = 22.0
const FINISH_TIME: float = 0.4
const GIANT_SHARE: float = 0.2
## Замедление в миг удара: доля обычной скорости и сколько оно длится.
const SLOW_SPEED: float = 0.25
const SLOW_TIME: float = 0.13

var kind: Kind = Kind.NONE
var _time: float = 0.0
var _way: Vector3
var _normal: Vector3
var _roll_wait: float = 0.0
var _slide_wait: float = 0.0
var _slide_wish: float = 0.0
var _slide_speed: float = 0.0
var _melee_wait: float = 0.0
var _prey: Robot
## По одной и той же стене второй раз бежать можно, только коснувшись земли.
var _last_normal: Vector3
var _lean: float = 0.0
var _tilt: float = 0.0
var _spin: float = 0.0
## Нормаль земли под подкатом, чтобы тело лежало вдоль склона.
var _ground := Vector3.UP

@onready var _hero: Player = get_parent()
@onready var _model: Node3D = _hero.get_node("Visual/Model")
@onready var _rest: Transform3D = _model.transform
@onready var _pose: HeroSlide = _model.get_node("Robot_Skeleton/Skeleton3D/Slide")


## Решает, что делать в этом кадре. Возвращает true, если скоростью героя
## сейчас управляет приём, а не обычная ходьба.
func advance(delta: float) -> bool:
	_roll_wait -= delta
	_slide_wait -= delta
	_melee_wait -= delta
	_slide_wish -= delta
	if _hero.is_controlled() and Input.is_action_just_pressed("crouch"):
		_slide_wish = SLIDE_MEMORY
	if _hero.is_on_floor():
		_last_normal = Vector3.ZERO
	if kind == Kind.NONE:
		_try_start()
	match kind:
		Kind.SLIDE:
			return _slide(delta)
		Kind.ROLL:
			return _roll(delta)
		Kind.WALL_LEFT, Kind.WALL_RIGHT:
			return _run_on_wall(delta)
		Kind.MELEE:
			return _strike(delta)
		Kind.FINISH:
			return _fly_to_prey(delta)
	return false


func stop() -> void:
	kind = Kind.NONE


## Тело сжато: пролезает под низким и за укрытием не видно.
func is_low() -> bool:
	return kind == Kind.SLIDE or kind == Kind.ROLL


## В середине переката в героя не попасть.
func is_dodging() -> bool:
	return kind == Kind.FINISH or (kind == Kind.ROLL and _time > 0.05 and _time < 0.38)


func can_shoot() -> bool:
	return kind not in [Kind.ROLL, Kind.MELEE, Kind.FINISH]


## Наклон камеры в радианах: по стене и в подкате.
func get_camera_roll() -> float:
	return _lean * 0.14


func _get_input() -> Vector3:
	var input: Vector2 = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	return Vector3(input.x, 0.0, input.y).rotated(Vector3.UP, _hero.get_view_yaw())


func _try_start() -> void:
	if not _hero.is_controlled() or _hero.is_prone or _hero.vehicle:
		return
	var flat: Vector3 = _hero.velocity * Vector3(1, 0, 1)
	var wish: Vector3 = _get_input()
	if Input.is_action_just_pressed("melee") and _melee_wait <= 0.0:
		_prey = find_prey()
		if _prey:
			_melee_wait = MELEE_WAIT
			_begin(Kind.FINISH, _prey.global_position - _hero.global_position)
			return
		_begin(Kind.MELEE, -_hero.get_view_basis().z * Vector3(1, 0, 1))
		_hit()
	elif _hero.is_on_floor() and Input.is_action_just_pressed("roll") and _roll_wait <= 0.0:
		_begin(Kind.ROLL, wish if wish.length() > 0.1 else -_hero.get_view_basis().z * Vector3(1, 0, 1))
		_roll_wait = ROLL_WAIT
	elif _hero.is_on_floor() and _slide_wish > 0.0 and Input.is_action_pressed("crouch") and flat.length() > SLIDE_MIN_SPEED and _slide_wait <= 0.0:
		_begin(Kind.SLIDE, flat)
		_slide_wish = 0.0
		_slide_speed = clampf(flat.length(), SLIDE_SPEED, SLIDE_MAX_SPEED)
	elif not _hero.is_on_floor() and Input.is_action_pressed("sprint") and flat.length() > 4.5 and _hero.velocity.y < 4.0 and wish.length() > 0.5:
		_find_wall(flat.normalized())


func _begin(value: Kind, way: Vector3) -> void:
	kind = value
	_time = 0.0
	_way = way.normalized()
	_hero.play_move_sound(value)


func _slide(delta: float) -> bool:
	_time += delta
	var steer: Vector3 = _get_input()
	_way = (_way + steer * delta * 1.5).normalized()
	# Наклон пола вдоль движения: плюс — едем вниз.
	var downhill: float = _hero.get_floor_normal().dot(_way) if _hero.is_on_floor() else 0.0
	_slide_speed = minf(_slide_speed + (downhill * SLIDE_SLOPE - SLIDE_FRICTION) * delta, SLIDE_MAX_SPEED)
	_slide_wait = SLIDE_WAIT
	var fall: float = _hero.velocity.y
	_hero.velocity = _way * _slide_speed + Vector3.UP * (fall + _hero.get_gravity().y * _hero.gravity_scale * delta if not _hero.is_on_floor() else -0.5)
	if Input.is_action_just_pressed("jump") and _hero.is_on_floor():
		# Прыжок из подката сохраняет разгон.
		_hero.velocity.y = sqrt(2.0 * _hero.get_gravity_force() * _hero.jump_height)
		stop()
	elif _slide_speed <= SLIDE_END_SPEED or _time >= SLIDE_MAX_TIME or (_time > 0.15 and _hero.get_real_velocity().length() < 2.0) or not _hero.is_on_floor() and _time > 0.3:
		stop()
	return true


func _roll(delta: float) -> bool:
	_time += delta
	var fall: float = _hero.velocity.y + _hero.get_gravity().y * _hero.gravity_scale * delta
	_hero.velocity = _way * ROLL_SPEED * (1.0 - 0.45 * _time / ROLL_TIME) + Vector3.UP * (-0.5 if _hero.is_on_floor() else fall)
	if _time >= ROLL_TIME:
		stop()
	return true


## Ищет стену сбоку от того, куда бежит герой.
func _find_wall(forward: Vector3) -> void:
	for side: float in [-1.0, 1.0]:
		var hit: Dictionary = _touch_wall(forward.cross(Vector3.UP) * side)
		if hit.is_empty() or hit.normal.dot(_last_normal) > 0.9 or absf(forward.dot(hit.normal)) > 0.75:
			continue
		_normal = hit.normal
		_last_normal = _normal
		_begin(Kind.WALL_RIGHT if side > 0.0 else Kind.WALL_LEFT, forward.slide(_normal))
		_hero.velocity.y = maxf(_hero.velocity.y, 2.2)
		return


## Стена должна быть ровной и выше пояса, иначе это просто ящик.
func _touch_wall(way: Vector3) -> Dictionary:
	var space: PhysicsDirectSpaceState3D = _hero.get_world_3d().direct_space_state
	var result: Dictionary = {}
	for height: float in [0.4, 1.3]:
		var from: Vector3 = _hero.global_position + Vector3.UP * height
		result = space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + way * WALL_REACH, Player.WORLD_LAYER))
		if result.is_empty() or absf(result.normal.y) > 0.25:
			return {}
	return result


func _run_on_wall(delta: float) -> bool:
	_time += delta
	var hit: Dictionary = _touch_wall(-_normal)
	if Input.is_action_just_pressed("jump"):
		_hero.velocity = _way * WALL_SPEED * 0.8 + _normal * WALL_JUMP * 0.75 + Vector3.UP * WALL_JUMP
		stop()
		return true
	if hit.is_empty() or _time >= WALL_TIME or not Input.is_action_pressed("sprint") or _get_input().dot(_way) < 0.2 or (_hero.is_on_floor() and _time > 0.1):
		stop()
		return false
	_normal = hit.normal
	_way = _way.slide(_normal).normalized()
	# Сначала чуть вверх, под конец стена уже не держит.
	var fall: float = _hero.velocity.y - _hero.get_gravity_force() * lerpf(0.08, 0.4, _time / WALL_TIME) * delta
	_hero.velocity = _way * WALL_SPEED - _normal * 1.0 + Vector3.UP * fall
	return true


# --- Удар вблизи ---

func _hit() -> void:
	_melee_wait = MELEE_WAIT
	var victim: Node3D = find_victim()
	if victim == null:
		return
	var to: Vector3 = (victim.global_position - _hero.global_position) * Vector3(1, 0, 1)
	_way = to.normalized()
	if victim is Robot:
		var robot: Robot = victim
		var is_finish: bool = robot.is_head_deadly and robot.health.current <= robot.health.maximum * FINISH_SHARE
		var damage: int = robot.health.current if is_finish else MELEE_DAMAGE
		robot.feel_hit(Robot.Part.BLAST, _way, damage)
		robot.take_damage(damage)
		_hero.hit_confirmed.emit(is_finish or robot.health.current <= 0, false)
	else:
		victim.take_damage(3, Player.Source.MELEE, _hero.get_title())
		_hero.hit_confirmed.emit(false, false)
	CameraShake.add(_hero.get_viewport().get_camera_3d(), _hero.global_position, 0.5)


## Слабый враг, которого можно добить: он перед героем и ничем не закрыт.
func find_prey() -> Robot:
	var look: Vector3 = -_hero.get_view_basis().z
	var best: Robot = null
	var best_part: float = 0.8
	for robot: Robot in _hero.get_tree().get_nodes_in_group("enemies"):
		if robot.team == _hero.team or not robot.health.is_alive() or robot is Boss or robot.is_cloaked:
			continue
		if robot.health.current > robot.health.maximum * (FINISH_SHARE if robot.is_head_deadly else GIANT_SHARE):
			continue
		var way: Vector3 = robot.get_aim_point() - _hero.get_aim_point()
		if way.length() > FINISH_REACH + (0.0 if robot.is_head_deadly else 2.0) or look.dot(way.normalized()) < best_part:
			continue
		var wall := PhysicsRayQueryParameters3D.create(_hero.get_aim_point(), robot.get_aim_point(), Player.WORLD_LAYER)
		if _hero.get_world_3d().direct_space_state.intersect_ray(wall).is_empty():
			best = robot
			best_part = look.dot(way.normalized())
	return best


## Герой летит в цель. Долетел — удар, взрыв, немного здоровья и патронов.
func _fly_to_prey(delta: float) -> bool:
	_time += delta
	if not is_instance_valid(_prey) or not _prey.health.is_alive() or _time > FINISH_TIME:
		stop()
		return true
	var way: Vector3 = _prey.get_aim_point() - _hero.get_aim_point()
	if way.length() > (1.5 if _prey.is_head_deadly else 3.0):
		_hero.velocity = way.normalized() * FINISH_SPEED
		return true
	var push: Vector3 = way.normalized()
	var point: Vector3 = _prey.get_aim_point()
	_prey.feel_hit(Robot.Part.BLAST, push, _prey.health.current)
	_prey.take_damage(_prey.health.maximum)
	_hero.velocity = push * Vector3(1, 0, 1) * -2.5 + Vector3.UP * 3.5
	_hero.hit_confirmed.emit(true, false)
	_hero.reward_finish()
	Blast.burst(_hero.get_parent(), point, 0.9, Blast.Look.PLASMA)
	Debris.throw_plates(_hero.get_parent(), point, 6, 1.0, Color(0.42, 0.43, 0.47), push * 5.0 + Vector3.UP * 3.0)
	CameraShake.add(_hero.get_viewport().get_camera_3d(), _hero.global_position, 0.9)
	_slow_down()
	stop()
	return true


## Миг удара видно в замедлении. По сети время у всех общее, там его не трогаем.
func _slow_down() -> void:
	if Network.is_online() or Engine.time_scale < 1.0:
		return
	Engine.time_scale = SLOW_SPEED
	await _hero.get_tree().create_timer(SLOW_TIME, true, false, true).timeout
	Engine.time_scale = 1.0


## Ближайший враг прямо перед героем.
func find_victim() -> Node3D:
	var look: Vector3 = -_hero.get_view_basis().z * Vector3(1, 0, 1)
	var best: Node3D = null
	var best_distance: float = MELEE_RANGE
	for node: Node3D in _hero.get_tree().get_nodes_in_group("enemies") + _hero.get_tree().get_nodes_in_group("player"):
		if node.team == _hero.team or not node.health.is_alive():
			continue
		var way: Vector3 = node.global_position - _hero.global_position
		var distance: float = (way * Vector3(1, 0, 1)).length() - (0.0 if node is Player or node.is_head_deadly else 1.6)
		if distance < best_distance and absf(way.y) < 2.2 and way.normalized().dot(look.normalized()) > 0.35:
			best = node
			best_distance = distance
	return best


## Короткий выпад вперёд.
func _strike(delta: float) -> bool:
	_time += delta
	var fall: float = _hero.velocity.y + _hero.get_gravity().y * _hero.gravity_scale * delta
	_hero.velocity = _way * (5.0 if _time < 0.12 else 1.0) + Vector3.UP * (-0.5 if _hero.is_on_floor() else fall)
	if _time >= MELEE_TIME:
		stop()
	return true


# --- Как это выглядит ---

## Поза всей фигуры. Для товарищей из сети работает так же.
func show(delta: float) -> void:
	var weight: float = 1.0 - exp(-14.0 * delta)
	_lean = lerpf(_lean, 1.0 if kind == Kind.WALL_LEFT else -1.0 if kind == Kind.WALL_RIGHT else 0.35 if kind == Kind.SLIDE else 0.0, weight)
	_tilt = lerpf(_tilt, -0.5 if kind == Kind.MELEE or kind == Kind.FINISH else 0.0, weight)
	_pose.advance(kind == Kind.SLIDE, _model.get_parent_node_3d().global_basis.inverse() * _hero.velocity, delta)
	_feel_slope(delta)
	if kind == Kind.ROLL:
		_spin += delta * TAU / ROLL_TIME
	elif _spin > 0.0:
		# Докручиваем оборот до конца, а не бросаем посередине.
		_spin = 0.0 if _spin > TAU * 0.8 else move_toward(_spin, 0.0, delta * 20.0)
	if absf(_lean) + absf(_tilt) + _spin + _ground.distance_to(Vector3.UP) < 0.004:
		if _model.transform != _rest:
			_model.transform = _rest
		return
	var is_wall: float = 0.0 if kind == Kind.SLIDE else _lean
	var center := Vector3.UP * 0.55
	var turn := Basis(Vector3.RIGHT, _tilt - minf(_spin, TAU)) * Basis(Vector3.BACK, is_wall * 0.3)
	_model.transform = Transform3D(Basis(Quaternion(Vector3.UP, _ground)), Vector3.ZERO) * Transform3D(turn, center - turn * center) * _rest


## Подкат идёт вдоль склона, а не сквозь него. Луч нужен и для товарищей из сети:
## про пол под ними их тело здесь ничего не знает.
func _feel_slope(delta: float) -> void:
	var target := Vector3.UP
	if kind == Kind.SLIDE:
		var from: Vector3 = _hero.global_position + Vector3.UP * 0.6
		var hit: Dictionary = _hero.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 1.4, Player.WORLD_LAYER))
		if hit and hit.normal.y > 0.7:
			target = (_model.get_parent_node_3d().global_basis.inverse() * hit.normal).normalized()
	_ground = _ground.slerp(target, 1.0 - exp(-14.0 * delta)).normalized() if _ground.distance_to(target) > 0.001 else target
