class_name BaseBridge
extends Node3D
## Командный мостик: рубка на вершине базы, открывается со второго уровня.
## Герой входит по E, видит карту из окон (или снаружи, клавиша V) и ведёт
## бой всей базой: пушки, залпы ракет с захватом целей, артиллерия, приказы башням.
## Узел одинаковый у всех. Кто на мостике и что запущено, решает сервер,
## а попадания пушек и ракет, как у башен, считает сам командир.

const MODEL: PackedScene = preload("res://assets/models/center_base/bridge.glb")
const RAY: PackedScene = preload("res://scenes/weapons/laser_beam.tscn")
const FIRST_LEVEL: int = 2
## Высота пола рубки на каждом уровне базы.
## Во сколько раз рубка маленькой базы крупнее самой базы.
const ROOMY: float = 1.18
const FLOOR: Array[float] = [0.0, 9.1, 9.1, 13.9, 13.9]
const EYE := Vector3(0.0, 1.72, -2.35)
const FOV: float = 80.0
const ZOOM_FOV: float = 32.0
const REACH: float = 110.0
const CANNON_INTERVAL: float = 0.13
## Урон одного выстрела на втором, третьем, четвёртом и пятом уровне базы.
const CANNON_DAMAGE: Array[float] = [2.0, 2.4, 3.0, 3.6]
const HEAT_PER_SHOT: float = 0.024
const VOLLEY_DAMAGE: int = 5
const VOLLEY_REACH: float = 80.0
const LOCK_INTERVAL: float = 0.12
## Насколько далеко от центра экрана может быть цель, в градусах.
const LOCK_ANGLE: float = 20.0
## Пока командир на мостике, все башни команды стреляют быстрее.
const COMMAND_FIRE: float = 1.15
## Приказы: название, с какого уровня базы, перезарядка, клавиша на экране и действие.
const POWERS: Dictionary[String, Array] = {
	"volley": ["Залп ракет", 2, 6.0, "ПКМ", ""],
	"barrage": ["Артобстрел", 2, 20.0, "1", "slot_1"],
	"focus": ["Общая цель", 2, 10.0, "2", "slot_2"],
	"wave": ["Ударная волна", 3, 32.0, "3", "slot_3"],
	"rush": ["Форсаж башен", 3, 45.0, "4", "slot_4"],
	"repair": ["Ремонт", 3, 50.0, "5", "slot_5"],
	"dome": ["Купол", 4, 55.0, "6", "slot_6"],
	"cannon": ["Главное орудие", 5, 14.0, "R", "strike"],
}
const BARRAGE_SHELLS: int = 12
const BARRAGE_RADIUS: float = 8.0
const BARRAGE_DAMAGE: int = 9
const FOCUS_TIME: float = 9.0
const WAVE_RADIUS: float = 26.0
const WAVE_DAMAGE: int = 8
const RUSH_TIME: float = 10.0
const RUSH_SPEED: float = 1.7
const DOME_TIME: float = 12.0
const DOME_RADIUS: float = 15.0

## Номер игрока на мостике. Ноль — никого.
var driver: int = 0
## Мостиком управляет игрок за этим компьютером.
var is_manual: bool = false
var is_controlled: bool = true
var is_outside: bool = false
var is_auto: bool = false
var heat: float = 0.0
var is_overheated: bool = false
var locks: Array[Robot] = []
var waits: Dictionary[String, float] = {}
var town: CoreTown

var _yaw: float = 0.0
var _pitch: float = -0.12
var _shot_time: float = 0.0
var _side: int = 0
var _lock_time: float = 0.0
var _is_locking: bool = false
var _wait_for_release: bool = false
var _publish_time: float = 0.0
var _rush_time: float = 0.0
var _focus_time: float = 0.0
var _rest: float = 0.0
var _model: Node3D
var _guns: Node3D
var _console: Node3D
var _lifts: Array[CabinLift] = []
var _camera := Camera3D.new()
var _shot_sound := AudioStreamPlayer3D.new()
var _view: BridgeView


