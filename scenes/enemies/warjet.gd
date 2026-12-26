class_name WarJet
extends WarMachine
## Бомбардировщик: проносится над башнями и героем, высыпает ряд бомб, уходит
## на круг и возвращается. Красные круги видно заранее.

const TURN: float = 1.0
const BOMBS: int = 6
const BOMB_GAP: float = 0.17
const FALL_TIME: float = 1.25
const BOMB_RADIUS: float = 3.0
## С какого расстояния начинает сыпать и сколько потом летит прямо.
const DROP_RANGE: float = 27.0
const LEAVE_TIME: float = 2.6

var _course: float = 0.0
var _has_course: bool = false
var _left: int = 0
var _drop_wait: float = 0.0
var _leave: float = 0.0
var _victim: Node3D
var _flames: Array[JetFlame] = []
var _roll: float = 0.0


func _add_parts(shown: Node3D) -> void:
	_flames.clear()
	for jet: String in ["JetL", "JetR"]:
		var flame: JetFlame = JetFlame.create(0.4, 3.6, Color(1.0, 0.35, 0.1))
		shown.find_child(jet).add_child(flame)
		_flames.append(flame)
	shown.find_child("GearJoint").hide()


func _move_parts(delta: float, _speed: float, turned: float) -> void:
	_roll = lerpf(_roll, clampf(turned / maxf(delta, 0.001) * 0.9, -1.0, 1.0), 1.0 - exp(-4.0 * delta))
	_model.rotation.z = _roll
	for flame: JetFlame in _flames:
		flame.set_power(1.0)


## Обычный наклон летающих мобов при такой скорости опустил бы нос отвесно.
func _animate(is_warning: bool) -> void:
	super(is_warning)
	_model.rotation.x = 0.0


## Кого бомбить: ближе всего по курсу герой, башня или сама база.
func _pick_victim() -> void:
	var all: Array[Node3D] = [goal]
	for turret: Turret in get_tree().get_nodes_in_group("turrets"):
		if turret.team != team and turret.health.is_alive():
			all.append(turret)
	for hero: Player in get_tree().get_nodes_in_group("player"):
		if hero.team != team and hero.health.is_alive() and not hero.is_hidden and not hero.is_inside:
			all.append(hero)
	_victim = all.pick_random()


func _think(delta: float) -> void:
	state = State.CHASE
	if not is_instance_valid(_victim) or (_leave > 0.0 and _leave - delta <= 0.0):
		_pick_victim()
	if _victim == null:
		_move(Vector3.ZERO, delta)
		return
	_target = _victim
	var way: Vector3 = (_victim.global_position - global_position) * Vector3(1, 0, 1)
	var wish: float = atan2(-way.x, -way.z)
	if not _has_course:
		_has_course = true
		_course = wish
	_leave -= delta
	# За край карты не улетает: там сразу разворачивается.
	var is_far: bool = (global_position * Vector3(1, 0, 1)).length() > Network.get_map_radius() - 25.0
	if is_far:
		wish = atan2(global_position.x, global_position.z)
	if _leave <= 0.0 or is_far:
		_course = rotate_toward(_course, wish, TURN * delta * _speed_factor)
	var nose := Vector3(-sin(_course), 0.0, -cos(_course))
	velocity.x = nose.x * walk_speed * _speed_factor
	velocity.z = nose.z * walk_speed * _speed_factor
	_visual.rotation.y = _course
	if _left > 0:
		_drop_wait -= delta
		if _drop_wait <= 0.0:
			_drop_wait = BOMB_GAP
			_left -= 1
			_drop()
	elif _leave <= 0.0 and way.length() < DROP_RANGE and nose.dot(way.normalized()) > 0.96:
		_left = BOMBS
		_leave = LEAVE_TIME


func _drop() -> void:
	var point: Vector3 = global_position + velocity * FALL_TIME * 0.75
	var query := PhysicsRayQueryParameters3D.create(point, point + Vector3.DOWN * 60.0, 1)
	var ground: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	if ground:
		_drop_bomb.rpc(global_position + Vector3.UP * 0.4, ground.position, damage)


@rpc("authority", "call_local", "reliable")
func _drop_bomb(from: Vector3, point: Vector3, power: int) -> void:
	$ShotSound.play()
	var shell: MortarShell = MortarShell.create()
	shell.is_real = Network.is_host()
	shell.team = team
	shell.hero_damage = power
	shell.shooter_title = get_title()
	shell.radius = BOMB_RADIUS
	shell.flight_time = FALL_TIME
	shell.arc_height = 1.5
	shell.scale = Vector3.ONE * 1.5
	get_parent().add_child(shell)
	shell.launch(from, point, 0)
	DangerZone.show_at(get_parent(), point, BOMB_RADIUS, FALL_TIME)
