class_name Rover
extends Node3D
## Боевая машина: багги с пулемётом на крыше. Стоит у базы, садятся в неё
## клавишей E. Пока герой за рулём, едет он сам: его тело становится большим,
## а машина повторяет его путь. Поэтому враги целятся в машину так же, как
## в героя, и по сети её движение идёт вместе с движением героя.
## Кто за рулём, сколько осталось брони и где машина стоит, решает сервер.
## Наезды и выстрелы считает водитель, как и попадания из бластера.
## Танк (Tank), вертолёт и штурмовик (Flyer) и мотоцикл — наследники.

const BRAKES: float = 34.0
## Как быстро гаснет боковое скольжение: обычно и на ручнике.
const GRIP: float = 34.0
const DRIFT_GRIP: float = 8.0
## На ручнике машина поворачивает во столько раз быстрее.
const DRIFT_TURN: float = 1.5
## Форсаж: на сколько секунд хватает и за сколько копится снова.
const BOOST_TIME: float = 3.0
const BOOST_RETURN: float = 9.0

## Возле базы и на своей площадке машину чинят, так далеко от них.
const REPAIR_RANGE: float = 16.0
## Через сколько секунд после взрыва привозят новую.
const RETURN_TIME: float = 40.0
## Чем ранит водителя взрыв его машины.
const CRASH_DAMAGE: int = 3

const HIT_LAYERS: int = 1 | 4
## Остывание в секунду. На единице пулемёт замолкает до COOLED.
const COOLING: float = 0.42
const COOLED: float = 0.35

const RAM_PAUSE: float = 0.6

const BEAM: PackedScene = preload("res://scenes/weapons/laser_beam.tscn")
const TRACER: Material = preload("res://scenes/defense/tracer.tres")
const WHEEL_RADIUS: float = 0.5

@export var title: String = "Багги"
@export var help: String = "E — выйти     Shift — форсаж     Пробел — занос"
## Сколько кредитов стоит. Платят один раз, взорванную потом привозят даром.
@export var price: int = 0
@export var max_armor: int = 45
@export var reach: float = 4.2
## Медленнее этого наезд никому не вредит. Урон за метр в секунду.
@export var ram_speed: float = 5.0
@export var ram_power: float = 0.9
## Тяжёлую великан не останавливает.
@export var is_heavy: bool = false
@export_group("Ход")
@export var max_speed: float = 17.0
@export var boost_speed: float = 25.0
@export var back_speed: float = 7.0
@export var acceleration: float = 15.0
@export var turn: float = 1.9
@export var can_drift: bool = true
@export_group("Пулемёт")
@export var gun_action: StringName = &"shoot"
@export var shot_interval: float = 0.13
@export var shot_damage: int = 2
@export var shot_range: float = 110.0
@export var shot_heat: float = 0.036
## Точка, вокруг которой он крутится, и половина расстояния между стволами.
@export var gun_place := Vector3(0.0, 1.9, 0.42)
@export var barrel_gap: float = 0.1
@export_group("Тяжёлое оружие")
## Пушка, ракеты или бомбы. Пусто — такого оружия нет.
@export var heavy: WeaponData
@export var heavy_title: String = ""
@export var heavy_action: StringName = &"aim"
## Сколько снарядов в залпе, пауза между ними и перезарядка.
@export var heavy_count: int = 1
@export var heavy_gap: float = 0.1
@export var heavy_reload: float = 2.0
## Во сколько раз снаряд крупнее обычного.
@export var heavy_size: float = 1.0
@export_group("Тело и камера")
## Героя за рулём заменяет лежачая капсула: длина, радиус и высота середины.
@export var body_length: float = 3.5
@export var body_radius: float = 0.95
@export var body_height: float = 1.0
@export var camera_height: float = 2.7
@export var camera_distance: float = 6.6
@export_group("")

## Куплена ли уже.
var is_owned: bool = false
## Кто за рулём. Ноль — никого.
var driver: int = 0
var armor: int = 0
var boost: float = 1.0
var heat: float = 0.0
var is_overheated: bool = false
var is_boosting: bool = false
var is_broken: bool = false