func _ready() -> void:
	name = "Bridge"
	town = get_parent()
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	for id: String in POWERS:
		waits[id] = 0.0
	_camera.near = 0.08
	_camera.far = 600.0
	add_child(_camera)
	_shot_sound.stream = preload("res://assets/audio/rover_shoot.wav")
	_shot_sound.bus = &"SFX"
	_shot_sound.volume_db = -9.0
	_shot_sound.unit_size = 16.0
	_shot_sound.max_polyphony = 4
	add_child(_shot_sound)
	if Network.mode == Network.Mode.SERVER:
		return
	_model = MODEL.instantiate()
	add_child(_model)
	for part: String in ["Deck", "Nest"]:
		_model.find_child(part).free()
	_guns = _model.find_child("Guns")
	_console = _model.find_child("Console")
	# Окна без стёкол: из рубки стреляют, а внутрь залезают.
	_model.find_child("Glass").free()
	var hologram := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(0.95, 0.39)
	hologram.mesh = quad
	hologram.material_override = BridgeRadar.create_material()
	hologram.position = Vector3(0, 1.17, -2.98)
	hologram.rotation.x = -0.5
	hologram.name = "Hologram"
	hologram.hide()
	_console.add_child(hologram)
	# Экраны пульта у самых глаз: обычное свечение слепило бы.
	var console: MeshInstance3D = _console
	for i in console.mesh.get_surface_count():
		var material := console.mesh.surface_get_material(i) as StandardMaterial3D
		if material and material.emission_enabled:
			material = material.duplicate()
			material.albedo_color = Color(0.02, 0.06, 0.09)
			material.emission_energy_multiplier = 0.22
			console.set_surface_override_material(i, material)
	var lamp := OmniLight3D.new()
	lamp.light_color = Team.COLORS[town.get_parent().team].lerp(Color.WHITE, 0.2)
	lamp.light_energy = 1.4
	lamp.omni_range = 7.0
	lamp.position.y = 2.0
	add_child(lamp)
	# Пульт виден, только когда за ним кто-то стоит: иначе мешал бы ходить.
	_console.hide()
	for i in 2:
		_lifts.append(CabinLift.create(self, PI / 8.0 + PI * i))
		town.add_child.call_deferred(_lifts[i])
	fit()


func is_open() -> bool:
	return town.level >= FIRST_LEVEL


## Где рубка стоит на этом уровне базы. В «Базах» крепость меньше,
## но герой должен помещаться в рубке в полный рост.
func get_place() -> Transform3D:
	var factor: float = town.get_scale_factor()
	return Transform3D(Basis.from_scale(Vector3.ONE * (factor if factor >= 1.0 else factor * ROOMY)), Vector3.UP * FLOOR[town.level - 1] * factor)


## Герой сам залез в рубку: стены прикрывают его, стрелять можно в окна.
func is_in_cabin(point: Vector3) -> bool:
	if not is_open():
		return false
	var own: Vector3 = (town.global_transform * get_place()).affine_inverse() * point
	return own.y > -0.3 and own.y < 2.4 and Vector2(own.x, own.z).length() < 4.3


## Рубка появляется со второго уровня и поднимается вместе с базой.
func fit() -> void:
	var place: Transform3D = get_place()
	scale = place.basis.get_scale()
	visible = is_open()
	var height: float = place.origin.y
	var hero: Player = Player.find_local(get_tree()) if is_inside_tree() else null
	# Если герой в рубке, она поднимается сразу: иначе он увидел бы пустоту.
	var has_guest: bool = hero != null and is_in_cabin(hero.global_position)
	if visible and not has_guest and position.y != height and is_node_ready() and Network.mode != Network.Mode.SERVER:
		create_tween().tween_property(self, "position:y", height, 1.4).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	else:
		position.y = height
	for lift: CabinLift in _lifts:
		lift.fit()


func get_team() -> int:
	return (town.get_parent() as Structure).team


## Приказ открыт уровнем базы.
func is_power_open(id: String) -> bool:
	return town.level >= int(POWERS[id][1])


