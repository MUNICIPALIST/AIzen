class_name Turret
extends Structure
## Башня. Сама ищет цель и стреляет, а игрок может «вселиться» в неё
## и целиться мышью. Здесь только механика: кого выбрать и когда стрелять.
## Всё, что движется и светится, живёт в TurretModel.

enum Kind {
	GUN, ## Пулемёт: стреляет часто, бьёт слабо. Хорош против толпы и дронов.
	RAIL, ## Рельса: долго заряжается, пробивает всех на линии.
	MORTAR, ## Мортира: взрыв по площади, но дронов не достаёт.
	CRYO, ## Крио: замораживает всех вокруг, почти не ранит.
}

const NAMES: Dictionary[Kind, String] = {
	Kind.GUN: "Пулемёт", Kind.RAIL: "Рельса", Kind.MORTAR: "Мортира", Kind.CRYO: "Крио",
}
const HINTS: Dictionary[Kind, String] = {
	Kind.GUN: "толпа и дроны", Kind.RAIL: "пробивает насквозь",
	Kind.MORTAR: "взрыв, не бьёт дронов", Kind.CRYO: "замедляет всех рядом",
}
const COSTS: Dictionary[Kind, int] = {Kind.GUN: 100, Kind.RAIL: 175, Kind.MORTAR: 200, Kind.CRYO: 125}
const DAMAGE: Dictionary[Kind, int] = {Kind.GUN: 1, Kind.RAIL: 8, Kind.MORTAR: 5, Kind.CRYO: 1}
const INTERVAL: Dictionary[Kind, float] = {Kind.GUN: 0.35, Kind.RAIL: 2.6, Kind.MORTAR: 3.0, Kind.CRYO: 0.8}
const RANGE: Dictionary[Kind, float] = {Kind.GUN: 18.0, Kind.RAIL: 32.0, Kind.MORTAR: 28.0, Kind.CRYO: 10.0}
const MAX_LEVEL: int = 3
## Каждый уровень ускоряет стрельбу во столько раз.
const LEVEL_SPEED: float = 1.45
## Под управлением игрока башня стреляет быстрее: есть смысл вселяться.
const MANUAL_SPEED: float = 1.6
const TURN_SPEED: float = 6.0
const MIN_PITCH: float = -40.0
const MAX_PITCH: float = 60.0
## Доля потраченных кредитов, которую возвращает продажа.
const REFUND: float = 0.6
## Ближе мортира не стреляет: снаряд летит по дуге.
const MORTAR_MIN_RANGE: float = 6.0
const CHILL_TIME: float = 1.3
const SOUNDS: Dictionary[Kind, AudioStream] = {
	Kind.GUN: preload("res://assets/audio/turret_gun.wav"), Kind.RAIL: preload("res://assets/audio/turret_rail.wav"),
	Kind.MORTAR: preload("res://assets/audio/turret_mortar.wav"), Kind.CRYO: preload("res://assets/audio/turret_cryo.wav"),
}
const VOLUMES: Dictionary[Kind, float] = {Kind.GUN: -13.0, Kind.RAIL: -7.0, Kind.MORTAR: -7.0, Kind.CRYO: -15.0}
const LASER_BEAM: PackedScene = preload("res://scenes/weapons/laser_beam.tscn")
const IMPACT: PackedScene = preload("res://scenes/weapons/impact.tscn")
const RAIL_BEAM: Material = preload("res://scenes/defense/rail_beam.tres")
const TRACER: Material = preload("res://scenes/defense/tracer.tres")
## Стены (слой 1) и точные хитбоксы роботов (слой 3).
const HIT_LAYERS: int = 1 | 4
const HERO_LAYER: int = 8
## Урон по чужому герою: у него мало здоровья, поэтому бьём слабее.
const HERO_DAMAGE: Dictionary[Kind, int] = {Kind.GUN: 1, Kind.RAIL: 4, Kind.MORTAR: 2, Kind.CRYO: 0}

## В метель башни видят хуже. Одно число на все башни.
static var range_factor: float = 1.0

