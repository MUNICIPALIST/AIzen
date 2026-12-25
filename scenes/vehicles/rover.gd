class_name Rover
extends Node3D
## Боевая машина: багги с пулемётом на крыше. Стоит у базы, садятся в неё
## клавишей E. Пока герой за рулём, едет он сам: его тело становится большим,
## а машина повторяет его путь. Поэтому враги целятся в машину так же, как
## в героя, и по сети её движение идёт вместе с движением героя.
## Кто за рулём, сколько осталось брони и где машина стоит, решает сервер.
## Наезды и выстрелы считает водитель, как и попадания из бластера.

const MAX_SPEED: float = 17.0
const BOOST_SPEED: float = 25.0
const BACK_SPEED: float = 7.0
const ACCELERATION: float = 15.0
const BRAKES: float = 34.0
## Как быстро гаснет боковое скольжение: обычно и на ручнике.
const GRIP: float = 34.0
const DRIFT_GRIP: float = 8.0
const TURN: float = 1.9
const DRIFT_TURN: float = 2.9
## Форсаж: на сколько секунд хватает и за сколько копится снова.
const BOOST_TIME: float = 3.0
const BOOST_RETURN: float = 9.0

const ARMOR: int = 45
## Насколько близко подойти, чтобы сесть.
const REACH: float = 4.2
## Возле базы машину чинят: столько брони в секунду и так далеко.
const REPAIR: int = 3
const REPAIR_RANGE: float = 16.0
## Через сколько секунд после взрыва привозят новую.
const RETURN_TIME: float = 40.0
## Чем ранит водителя взрыв его машины.
const CRASH_DAMAGE: int = 3

const SHOT_INTERVAL: float = 0.13
const SHOT_DAMAGE: int = 2
const SHOT_RANGE: float = 110.0
const HIT_LAYERS: int = 1 | 4
## Сколько тепла даёт выстрел. На единице пулемёт замолкает до остывания.
const SHOT_HEAT: float = 0.036
const COOLING: float = 0.42
const COOLED: float = 0.35

## Медленнее этого наезд никому не вредит.
const RAM_SPEED: float = 5.0
const RAM_POWER: float = 0.9
const RAM_PAUSE: float = 0.6

const BEAM: PackedScene = preload("res://scenes/weapons/laser_beam.tscn")
const TRACER: Material = preload("res://scenes/defense/tracer.tres")
const WHEEL_RADIUS: float = 0.5

## Кто за рулём. Ноль — никого.
var driver: int = 0
var armor: int = ARMOR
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
var _smoke: GPUParticles3D

@onready var _engine: AudioStreamPlayer3D = $Engine


func _ready() -> void:
	add_to_group("rovers")
	add_to_group("gadgets")
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	if Network.mode != Network.Mode.SERVER:
		_gun = $Model.find_child("Yaw")
		_barrels = _gun.get_node("Pitch")
		_muzzle = _barrels.get_node("Muzzle")
		for wheel: String in ["WheelFL", "WheelFR", "WheelBL", "WheelBR"]:
			_wheels.append($Model.find_child(wheel))
		_dust = _make_puffs(Color(0.6, 0.57, 0.53), 0.55, 26, 0.9, 1.5, Vector3(0, 0.25, 1.6), 0.8)
		_smoke = _make_puffs(Color(0.07, 0.07, 0.075), 0.8, 14, 1.5, 1.3, Vector3(0, 1.1, -1.3), 1.6)
	_home = global_transform
	_place = global_position
	_yaw = global_rotation.y
	_set_parked(true)


# --- Кто за рулём ---

## Свободная машина рядом с героем.
static func find_near(hero: Player) -> Rover:
	if not hero.is_inside_tree() or not hero.health.is_alive() or hero.vehicle:
		return null
	for rover: Rover in hero.get_tree().get_nodes_in_group("rovers"):
		if rover.driver == 0 and not rover.is_broken and rover.global_position.distance_to(hero.global_position) < REACH:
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
	if hero and hero.health.is_alive() and hero.vehicle == null and hero.global_position.distance_to(_place) < REACH + 3.0:
		_set_driver.rpc(hero.peer_id, _place, _yaw)


@rpc("any_peer", "call_local", "reliable")
func _ask_exit(place: Vector3, yaw: float) -> void:
	if Network.is_host() and driver != 0 and _get_sender() == driver:
		# Слишком далёкой точке не верим: берём то, что видит сервер.
		if _hero and _hero.global_position.distance_to(place) > 12.0:
			place = _hero.global_position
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
	_receive_state.rpc_id(peer, driver, _place, _yaw, armor, is_broken)