var _home: Transform3D
var _place: Vector3
var _yaw: float = 0.0
var _hero: Player
var _return_left: float = 0.0
var _repair_wait: float = 0.0
var _shot_wait: float = 0.0
var _ram_wait: Dictionary[int, float] = {}
var _crash_wait: float = 0.0
var _publish_wait: float = 0.0
var _wait_for_trigger: bool = false
var _was_in_air: bool = false

## Готовность тяжёлого оружия от нуля до единицы.
var heavy_ready: float = 1.0
var _heavy_left: int = 0
var _heavy_wait: float = 0.0

var _aim: Vector2 = Vector2.ZERO
var _fires: bool = false
var _barrel: int = 0
var _recoil: float = 0.0
var _spin: float = 0.0
var _steer: float = 0.0
var _up: Vector3 = Vector3.UP
var _lean: Vector2 = Vector2.ZERO
var _shown_speed: float = 0.0

# На сервере вместо модели пустышка, поэтому части ищем только там, где есть экран.
var _gun: Node3D
var _barrels: Node3D
var _muzzle: Node3D
var _wheels: Array[Node3D] = []
var _dust: GPUParticles3D
var _solids: Array[StaticBody3D] = []
var _smoke: GPUParticles3D

@onready var _engine: AudioStreamPlayer3D = $Engine


func _ready() -> void:
	add_to_group("rovers")
	add_to_group("gadgets")
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	armor = max_armor
	is_owned = price == 0
	if Network.mode != Network.Mode.SERVER:
		_find_parts()
		_make_effects()
		for mesh: MeshInstance3D in $Model.find_children("*", "MeshInstance3D"):
			_solids.append(ExactShapes.add_solid(mesh, 0))
	_home = global_transform
	_place = global_position
	_yaw = global_rotation.y
	_set_parked(true)


## Подвижные части модели.
func _find_parts() -> void:
	_gun = $Model.find_child("Yaw")
	_barrels = _gun.get_node("Pitch")
	_muzzle = _barrels.get_node("Muzzle")
	for wheel: String in ["WheelFL", "WheelFR", "WheelBL", "WheelBR"]:
		_wheels.append($Model.find_child(wheel))


func _make_effects() -> void:
	_dust = _make_puffs(Color(0.6, 0.57, 0.53), 0.55, 26, 0.9, 1.5, Vector3(0, 0.25, 1.6), 0.8)
	_smoke = _make_puffs(Color(0.07, 0.07, 0.075), 0.8, 14, 1.5, 1.3, Vector3(0, 1.1, -1.3), 1.6)


# --- Кто за рулём ---

## Свободная машина рядом с героем.
static func find_near(hero: Player) -> Rover:
	if not hero.is_inside_tree() or not hero.health.is_alive() or hero.vehicle:
		return null
	for rover: Rover in hero.get_tree().get_nodes_in_group("rovers"):
		if rover.driver == 0 and not rover.is_broken and rover.global_position.distance_to(hero.global_position) < rover.reach:
			return rover
	return null


func request_enter() -> void:
	_ask_enter.rpc_id(1)


## Выходит водитель: он один точно знает, где сейчас машина.
func request_exit() -> void:
	if _hero:
		_ask_exit.rpc_id(1, _hero.global_position, _hero.get_body_yaw())


func _get_sender() -> int:
	return multiplayer.get_remote_sender_id() if Network.is_online() else 1


@rpc("any_peer", "call_local", "reliable")
func _ask_enter() -> void:
	if not Network.is_host() or driver != 0 or is_broken:
		return
	var hero: Player = _find_hero(_get_sender())
	if hero == null or not hero.health.is_alive() or hero.vehicle or hero.global_position.distance_to(_place) > reach + 3.0:
		return
	if not is_owned:
		var waves: DefenseWaves = get_tree().get_first_node_in_group("wave_manager") as DefenseWaves
		if waves == null or not waves.pay(price, hero.team):
			_refuse.rpc_id(hero.peer_id)
			return
		_own.rpc()
	_set_driver.rpc(hero.peer_id, _place, _yaw)