func _physics_process(delta: float) -> void:
	for id: String in waits:
		waits[id] = maxf(waits[id] - delta, 0.0)
	if _rush_time > 0.0:
		_rush_time -= delta
		if _rush_time <= 0.0:
			Turret.rushes[get_team()] = 1.0
	if _focus_time > 0.0:
		_focus_time -= delta
		if _focus_time <= 0.0:
			Turret.focuses[get_team()] = null
	heat = maxf(heat - delta * (0.4 if is_overheated else 0.17), 0.0)
	if heat <= 0.0:
		is_overheated = false
	if not is_manual:
		return
	if not is_controlled or not _camera.current:
		_is_locking = false
		return
	_auto_aim(delta)
	_shot_time -= delta
	if not Input.is_action_pressed("shoot"):
		_wait_for_release = false
	elif not _wait_for_release and not is_overheated and _shot_time <= 0.0:
		_shot_time = CANNON_INTERVAL
		_shoot()
	_update_locks(delta)
	_publish_time -= delta
	if Network.is_online() and _publish_time <= 0.0:
		_publish_time = 0.1
		_show_aim.rpc(_yaw)


func _process(delta: float) -> void:
	if _guns == null or not visible:
		return
	_guns.rotation.y = lerp_angle(_guns.rotation.y, _yaw, 1.0 - exp(-14.0 * delta))
	if not is_manual:
		return
	_console.rotation.y = _yaw
	var turn := Basis.from_euler(Vector3(_pitch, _yaw, 0.0))
	if is_outside:
		_camera.position = Vector3.UP * 3.5 + turn * Vector3(0.0, 2.0, 17.0)
		# Камера не должна уходить под землю.
		_camera.global_position.y = maxf(_camera.global_position.y, 1.0)
	else:
		_camera.position = Basis(Vector3.UP, _yaw) * EYE
	_camera.basis = turn
	var is_zoomed: bool = is_controlled and Input.is_action_pressed("sprint")
	_camera.fov = lerpf(_camera.fov, ZOOM_FOV if is_zoomed else FOV, 1.0 - exp(-12.0 * delta))
	BridgeRadar.update(_console.get_node("Hologram"), get_tree(), town.global_position, _yaw, get_team())


func _unhandled_input(event: InputEvent) -> void:
	if not is_manual or not is_controlled or not _camera.current:
		return
	if event is InputEventMouseMotion:
		var turn: Vector2 = event.screen_relative * deg_to_rad(0.1) * GameSettings.mouse_speed * (_camera.fov / FOV)
		_yaw -= turn.x
		_pitch = clampf(_pitch - turn.y, -1.1, 0.9)
	elif event.is_action_pressed("toggle_view"):
		is_outside = not is_outside
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("jump"):
		is_auto = not is_auto
	else:
		for id: String in POWERS:
			if POWERS[id][4] and event.is_action_pressed(POWERS[id][4]):
				_order(id)


# --- Командир ---

func start(view: BridgeView) -> void:
	is_manual = true
	_view = view
	_view.bridge = self
	_wait_for_release = true
	_camera.make_current()
	_console.get_node("Hologram").show()


func stop() -> void:
	is_manual = false
	_is_locking = false
	locks.clear()
	if _view:
		_view.bridge = null
	if _console:
		_console.get_node("Hologram").hide()


func get_camera() -> Camera3D:
	return _camera


## Куда смотрит прицел: стена, враг или точка вдали.
func get_aim_point() -> Vector3:
	var way: Vector3 = -_camera.global_basis.z
	# Снаружи камера стоит за рубкой: то, что между ними, не мешает.
	var from: Vector3 = _camera.global_position + way * (15.0 * scale.x if is_outside else 0.0)
	var hit: Dictionary = Team.cast_ray(get_world_3d(), from, from + way * REACH, Turret.HIT_LAYERS, _get_own_bodies(), get_team())
	return hit.position if hit else from + way * REACH


func _get_own_bodies() -> Array[RID]:
	var bodies: Array[RID] = [(town.get_parent() as CollisionObject3D).get_rid()]
	for turret: Turret in get_tree().get_nodes_in_group("turrets"):
		if turret.team == get_team():
			bodies.append(turret.get_rid())
	return bodies


## Живые враги, которых видно: ближе к прицелу — раньше в списке.
func find_targets(angle: float, reach: float) -> Array[Robot]:
	var found: Array[Robot] = []
	var away: Dictionary[Robot, float] = {}
	var from: Vector3 = _camera.global_position
	for robot: Robot in get_tree().get_nodes_in_group("enemies"):
		if robot.team == get_team() or not robot.health.is_alive() or robot.is_cloaked:
			continue
		var offset: Vector3 = robot.get_aim_point() - from
		var turn: float = rad_to_deg((-_camera.global_basis.z).angle_to(offset))
		if turn < angle and offset.length() < reach:
			away[robot] = turn
			found.append(robot)
	found.sort_custom(func(a: Robot, b: Robot) -> bool: return away[a] < away[b])
	return found