var kind: Kind = Kind.GUN
var level: int = 1
var spent: int = 0
## Башней управляет игрок за этим компьютером.
var is_manual: bool = false
## Номер игрока, который сел за башню. Ноль — стреляет сама.
var driver: int = 0

var _cooldown: float = 0.0
## Моб, а в режиме «Две базы» ещё и чужой герой.
var _target: CharacterBody3D
var _search_time: float = 0.0
var _wait_for_trigger_release: bool = false
var _model: TurretModel
var _idle_time: float = randf() * 10.0
## Куда целится и стреляет ли товарищ, который сидит в этой башне.
var _driver_aim: Vector2 = Vector2.ZERO
var _driver_fires: bool = false
var _publish_time: float = 0.0

@onready var camera: Camera3D = $Aim/Camera
## Куда башня смотрит. Модель повторяет этот поворот.
@onready var _aim: Node3D = $Aim


## Дальность с учётом погоды.
func get_reach() -> float:
	return RANGE[kind] * range_factor


func _ready() -> void:
	add_to_group("turrets")
	_model = TurretModel.new()
	add_child(_model)
	_model.setup(kind)
	_model.set_level(level)
	$ShotSound.stream = SOUNDS[kind]
	$ShotSound.volume_db = VOLUMES[kind]
	$BuildSound.play()
	HealthBar.attach(self, health, 2.9, 1.8, Team.COLORS[team] if Network.is_bases else Color(0.35, 0.9, 1.0))
	if Network.is_bases:
		Team.add_ring(self, team, 1.5)
	health.changed.connect(func(current: int, maximum: int) -> void: _model.set_damaged(current < maximum * 0.5))


func _unhandled_input(event: InputEvent) -> void:
	if is_manual and event is InputEventMouseMotion:
		var turn: Vector2 = event.screen_relative * deg_to_rad(0.1) * GameSettings.mouse_speed
		_aim.rotation.y -= turn.x
		_aim.rotation.x = clampf(_aim.rotation.x - turn.y, deg_to_rad(MIN_PITCH), deg_to_rad(MAX_PITCH))


func _physics_process(delta: float) -> void:
	var interval: float = INTERVAL[kind] / pow(LEVEL_SPEED, level - 1) / (MANUAL_SPEED if driver != 0 else 1.0)
	_cooldown -= delta
	var wants_fire: bool
	if is_manual:
		wants_fire = _control_by_player()
		_publish_aim(wants_fire, delta)
	elif driver != 0:
		wants_fire = _control_by_teammate(delta)
	else:
		wants_fire = _control_by_itself(delta)
	_model.is_active = wants_fire
	# Рельса копит заряд только тогда, когда есть в кого стрелять.
	_model.charge = clampf(1.0 - _cooldown / interval, 0.0, 1.0)
	_model.point(_aim.rotation.y, _get_barrel_pitch())
	if wants_fire and _cooldown <= 0.0 and _model.is_ready_to_fire():
		_cooldown = interval
		_fire()


func set_manual(value: bool) -> void:
	is_manual = value
	_driver_aim = Vector2(_aim.rotation.y, _aim.rotation.x)
	_wait_for_trigger_release = value
	camera.current = value
	_target = null


func get_upgrade_cost() -> int:
	return COSTS[kind] * level


func can_upgrade() -> bool:
	return level < MAX_LEVEL


func upgrade() -> void:
	spent += get_upgrade_cost()
	level += 1
	$UpgradeSound.play()
	_model.set_level(level)


func get_refund() -> int:
	return roundi(spent * REFUND)


func get_title() -> String:
	return "%s, уровень %d" % [NAMES[kind], level]


## Урон наносит только одна копия башни: у того, кто за ней сидит,
## а если никого — там, где решается игра. Остальные только показывают выстрел.
func _is_real() -> bool:
	return is_manual or (driver == 0 and Network.is_host())


func _publish_aim(is_firing: bool, delta: float) -> void:
	_publish_time -= delta
	if Network.is_online() and _publish_time <= 0.0:
		_publish_time = 0.06
		_show_aim.rpc(_aim.rotation.y, _aim.rotation.x, is_firing)