@rpc("authority", "call_local", "reliable")
func _own() -> void:
	is_owned = true
	get_tree().call_group("player_ui", "show_big", tr("КУПЛЕНО: %s") % tr(title))


@rpc("authority", "call_local", "reliable")
func _refuse() -> void:
	get_tree().call_group("player_ui", "show_big", tr("Не хватает кредитов: %d") % price)


## Подсказка рядом с машиной.
func get_offer() -> String:
	return tr("E — сесть: %s") % tr(title) if is_owned else tr("E — купить: %s за %d") % [tr(title), price]


## Подсказка за рулём.
func get_help() -> String:
	return help


@rpc("any_peer", "call_local", "reliable")
func _ask_exit(place: Vector3, yaw: float) -> void:
	if Network.is_host() and driver != 0 and _get_sender() == driver:
		# Слишком далёкой точке не верим: берём то, что видит сервер.
		if _hero and _hero.global_position.distance_to(place) > 30.0:
			place = _hero.global_position
		_park(place, yaw)


func _park(place: Vector3, yaw: float) -> void:
	_set_driver.rpc(0, place, yaw)


@rpc("authority", "call_local", "reliable")
func _set_driver(peer: int, place: Vector3, yaw: float) -> void:
	_release()
	driver = peer
	_place = place
	_yaw = yaw
	_set_parked(true)
	_seat()


## Сажает водителя. У вошедшего посреди боя его фигура может появиться чуть позже.
func _seat() -> void:
	_hero = _find_hero(driver) if driver else null
	if _hero == null:
		return
	_set_parked(false)
	_hero.board(self)
	_aim = Vector2(_yaw, 0.0)
	_wait_for_trigger = true
	_engine.play()


## Герой выходит. Место рядом с дверью ищет его собственный компьютер.
func _release() -> void:
	if is_instance_valid(_hero):
		_hero.leave_vehicle()
	_hero = null
	_fires = false
	is_boosting = false
	_engine.stop()


func _has_hero() -> bool:
	return driver != 0 and is_instance_valid(_hero) and _hero.is_inside_tree()


func _find_hero(peer: int) -> Player:
	for hero: Player in get_tree().get_nodes_in_group("player"):
		if hero.peer_id == peer:
			return hero
	return null


## Зовёт сервер, когда в бой вошёл новый игрок.
func tell(peer: int) -> void:
	_receive_state.rpc_id(peer, driver, _place, _yaw, armor, is_broken, is_owned)


@rpc("authority", "call_remote", "reliable")
func _receive_state(peer: int, place: Vector3, yaw: float, value: int, broken: bool, owned: bool) -> void:
	armor = value
	is_owned = owned
	_set_driver(peer, place, yaw)
	_set_broken(broken)


## Новый бой: машина снова цела и стоит у базы.
func reset() -> void:
	is_owned = price == 0
	_forget.rpc()
	_restore.rpc()


@rpc("authority", "call_local", "reliable")
func _forget() -> void:
	is_owned = price == 0


@rpc("authority", "call_local", "reliable")
func _restore() -> void:
	_set_driver(0, _home.origin, _home.basis.get_euler().y)
	armor = max_armor
	boost = 1.0
	heat = 0.0
	is_overheated = false
	_set_broken(false)


func get_home() -> Vector3:
	return _home.origin if _home != Transform3D() else global_position


## Место возвращения: дома, а если там башня или другая машина — рядом.
func _find_free_place() -> Vector3:
	var form := BoxShape3D.new()
	form.size = Vector3(body_radius * 2.0 + 0.8, 1.6, body_length + 0.8)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = form
	query.collision_mask = 1 | 16 | ExactShapes.COARSE_LAYER
	query.exclude = [$Body.get_rid()]
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	for i in 60:
		# По спирали от дома: каждый шаг чуть дальше.
		var place: Vector3 = _home.origin + Vector3.FORWARD.rotated(Vector3.UP, i * 2.4) * sqrt(i) * 1.9
		var is_far: bool = Vector2(place.x, place.z).length() > Network.get_map_radius() - 6.0
		query.transform = Transform3D(_home.basis, place + Vector3.UP * 1.3)
		if not is_far and space.intersect_shape(query, 1).is_empty():
			return place
	return _home.origin