@rpc("authority", "call_remote", "reliable")
func _receive_state(peer: int, place: Vector3, yaw: float, value: int, broken: bool) -> void:
	armor = value
	_set_driver(peer, place, yaw)
	_set_broken(broken)


## Новый бой: машина снова цела и стоит у базы.
func reset() -> void:
	_restore.rpc()


@rpc("authority", "call_local", "reliable")
func _restore() -> void:
	_set_driver(0, _home.origin, _home.basis.get_euler().y)
	armor = ARMOR
	boost = 1.0
	heat = 0.0
	is_overheated = false
	_set_broken(false)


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
	Blast.burst(get_parent(), place + Vector3.UP * 0.8, 2.0)
	Debris.throw_plates(get_parent(), place + Vector3.UP, 12, 1.5, Color(0.2, 0.24, 0.2), Vector3.UP * 6.0)
	CameraShake.add(get_viewport().get_camera_3d(), place, 1.4)


func _set_broken(value: bool) -> void:
	is_broken = value
	visible = not value
	_set_parked(driver == 0 and not value)


## Пустая машина — препятствие для героев. Враги её не замечают.
func _set_parked(value: bool) -> void:
	$Body/Shape.set_deferred("disabled", not value or is_broken)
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
			_shot_wait = SHOT_INTERVAL
			_shoot(false)


## Сервер чинит, возвращает взорванную машину и замечает, что водитель вышел из игры.
func _watch(delta: float) -> void:
	if is_broken:
		_return_left -= delta
		if _return_left <= 0.0:
			_restore.rpc()
		return
	if driver != 0:
		if not _has_hero() or not _hero.health.is_alive():
			_set_driver.rpc(0, _place, _yaw)
			return
		_place = _hero.global_position
		_yaw = _hero.get_body_yaw()
	_repair_wait -= delta
	if _repair_wait > 0.0 or armor >= ARMOR:
		return
	_repair_wait = 1.0
	for core: Structure in get_tree().get_nodes_in_group("core"):
		if core.health.is_alive() and core.global_position.distance_to(_place) < REPAIR_RANGE:
			_set_armor.rpc(mini(armor + REPAIR, ARMOR))
			return


# --- Езда. Работает только у водителя ---

## Считает скорость героя за рулём. Двигает его сам Player.
func drive(hero: Player, delta: float) -> void:
	var input := Vector2.ZERO
	var is_drifting: bool = false
	var wants_boost: bool = false
	if hero.is_controlled():
		input = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		is_drifting = Input.is_action_pressed("jump")
		wants_boost = Input.is_action_pressed("sprint") and input.y < 0.0
	is_boosting = wants_boost and boost > 0.0
	boost = clampf(boost + (-delta / BOOST_TIME if is_boosting else delta / BOOST_RETURN if not wants_boost else 0.0), 0.0, 1.0)

	var yaw: float = hero.get_body_yaw()
	var forward := Vector3(-sin(yaw), 0.0, -cos(yaw))
	var side := Vector3(cos(yaw), 0.0, -sin(yaw))
	var speed: float = hero.velocity.dot(forward)
	var slip: float = hero.velocity.dot(side)
	if hero.is_on_floor():
		if _was_in_air and hero.get_last_fall() > 7.0:
			CameraShake.add(hero.get_camera(), hero.global_position, 0.5)
		_was_in_air = false
		var wish: float = -input.y * (BOOST_SPEED if is_boosting else MAX_SPEED if input.y < 0.0 else BACK_SPEED)
		var push: float = ACCELERATION * (1.7 if is_boosting else 1.0)
		if is_zero_approx(input.y):
			push = 7.0
		elif wish * speed < 0.0:
			push = BRAKES
		if is_drifting:
			wish *= 0.75
		speed = move_toward(speed, wish, push * delta)
		slip = move_toward(slip, 0.0, (DRIFT_GRIP if is_drifting else GRIP) * delta)
		# На месте машина не крутится, а задним ходом руль работает наоборот.
		yaw -= input.x * (DRIFT_TURN if is_drifting else TURN) * clampf(speed / 6.0, -1.0, 1.0) * delta
		hero.velocity = forward * speed + side * slip + Vector3.DOWN * 0.5
	else:
		_was_in_air = true
		hero.velocity += Vector3.DOWN * hero.get_gravity_force() * delta
		# В полёте нос можно немного довернуть.
		yaw -= input.x * 0.8 * delta
	hero.set_body_yaw(yaw)
	_steer = input.x