## Автонаведение: пушки сами ведут ближайшую к прицелу цель с упреждением.
func _auto_aim(delta: float) -> void:
	if not is_auto:
		return
	var found: Array[Robot] = find_targets(16.0, VOLLEY_REACH)
	if found.is_empty():
		return
	var way: Vector3 = _camera.global_position.direction_to(found[0].get_aim_point())
	var weight: float = 1.0 - exp(-9.0 * delta)
	_yaw = lerp_angle(_yaw, atan2(-way.x, -way.z) - town.global_rotation.y, weight)
	_pitch = lerpf(_pitch, asin(way.y), weight)


func _get_muzzle(side: int) -> Vector3:
	var turn: float = _yaw + (0.36 if side == 0 else -0.36)
	return global_transform * (Basis(Vector3.UP, turn) * Vector3(0.0, -1.0, -6.0))


func _shoot() -> void:
	heat += HEAT_PER_SHOT
	if heat >= 1.0:
		is_overheated = true
	_side = 1 - _side
	var from: Vector3 = _get_muzzle(_side)
	var point: Vector3 = get_aim_point()
	var hit: Dictionary = Team.cast_ray(get_world_3d(), from, from + from.direction_to(point) * (from.distance_to(point) + 1.5), Turret.HIT_LAYERS, _get_own_bodies(), get_team())
	if hit:
		point = hit.position
		_rest += CANNON_DAMAGE[town.level - FIRST_LEVEL] * float(Turret.boosts[get_team()].get("damage", 1.0))
		var power: int = floori(_rest)
		_rest -= power
		if hit.collider.has_method("take_damage"):
			hit.collider.take_damage(power)
			_view.show_hit()
		elif hit.collider is Structure and Network.is_bases:
			hit.collider.hit_by_player(power)
		else:
			get_tree().call_group("map_ruin", "chip_at", point, 0.8, power * 2)
	_show_shot(from, point, hit.get("normal", Vector3.ZERO))
	CameraShake.add(_camera, _camera.global_position, 0.05)
	if Network.is_online():
		_show_shot.rpc(from, point, hit.get("normal", Vector3.ZERO))


@rpc("any_peer", "call_remote", "unreliable")
func _show_shot(from: Vector3, point: Vector3, normal: Vector3) -> void:
	if Network.mode == Network.Mode.SERVER:
		return
	var beam: LaserBeam = RAY.instantiate()
	get_tree().current_scene.add_child(beam)
	beam.set_look(Turret.TRACER, 1.5)
	beam.show_between(from, point)
	if normal != Vector3.ZERO:
		Impact.burst(get_tree(), point, normal)
	_shot_sound.pitch_scale = randf_range(0.8, 0.88)
	_shot_sound.play()


@rpc("any_peer", "call_remote", "unreliable_ordered")
func _show_aim(yaw: float) -> void:
	if multiplayer.get_remote_sender_id() == driver:
		_yaw = yaw


## Правая кнопка держит захват: цели добавляются по одной, отпустил — залп.
func _update_locks(delta: float) -> void:
	for i in range(locks.size() - 1, -1, -1):
		if not is_instance_valid(locks[i]) or not locks[i].health.is_alive():
			locks.remove_at(i)
	if Input.is_action_pressed("aim") and waits.volley <= 0.0:
		_is_locking = true
		_lock_time -= delta
		if _lock_time <= 0.0 and locks.size() < get_max_locks():
			for robot: Robot in find_targets(LOCK_ANGLE, VOLLEY_REACH):
				if robot not in locks:
					locks.append(robot)
					_lock_time = LOCK_INTERVAL
					_view.show_lock()
					break
	elif _is_locking:
		_is_locking = false
		if not locks.is_empty():
			waits.volley = POWERS.volley[2]
			var paths: Array[NodePath] = []
			for robot: Robot in locks:
				paths.append(get_path_to(robot))
			_launch_volley(paths, true)
			if Network.is_online():
				_show_volley.rpc(paths)
		locks.clear()