# --- Броня ---

## Урон, который пришёлся бы на героя. Зовут там, где решается игра.
func hurt(amount: int) -> void:
	if is_broken or amount <= 0:
		return
	_set_armor.rpc(maxi(armor - amount, 0))
	if armor <= 0:
		_explode()


@rpc("authority", "call_local", "reliable")
func _set_armor(value: int) -> void:
	if value < armor and Network.mode != Network.Mode.SERVER and _hero and _hero.is_local:
		CameraShake.add(_hero.get_camera(), global_position, 0.3)
	armor = value


func _explode() -> void:
	var hero: Player = _hero
	var place: Vector3 = hero.global_position if hero else _place
	_set_driver.rpc(0, place, _yaw)
	_show_explosion.rpc(place)
	_return_left = RETURN_TIME
	for robot: Robot in get_tree().get_nodes_in_group("enemies"):
		if robot.health.is_alive() and robot.global_position.distance_to(place) < 5.0:
			robot.knock_back(place)
			robot.take_damage(15)
	if hero:
		hero.take_damage(CRASH_DAMAGE, Player.Source.OTHER, "Взрыв машины")


@rpc("authority", "call_local", "reliable")
func _show_explosion(place: Vector3) -> void:
	_set_broken(true)
	if Network.mode == Network.Mode.SERVER:
		return
	var size: float = clampf(body_length / 3.5, 0.7, 1.8)
	Blast.burst(get_parent(), place + Vector3.UP * 0.8, 2.0 * size)
	Debris.throw_plates(get_parent(), place + Vector3.UP, int(12 * size), 1.5 * size, Color(0.2, 0.24, 0.2), Vector3.UP * 6.0)
	CameraShake.add(get_viewport().get_camera_3d(), place, 1.4)


func _set_broken(value: bool) -> void:
	is_broken = value
	visible = not value
	_set_parked(driver == 0 and not value)


## Пустая машина — препятствие для героев. Враги её не замечают.
func _set_parked(value: bool) -> void:
	# На стоящую машину можно встать: столкновение точно по модели.
	$Body/Shape.set_deferred("disabled", not value or is_broken or not _solids.is_empty())
	for solid: StaticBody3D in _solids:
		solid.collision_layer = 16 if value and not is_broken else 0
	if value:
		global_transform = Transform3D(Basis(Vector3.UP, _yaw), _place)


func _physics_process(delta: float) -> void:
	if Network.is_host():
		_watch(delta)
	elif driver != 0 and not is_instance_valid(_hero):
		_seat()
	if _has_hero() and not _hero.is_local:
		_shot_wait -= delta
		if _fires and _shot_wait <= 0.0:
			_shot_wait = shot_interval
			_shoot(false)


## Сервер чинит, возвращает взорванную машину и замечает, что водитель вышел из игры.
func _watch(delta: float) -> void:
	if is_broken:
		_return_left -= delta
		if _return_left <= 0.0:
			var place: Vector3 = _find_free_place()
			_restore.rpc()
			if place != _home.origin:
				_set_driver.rpc(0, place, _yaw)
		return
	if driver != 0:
		if not _has_hero() or not _hero.health.is_alive():
			_park(_place, _yaw)
			return
		_place = _hero.global_position
		_yaw = _hero.get_body_yaw()
	_repair_wait -= delta
	if _repair_wait > 0.0 or armor >= max_armor:
		return
	_repair_wait = 1.0
	if _place.distance_to(_home.origin) < 7.0:
		_set_armor.rpc(mini(armor + maxi(roundi(max_armor / 15.0), 1), max_armor))
		return
	for core: Structure in get_tree().get_nodes_in_group("core"):
		if core.health.is_alive() and core.global_position.distance_to(_place) < REPAIR_RANGE:
			_set_armor.rpc(mini(armor + maxi(roundi(max_armor / 15.0), 1), max_armor))
			return


# --- Езда. Работает только у водителя ---