@rpc("any_peer", "call_remote", "unreliable_ordered")
func _show_aim(yaw: float, pitch: float, is_firing: bool) -> void:
	if multiplayer.get_remote_sender_id() == driver:
		_driver_aim = Vector2(yaw, pitch)
		_driver_fires = is_firing


func _control_by_teammate(delta: float) -> bool:
	var weight: float = 1.0 - exp(-18.0 * delta)
	_aim.rotation.y = lerp_angle(_aim.rotation.y, _driver_aim.x, weight)
	_aim.rotation.x = lerp_angle(_aim.rotation.x, _driver_aim.y, weight)
	return _driver_fires


func _control_by_player() -> bool:
	if not Input.is_action_pressed("shoot"):
		_wait_for_trigger_release = false
		return false
	return not _wait_for_trigger_release


## Наводится сама. Возвращает true, когда пора стрелять.
func _control_by_itself(delta: float) -> bool:
	_search_time -= delta
	if _search_time <= 0.0 or not _is_good_target(_target):
		_search_time = 0.25
		_target = _find_target()
	if _target == null:
		# Медленно осматривается по сторонам.
		_idle_time += delta
		_aim.rotation.y = lerp_angle(_aim.rotation.y, sin(_idle_time * 0.4) * 0.9, 1.0 - exp(-1.5 * delta))
		_aim.rotation.x = lerp_angle(_aim.rotation.x, 0.0, 1.0 - exp(-1.5 * delta))
		return false
	var direction: Vector3 = _aim.global_position.direction_to(_target.get_aim_point())
	var weight: float = 1.0 - exp(-TURN_SPEED * delta)
	var yaw: float = atan2(-direction.x, -direction.z) - global_rotation.y
	_aim.rotation.y = lerp_angle(_aim.rotation.y, yaw, weight)
	_aim.rotation.x = lerp_angle(_aim.rotation.x, asin(direction.y), weight)
	return (-_aim.global_basis.z).dot(direction) > 0.985


## Робот, которому ближе всех до базы: он самый опасный.
func _find_target() -> CharacterBody3D:
	var core: Node3D = _find_home()
	var best: CharacterBody3D = null
	var best_distance: float = INF
	var targets: Array[Node] = get_tree().get_nodes_in_group("enemies")
	if Network.is_bases:
		targets.append_array(get_tree().get_nodes_in_group("player"))
	for body: CharacterBody3D in targets:
		if not _is_good_target(body):
			continue
		var distance: float = body.global_position.distance_to(core.global_position)
		if distance < best_distance:
			best = body
			best_distance = distance
	return best


## База, которую защищает эта башня.
func _find_home() -> Node3D:
	for core: Structure in get_tree().get_nodes_in_group("core"):
		if core.team == team:
			return core
	return self


func _is_good_target(body: CharacterBody3D) -> bool:
	if not is_instance_valid(body) or body.team == team or not body.health.is_alive():
		return false
	if body is Player and (body.is_hidden or kind == Kind.CRYO):
		return false
	var point: Vector3 = body.get_aim_point()
	var distance: float = _aim.global_position.distance_to(point)
	if distance > get_reach():
		return false
	if body is Robot and body.is_cloaked and distance > Robot.CLOAK_SIGHT:
		return false
	if kind == Kind.CRYO:
		return true
	if kind == Kind.MORTAR:
		# Снаряд перелетает стены, но в воздухе никого не догонит.
		return not (body is Robot and body.is_flying) and distance > MORTAR_MIN_RANGE
	# Стена между башней и роботом мешает стрелять.
	var hit: Dictionary = _cast_ray(_aim.global_position, point, [get_rid()])
	return hit.is_empty() or hit.collider.has_method("take_damage")


## Мортира всегда задирает ствол, остальные целятся прямо.
func _get_barrel_pitch() -> float:
	if kind != Kind.MORTAR:
		return _aim.rotation.x
	if driver != 0:
		return clampf(1.1 + _aim.rotation.x, 0.7, 1.3)
	if not is_instance_valid(_target):
		return 0.9
	return remap(_aim.global_position.distance_to(_target.global_position), 0.0, get_reach(), 1.3, 0.8)