func get_max_locks() -> int:
	return 2 + town.level * 2


func is_locking() -> bool:
	return _is_locking


@rpc("any_peer", "call_remote", "reliable")
func _show_volley(paths: Array[NodePath]) -> void:
	if multiplayer.get_remote_sender_id() == driver:
		_launch_volley(paths.slice(0, 12), false)


## По две ракеты на цель. Вылетают из четырёх блоков на крыше.
func _launch_volley(paths: Array[NodePath], is_real: bool) -> void:
	for i in paths.size() * 2:
		var robot := get_node_or_null(paths[i % paths.size()]) as Robot
		if robot == null:
			continue
		var rocket := HomingRocket.new()
		rocket.is_real = is_real
		rocket.team = get_team()
		rocket.damage = roundi(VOLLEY_DAMAGE * float(Turret.boosts[get_team()].get("damage", 1.0)))
		rocket.target = robot
		rocket.point = robot.global_position
		rocket.top_speed = 42.0
		rocket.agility = 6.5
		get_tree().current_scene.add_child(rocket)
		var side := Basis(Vector3.UP, PI / 4.0 + PI / 2.0 * (i % 4))
		rocket.launch(global_transform * (side * Vector3(randf_range(-0.5, 0.5), 2.9, -4.0)), (side * Vector3(0.0, 1.1, -1.0)).normalized(), i * 0.06)
	_play(preload("res://assets/audio/turret_rocket.wav"), -1.0)


func _order(id: String) -> void:
	if not is_power_open(id) or waits[id] > 0.0:
		_view.deny()
		return
	var who := NodePath()
	var point: Vector3 = get_aim_point()
	if id == "focus":
		var found: Array[Robot] = find_targets(LOCK_ANGLE, REACH)
		if found.is_empty():
			_view.deny()
			return
		who = get_path_to(found[0])
	_ask_power.rpc_id(1, id, point, who)


# --- Сервер ---

func request_board(value: bool) -> void:
	_ask_board.rpc_id(1, value)


func _get_asker() -> Player:
	var id: int = multiplayer.get_remote_sender_id() if Network.is_online() else 1
	for hero: Player in get_tree().get_nodes_in_group("player"):
		if hero.peer_id == id and hero.team == get_team():
			return hero
	return null


@rpc("any_peer", "call_local", "reliable")
func _ask_board(value: bool) -> void:
	if not Network.is_host():
		return
	var hero: Player = _get_asker()
	if hero == null:
		return
	if value and driver == 0 and is_open() and hero.health.is_alive() and hero.vehicle == null:
		set_driver.rpc(hero.peer_id)
	elif not value and driver == hero.peer_id:
		set_driver.rpc(0)


## Командир вышел из игры, или бой начался заново.
func release(peer: int) -> void:
	if driver == peer and driver != 0:
		set_driver.rpc(0)


@rpc("authority", "call_local", "reliable")
func set_driver(peer: int) -> void:
	for hero: Player in get_tree().get_nodes_in_group("player"):
		if hero.peer_id == driver or hero.peer_id == peer:
			hero.set_inside(hero.peer_id == peer)
	driver = peer
	if _console:
		_console.visible = peer != 0
	town.refresh_boosts()
	if peer != 0:
		_play(preload("res://assets/audio/base_upgrade.wav"), -10.0)


@rpc("any_peer", "call_local", "reliable")
func _ask_power(id: String, point: Vector3, who: NodePath) -> void:
	if not Network.is_host() or not POWERS.has(id) or id == "volley":
		return
	var hero: Player = _get_asker()
	if hero == null or driver != hero.peer_id or not is_power_open(id) or waits[id] > 0.0:
		return
	if not point.is_finite() or (id == "focus" and not get_node_or_null(who) is Robot):
		return
	var offset: Vector3 = (point - town.global_position).limit_length(REACH)
	_use_power.rpc(id, town.global_position + offset, who, randi())