## Герой уже сдвинулся: смотрим, во что врезались, и стреляем.
func after_move(hero: Player, before: Vector3, delta: float) -> void:
	for id: int in _ram_wait.keys():
		_ram_wait[id] -= delta
		if _ram_wait[id] <= 0.0:
			_ram_wait.erase(id)
	_ram(hero)
	_crash(hero, before, delta)
	_update_gun(hero, delta)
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
		if absf(way.y) > 2.2 or way.length() > 6.0:
			continue
		var own: Vector3 = way.rotated(Vector3.UP, -yaw)
		var is_small: bool = robot.is_head_deadly
		var size: float = 0.5 if is_small else 1.3
		if absf(own.x) > 1.2 + size or absf(own.z) > 2.0 + size:
			continue
		var flat: Vector3 = way * Vector3(1, 0, 1)
		var speed: float = (hero.velocity - robot.velocity).dot(flat.normalized())
		if speed < RAM_SPEED:
			continue
		_ram_wait[robot.get_instance_id()] = RAM_PAUSE
		var power: int = maxi(roundi(speed * RAM_POWER), 1)
		var is_kill: bool = robot.health.current <= power
		robot.feel_hit(Robot.Part.BLAST, flat.normalized(), power)
		robot.take_damage(power)
		hero.hit_confirmed.emit(is_kill, false)
		CameraShake.add(hero.get_camera(), hero.global_position, 0.35 if is_small else 0.9)
		Impact.burst(get_tree(), hero.global_position + flat * 0.6 + Vector3.UP * 0.9, -flat.normalized())
		if not is_small:
			# Великан тяжёлый: машина почти останавливается и мнётся сама.
			hero.velocity *= 0.3
			hero.take_damage(4, Player.Source.OTHER, robot.get_title())
			return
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
	_aim = Vector2(atan2(-way.x, -way.z), asin(clampf(way.y, -1.0, 1.0)))
	var is_pulled: bool = hero.is_controlled() and Input.is_action_pressed("shoot")
	if not is_pulled:
		_wait_for_trigger = false
	_fires = is_pulled and not _wait_for_trigger and not is_overheated
	if _fires and _shot_wait <= 0.0:
		_shot_wait = SHOT_INTERVAL
		heat += SHOT_HEAT
		if heat >= 1.0:
			is_overheated = true
		_shoot(true)


## Точка, вокруг которой крутится пулемёт.
func _get_pivot(hero: Player) -> Vector3:
	return hero.global_position + Vector3(0.0, 1.9, 0.42).rotated(Vector3.UP, hero.get_body_yaw())


## is_real — у водителя: он и считает попадания. Остальные только показывают.
func _shoot(is_real: bool) -> void:
	if Network.mode == Network.Mode.SERVER:
		return
	var from: Vector3 = _get_pivot(_hero)
	var way: Vector3 = Vector3.FORWARD.rotated(Vector3.RIGHT, _aim.y).rotated(Vector3.UP, _aim.x)
	var spread: float = 0.004 + heat * 0.012
	way = (way + Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * spread).normalized()
	var end: Vector3 = from + way * SHOT_RANGE
	var hit: Dictionary = Team.cast_ray(get_world_3d(), from, end, HIT_LAYERS, [_hero.get_rid()], _hero.team)
	if hit:
		end = hit.position
		Impact.burst(get_tree(), hit.position, hit.normal)
		if is_real and hit.collider.has_method("take_damage") and not hit.collider is Player:
			var robot: Robot = hit.collider.get("robot")
			var is_kill: bool = robot != null and robot.health.is_alive() and robot.health.current <= SHOT_DAMAGE
			hit.collider.take_damage(SHOT_DAMAGE)
			if robot:
				_hero.hit_confirmed.emit(is_kill, false)
	_barrel = 1 - _barrel
	_recoil = 1.0
	var beam: LaserBeam = BEAM.instantiate()
	get_parent().add_child(beam)
	beam.set_look(TRACER, 0.8)
	beam.show_between(_muzzle.global_position + _barrels.global_basis.x * (0.1 if _barrel else -0.1), end)
	$Shot.pitch_scale = randf_range(0.92, 1.05)
	$Shot.play()
	if is_real:
		CameraShake.add(_hero.get_camera(), global_position, 0.07)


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
	_spin = fposmod(_spin + moving * delta / WHEEL_RADIUS, TAU)
	for i in 4:
		_wheels[i].rotation = Vector3(-_spin, (-_steer * 0.45) if i < 2 else 0.0, 0.0)
	_steer = lerpf(_steer, 0.0, 1.0 - exp(-6.0 * delta))
	_dust.emitting = driver != 0 and absf(moving) > 5.0 and _hero.global_position.y < 6.0
	_smoke.emitting = armor < ARMOR * 0.4
	_engine.pitch_scale = 0.75 + absf(_shown_speed) / BOOST_SPEED * 1.35 + (0.2 if is_boosting else 0.0)
	_recoil = move_toward(_recoil, 0.0, delta * 9.0)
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