func _fire() -> void:
	_model.fire()
	match kind:
		Kind.GUN:
			_shoot_ray(1, TRACER, 0.7)
		Kind.RAIL:
			_shoot_ray(8, RAIL_BEAM, 2.6)
		Kind.MORTAR:
			_launch_shell()
		Kind.CRYO:
			_chill()
	$ShotSound.pitch_scale = randf_range(0.94, 1.06)
	$ShotSound.play()


## Луч из прицела. pierce: сколько роботов он может пробить.
func _shoot_ray(pierce: int, material: Material, width: float) -> void:
	var from: Vector3 = _aim.global_position
	var end: Vector3 = from - _aim.global_basis.z * 90.0
	if is_instance_valid(_target) and driver == 0:
		end = from + from.direction_to(_target.get_aim_point()) * 90.0
	var exclude: Array[RID] = [get_rid()]
	for i in pierce:
		var hit: Dictionary = _cast_ray(from, end, exclude)
		if hit.is_empty():
			break
		if Network.mode != Network.Mode.SERVER:
			var impact: Impact = IMPACT.instantiate()
			get_parent().add_child(impact)
			impact.play(hit.position, hit.normal)
		if not hit.collider.has_method("take_damage"):
			# Сидя в башне, можно бить и по чужим постройкам.
			if hit.collider is Structure and is_manual and Network.is_bases:
				hit.collider.hit_by_player(DAMAGE[kind])
			end = hit.position
			break
		if _is_real():
			if hit.collider is Player:
				hit.collider.take_damage(HERO_DAMAGE[kind], Player.Source.SHOT, "Башня «%s»" % NAMES[kind])
			else:
				hit.collider.take_damage(DAMAGE[kind])
		exclude.append(hit.rid)
		if i == pierce - 1:
			end = hit.position
	if Network.mode == Network.Mode.SERVER:
		return
	var beam: LaserBeam = LASER_BEAM.instantiate()
	get_parent().add_child(beam)
	beam.set_look(material, width)
	beam.show_between(_model.get_muzzle(), end)


func _launch_shell() -> void:
	var point: Vector3
	if driver != 0:
		var from: Vector3 = camera.global_position
		var hit: Dictionary = _cast_ray(from, from - camera.global_basis.z * 60.0, [get_rid()])
		point = hit.position if hit else global_position - _aim.global_basis.z * get_reach()
	else:
		if not is_instance_valid(_target):
			return
		# Снаряд летит долго, поэтому бьём с упреждением.
		point = _target.global_position + _target.velocity * MortarShell.FLIGHT_TIME
	var shell: MortarShell = MortarShell.create()
	shell.is_real = _is_real()
	shell.team = team
	get_parent().add_child(shell)
	shell.launch(_model.get_muzzle(), point, DAMAGE[kind])


## Замораживает всех вокруг. Под управлением игрока — только впереди,
## зато ранит втрое сильнее.
func _chill() -> void:
	for node: Node in get_tree().get_nodes_in_group("enemies"):
		var robot := node as Robot
		if robot == null or robot.team == team or not robot.health.is_alive():
			continue
		var offset: Vector3 = robot.get_aim_point() - _aim.global_position
		if offset.length() > get_reach() * (1.4 if driver != 0 else 1.0):
			continue
		if driver != 0 and (-_aim.global_basis.z).dot(offset.normalized()) < 0.8:
			continue
		robot.chill(0.6 - 0.1 * level, CHILL_TIME)
		if _is_real():
			robot.take_damage(DAMAGE[kind] * (3 if is_manual else 1))


func _cast_ray(from: Vector3, to: Vector3, exclude: Array[RID]) -> Dictionary:
	var mask: int = HIT_LAYERS | HERO_LAYER if Network.is_bases else HIT_LAYERS
	return Team.cast_ray(get_world_3d(), from, to, mask, exclude, team)