## Считает скорость героя за рулём. Двигает его сам Player.
func drive(hero: Player, delta: float) -> void:
	var input := Vector2.ZERO
	var is_drifting: bool = false
	var wants_boost: bool = false
	if hero.is_controlled():
		input = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		is_drifting = can_drift and Input.is_action_pressed("jump")
		wants_boost = Input.is_action_pressed("sprint") and input.y < 0.0
	_spend_boost(wants_boost, delta)

	var yaw: float = hero.get_body_yaw()
	var forward := Vector3(-sin(yaw), 0.0, -cos(yaw))
	var side := Vector3(cos(yaw), 0.0, -sin(yaw))
	var speed: float = hero.velocity.dot(forward)
	var slip: float = hero.velocity.dot(side)
	if hero.is_on_floor():
		if _was_in_air and hero.get_last_fall() > 7.0:
			CameraShake.add(hero.get_camera(), hero.global_position, 0.5)
		_was_in_air = false
		var wish: float = -input.y * (boost_speed if is_boosting else max_speed if input.y < 0.0 else back_speed)
		var push: float = acceleration * (1.7 if is_boosting else 1.0)
		if is_zero_approx(input.y):
			push = 7.0
		elif wish * speed < 0.0:
			push = BRAKES
		if is_drifting:
			wish *= 0.75
		speed = move_toward(speed, wish, push * delta)
		slip = move_toward(slip, 0.0, (DRIFT_GRIP if is_drifting else GRIP) * delta)
		yaw -= input.x * turn * (DRIFT_TURN if is_drifting else 1.0) * _get_steering(speed) * delta
		hero.velocity = forward * speed + side * slip + Vector3.DOWN * 0.5
	else:
		_was_in_air = true
		hero.velocity += Vector3.DOWN * hero.get_gravity_force() * delta
		# В полёте нос можно немного довернуть.
		yaw -= input.x * 0.8 * delta
	hero.set_body_yaw(yaw)
	_steer = input.x


func _spend_boost(wants: bool, delta: float) -> void:
	is_boosting = wants and boost > 0.0
	boost = clampf(boost + (-delta / BOOST_TIME if is_boosting else delta / BOOST_RETURN if not wants else 0.0), 0.0, 1.0)


## На месте машина не крутится, а задним ходом руль работает наоборот.
func _get_steering(speed: float) -> float:
	return clampf(speed / 6.0, -1.0, 1.0)


## Герой уже сдвинулся: смотрим, во что врезались, и стреляем.
func after_move(hero: Player, before: Vector3, delta: float) -> void:
	for id: int in _ram_wait.keys():
		_ram_wait[id] -= delta
		if _ram_wait[id] <= 0.0:
			_ram_wait.erase(id)
	_ram(hero)
	_crash(hero, before, delta)
	_update_gun(hero, delta)
	_update_heavy(hero, delta)
	_publish_wait -= delta
	if Network.is_online() and _publish_wait <= 0.0:
		_publish_wait = 0.06
		_show_aim.rpc(_aim, _fires)


func _ram(hero: Player) -> void:
	var yaw: float = hero.get_body_yaw()
	for robot: Robot in get_tree().get_nodes_in_group("enemies"):
		if robot.team == hero.team or not robot.health.is_alive() or _ram_wait.has(robot.get_instance_id()):
			continue
		var way: Vector3 = robot.global_position - hero.global_position
		if absf(way.y) > 2.2 or way.length() > body_length + 2.5:
			continue
		var own: Vector3 = way.rotated(Vector3.UP, -yaw)
		var is_small: bool = robot.is_head_deadly
		var size: float = 0.5 if is_small else 1.3
		if absf(own.x) > body_radius + 0.25 + size or absf(own.z) > body_length * 0.5 + 0.25 + size:
			continue
		var flat: Vector3 = way * Vector3(1, 0, 1)
		var speed: float = (hero.velocity - robot.velocity).dot(flat.normalized())
		if speed < ram_speed:
			continue
		_ram_wait[robot.get_instance_id()] = RAM_PAUSE
		var power: int = maxi(roundi(speed * ram_power), 1)
		var is_kill: bool = robot.health.current <= power
		robot.feel_hit(Robot.Part.BLAST, flat.normalized(), power)
		robot.take_damage(power)
		hero.hit_confirmed.emit(is_kill, false)
		CameraShake.add(hero.get_camera(), hero.global_position, 0.35 if is_small else 0.9)
		Impact.burst(get_tree(), hero.global_position + flat * 0.6 + Vector3.UP * 0.9, -flat.normalized())
		if not is_small and not is_heavy:
			# Великан тяжёлый: машина почти останавливается и мнётся сама.
			hero.velocity *= 0.3
			hero.take_damage(4, Player.Source.OTHER, robot.get_title())
			return
		if not is_heavy:
			hero.velocity *= 0.93