@rpc("authority", "call_local", "reliable")
func _use_power(id: String, point: Vector3, who: NodePath, luck: int) -> void:
	waits[id] = POWERS[id][2]
	var team: int = get_team()
	var is_host: bool = Network.is_host()
	var boost: float = Turret.boosts[team].get("damage", 1.0)
	match id:
		"barrage":
			_start_barrage(point, luck, roundi(BARRAGE_DAMAGE * boost))
		"focus":
			Turret.focuses[team] = get_node_or_null(who) as Robot
			_focus_time = FOCUS_TIME
			_play(preload("res://assets/audio/ui_wave.wav"), -4.0)
		"wave":
			EmpWave.start(get_tree().current_scene, town.global_position + Vector3.UP * 2.0, WAVE_RADIUS, 0.0, team)
			for robot: Robot in _find_near(WAVE_RADIUS):
				robot.chill(0.35, 4.0)
				if is_host:
					robot.knock_back(town.global_position)
					robot.take_damage(roundi(WAVE_DAMAGE * boost))
		"rush":
			Turret.rushes[team] = RUSH_SPEED
			_rush_time = RUSH_TIME
			_play(preload("res://assets/audio/ability_rage.wav"), 0.0)
		"repair":
			_repair(is_host)
		"dome":
			var dome := EnergyDome.new()
			dome.team = team
			dome.radius = DOME_RADIUS * scale.x
			dome.life_time = DOME_TIME
			dome.color = Color(0.4, 0.85, 1.0)
			get_tree().current_scene.add_child(dome)
			dome.cover(DOME_RADIUS * scale.x, CoreTown.TOP[town.level - 1] * town.get_scale_factor() + 1.5)
			dome.global_position = town.global_position + Vector3.UP * dome.position.y
		"cannon":
			town.shoot_cannon(point)
	if is_manual:
		_view.show_order(id)


func _find_near(reach: float) -> Array[Robot]:
	var found: Array[Robot] = []
	for robot: Robot in get_tree().get_nodes_in_group("enemies"):
		if robot.team != get_team() and robot.health.is_alive() and robot.global_position.distance_to(town.global_position) < reach:
			found.append(robot)
	return found


## Снаряды ложатся россыпью. Случайность у всех одна и та же: зерно прислал сервер.
func _start_barrage(point: Vector3, luck: int, damage: int) -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = luck
	DangerZone.show_at(get_tree().current_scene, point, BARRAGE_RADIUS, 1.5)
	_play(preload("res://assets/audio/turret_mortar.wav"), 2.0)
	for i in BARRAGE_SHELLS:
		var spot: Vector3 = point + Vector3.FORWARD.rotated(Vector3.UP, dice.randf() * TAU) * sqrt(dice.randf()) * BARRAGE_RADIUS
		var shell: MortarShell = MortarShell.create()
		shell.is_real = Network.is_host()
		shell.team = get_team()
		shell.radius = 3.6
		shell.ruin_damage = 60
		shell.flight_time = 1.3 + i * 0.13
		shell.arc_height = 12.0
		get_tree().current_scene.add_child(shell)
		shell.launch(global_position + Vector3.UP * 3.0, spot, damage)


## Луч ремонта тянется к каждой своей башне. Базе возвращает десятую часть.
func _repair(is_host: bool) -> void:
	_play(preload("res://assets/audio/ability_heal.wav"), 2.0)
	for turret: Turret in get_tree().get_nodes_in_group("turrets"):
		if turret.team != get_team() or not turret.health.is_alive():
			continue
		if Network.mode != Network.Mode.SERVER:
			Lightning.strike(get_tree().current_scene, global_position + Vector3.UP * 2.8, turret.global_position + Vector3.UP, Color(0.35, 1.0, 0.5))
		if is_host:
			turret.health.current = mini(turret.health.current + ceili(turret.health.maximum * 0.5), turret.health.maximum)
	if is_host:
		var health: Health = (town.get_parent() as Structure).health
		health.current = mini(health.current + ceili(health.maximum * 0.1), health.maximum)


func reset() -> void:
	if driver != 0:
		set_driver.rpc(0)
	for id: String in waits:
		waits[id] = 0.0


func _exit_tree() -> void:
	Turret.rushes[get_team()] = 1.0
	Turret.focuses[get_team()] = null


func _play(stream: AudioStream, volume: float) -> void:
	town.play_sound(stream, volume)