## Удар о стену: укрытия и дома крошатся.
func _crash(hero: Player, before: Vector3, delta: float) -> void:
	_crash_wait -= delta
	if _crash_wait > 0.0:
		return
	for i in hero.get_slide_collision_count():
		var hit: KinematicCollision3D = hero.get_slide_collision(i)
		var speed: float = -before.dot(hit.get_normal())
		if absf(hit.get_normal().y) > 0.6 or speed < 8.0:
			continue
		_crash_wait = 0.5
		var target: Object = hit.get_collider()
		if target is Cover:
			target.take_damage(roundi(speed * 3.0))
		get_tree().call_group("map_ruin", "chip_at", hit.get_position(), 1.3, roundi(speed * 2.5))
		Impact.burst(get_tree(), hit.get_position(), hit.get_normal())
		CameraShake.add(hero.get_camera(), hero.global_position, speed * 0.04)
		return


## Приборы: название, доля от нуля до единицы, цвет.
func get_rows() -> Array[Array]:
	var part: float = float(armor) / max_armor
	var rows: Array[Array] = [
		["Броня", part, Color(0.45, 0.9, 0.55) if part > 0.35 else Color(1.0, 0.35, 0.25)],
		["Форсаж", boost, Color(0.4, 0.75, 1.0)],
		["Нагрев", minf(heat, 1.0), Color(1.0, 0.3, 0.2) if is_overheated else Color(1.0, 0.7, 0.25)],
	]
	if heavy:
		rows.append([heavy_title, heavy_ready, Color(1.0, 0.85, 0.4) if heavy_ready >= 1.0 else Color(0.6, 0.6, 0.65)])
	return rows


## Точка, куда на самом деле попадёт оружие: её рисуют приборы.
func get_mark() -> Vector3:
	return Vector3.INF


## Скорость, на которой камера отъезжает дальше всего.
func get_top_speed() -> float:
	return boost_speed


## Скорость для приборов, метров в секунду.
func get_speed() -> float:
	return absf(_shown_speed)


# --- Пулемёт ---

func _update_gun(hero: Player, delta: float) -> void:
	_shot_wait -= delta
	heat = maxf(heat - COOLING * delta, 0.0) if not _fires else heat
	if is_overheated and heat < COOLED:
		is_overheated = false
	var from: Vector3 = _get_pivot(hero)
	var way: Vector3 = from.direction_to(hero.get_look_point())
	_aim = _turn_gun(Vector2(atan2(-way.x, -way.z), asin(clampf(way.y, -1.0, 1.0))), delta)
	var is_pulled: bool = hero.is_controlled() and Input.is_action_pressed(gun_action)
	if not Input.is_action_pressed("shoot") and not Input.is_action_pressed("aim"):
		_wait_for_trigger = false
	_fires = is_pulled and not _wait_for_trigger and not is_overheated
	if _fires and _shot_wait <= 0.0:
		_shot_wait = shot_interval
		heat += shot_heat
		if heat >= 1.0:
			is_overheated = true
		_shoot(true)


## Куда на самом деле смотрит оружие, если хотим навести его на wish.
func _turn_gun(wish: Vector2, _delta: float) -> Vector2:
	return wish


func _get_aim_way() -> Vector3:
	return Vector3.FORWARD.rotated(Vector3.RIGHT, _aim.y).rotated(Vector3.UP, _aim.x)


## Точка, вокруг которой крутится пулемёт.
func _get_pivot(hero: Player) -> Vector3:
	return hero.global_position + gun_place.rotated(Vector3.UP, hero.get_body_yaw())


## is_real — у водителя: он и считает попадания. Остальные только показывают.
func _shoot(is_real: bool) -> void:
	if Network.mode == Network.Mode.SERVER:
		return
	var from: Vector3 = _get_pivot(_hero)
	var way: Vector3 = _get_aim_way()
	var spread: float = 0.004 + heat * 0.012
	way = (way + Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * spread).normalized()
	var end: Vector3 = from + way * shot_range
	var hit: Dictionary = Team.cast_ray(get_world_3d(), from, end, HIT_LAYERS, [_hero.get_rid()], _hero.team)
	if hit:
		end = hit.position
		Impact.burst(get_tree(), hit.position, hit.normal)
		if is_real and hit.collider.has_method("take_damage") and not hit.collider is Player:
			var robot: Robot = hit.collider.get("robot")
			var is_kill: bool = robot != null and robot.health.is_alive() and robot.health.current <= shot_damage
			hit.collider.take_damage(shot_damage)
			if robot:
				_hero.hit_confirmed.emit(is_kill, false)
	_barrel = 1 - _barrel
	_recoil = 1.0
	var beam: LaserBeam = BEAM.instantiate()
	get_parent().add_child(beam)
	beam.set_look(TRACER, 0.8)
	beam.show_between(_muzzle.global_position + _barrels.global_basis.x * (barrel_gap if _barrel else -barrel_gap), end)
	$Shot.pitch_scale = randf_range(0.92, 1.05)
	$Shot.play()
	if is_real:
		CameraShake.add(_hero.get_camera(), global_position, 0.07)


# --- Тяжёлое оружие ---

func _update_heavy(hero: Player, delta: float) -> void:
	if heavy == null:
		return
	if _heavy_left == 0:
		heavy_ready = minf(heavy_ready + delta / heavy_reload, 1.0)
		if heavy_ready < 1.0 or _wait_for_trigger or not hero.is_controlled() or not Input.is_action_pressed(heavy_action):
			return
		_heavy_left = heavy_count
		_heavy_wait = 0.0
	_heavy_wait -= delta
	if _heavy_wait > 0.0:
		return
	_heavy_wait = heavy_gap
	_heavy_left -= 1
	heavy_ready = float(_heavy_left) / heavy_count
	var shot: Array[Vector3] = _get_heavy_shot(_heavy_left)
	_launch(shot[0], shot[1], _heavy_left, true)
	if Network.is_online():
		_show_heavy.rpc(shot[0], shot[1], _heavy_left)


## Откуда и куда летит снаряд. У бомбы второе число — её скорость.
func _get_heavy_shot(_index: int) -> Array[Vector3]:
	return [_get_pivot(_hero), _get_aim_way()]


func _launch(from: Vector3, way: Vector3, index: int, is_real: bool) -> void:
	HeroShell.launch_from(_hero.get_blaster(), heavy, from, way, is_real, [_hero.get_rid()], heavy_size)
	_show_launch(index)
	if is_real:
		CameraShake.add(_hero.get_camera(), global_position, 0.15 if heavy_count > 1 else 0.7)


## Звук и отдача выстрела.
func _show_launch(_index: int) -> void:
	$Heavy.pitch_scale = randf_range(0.94, 1.05)
	$Heavy.play()


@rpc("any_peer", "call_remote", "reliable")
func _show_heavy(from: Vector3, way: Vector3, index: int) -> void:
	if multiplayer.get_remote_sender_id() == driver and _has_hero() and Network.mode != Network.Mode.SERVER:
		_launch(from, way, index, false)


@rpc("any_peer", "call_remote", "unreliable_ordered")
func _show_aim(aim: Vector2, is_firing: bool) -> void:
	if multiplayer.get_remote_sender_id() == driver:
		_aim = aim
		_fires = is_firing


# --- Как это выглядит ---

## Клубы дыма или пыли: тот же материал, что у взрывов.
func _make_puffs(color: Color, density: float, count: int, life: float, size: float, place: Vector3, rise: float) -> GPUParticles3D:
	var way := ParticleProcessMaterial.new()
	way.direction = Vector3.UP
	way.spread = 35.0
	way.initial_velocity_min = rise * 0.6
	way.initial_velocity_max = rise * 1.5
	way.gravity = Vector3(0, 0.3, 0)
	way.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	way.emission_box_extents = Vector3(0.95, 0.05, 0.2)
	way.angle_min = -180.0
	way.angle_max = 180.0
	way.anim_offset_max = 1.0
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.35))
	grow.add_point(Vector2(1, 1))
	var growth := CurveTexture.new()
	growth.curve = grow
	way.scale_curve = growth
	var fade := Gradient.new()
	fade.colors = PackedColorArray([Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.7), Color(1, 1, 1, 0.0)])
	fade.offsets = PackedFloat32Array([0.0, 0.12, 1.0])
	var ramp := GradientTexture1D.new()
	ramp.gradient = fade
	way.color_ramp = ramp
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * size
	quad.material = MobSmoke.create_material(color, density)
	var puffs := GPUParticles3D.new()
	puffs.amount = count
	puffs.lifetime = life
	puffs.process_material = way
	puffs.draw_pass_1 = quad
	puffs.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	puffs.position = place
	puffs.local_coords = false
	puffs.emitting = false
	add_child(puffs)
	return puffs


func _process(delta: float) -> void:
	if Network.mode == Network.Mode.SERVER or is_broken:
		return
	var moving: float = 0.0
	if _has_hero():
		moving = _follow_hero(delta)
	_shown_speed = lerpf(_shown_speed, moving, 1.0 - exp(-8.0 * delta))
	_smoke.emitting = armor < max_armor * 0.4
	_engine.pitch_scale = 0.75 + absf(_shown_speed) / boost_speed * 1.35 + (0.2 if is_boosting else 0.0)
	_recoil = move_toward(_recoil, 0.0, delta * 9.0)
	_animate(delta, moving)


## Наследники двигают здесь свои части.
func _animate(delta: float, moving: float) -> void:
	_spin = fposmod(_spin + moving * delta / WHEEL_RADIUS, TAU)
	for i in 4:
		_wheels[i].rotation = Vector3(-_spin, (-_steer * 0.45) if i < 2 else 0.0, 0.0)
	_steer = lerpf(_steer, 0.0, 1.0 - exp(-6.0 * delta))
	_dust.emitting = driver != 0 and absf(moving) > 5.0 and _hero.global_position.y < 6.0
	_gun.rotation.y = lerp_angle(_gun.rotation.y, (_aim.x - _yaw) if driver != 0 else 0.0, 1.0 - exp(-22.0 * delta))
	_barrels.rotation.x = lerp_angle(_barrels.rotation.x, _aim.y if driver != 0 else -0.1, 1.0 - exp(-22.0 * delta))
	_barrels.position.z = _recoil * 0.05


## Машина стоит там, где герой, и наклоняется вместе с землёй. Возвращает скорость.
func _follow_hero(delta: float) -> float:
	var weight: float = 1.0 - exp(-24.0 * delta)
	_yaw = lerp_angle(_yaw, _hero.get_body_yaw(), weight)
	var point: Vector3 = _hero.get_global_transform_interpolated().origin
	var forward := Vector3(-sin(_yaw), 0.0, -cos(_yaw))
	var ground: Dictionary = get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(point + Vector3.UP, point + Vector3.DOWN * 0.8, Player.WORLD_LAYER))
	_up = _up.slerp(ground.normal if ground and ground.normal.y > 0.6 else Vector3.UP, 1.0 - exp(-9.0 * delta)).normalized()
	var speed: float = _hero.velocity.dot(forward)
	# Кузов приседает при разгоне и кренится в повороте.
	var wish := Vector2(clampf((speed - _shown_speed) * 0.02, -0.06, 0.06), clampf(_steer * speed * 0.0045, -0.09, 0.09))
	_lean = _lean.lerp(wish, 1.0 - exp(-6.0 * delta))
	var look := Basis(Vector3.UP, _yaw)
	look = Basis(Quaternion(Vector3.UP, _up)) * look
	global_transform = Transform3D(look * Basis.from_euler(Vector3(_lean.x, 0.0, _lean.y)), point)
	return speed
