class_name Turret
extends Structure
## Башня. Сама ищет робота, который ближе всех к базе, и стреляет.
## Игрок может «вселиться» в неё: тогда целится мышью и стреляет сам.

enum Kind {
	GUN, ## Пулемёт: стреляет часто, бьёт слабо и недалеко.
	RAIL, ## Рельса: стреляет редко, бьёт сильно и далеко.
}

const NAMES: Dictionary[Kind, String] = {Kind.GUN: "Пулемёт", Kind.RAIL: "Рельса"}
const COSTS: Dictionary[Kind, int] = {Kind.GUN: 100, Kind.RAIL: 175}
const DAMAGE: Dictionary[Kind, int] = {Kind.GUN: 1, Kind.RAIL: 5}
const INTERVAL: Dictionary[Kind, float] = {Kind.GUN: 0.7, Kind.RAIL: 2.6}
const RANGE: Dictionary[Kind, float] = {Kind.GUN: 17.0, Kind.RAIL: 30.0}
const MAX_LEVEL: int = 3
## Каждый уровень ускоряет стрельбу во столько раз.
const LEVEL_SPEED: float = 1.45
## Под управлением игрока башня стреляет быстрее: есть смысл вселяться.
const MANUAL_SPEED: float = 1.6
const TURN_SPEED: float = 6.0
const MIN_PITCH: float = -45.0
const MAX_PITCH: float = 40.0
## Доля потраченных кредитов, которую возвращает продажа.
const REFUND: float = 0.6
const LASER_BEAM: PackedScene = preload("res://scenes/weapons/laser_beam.tscn")
const IMPACT: PackedScene = preload("res://scenes/weapons/impact.tscn")
## Стены (слой 1) и точные хитбоксы роботов (слой 3).
const HIT_LAYERS: int = 1 | 4

var kind: Kind = Kind.GUN
var level: int = 1
var spent: int = 0
## Башней сейчас управляет игрок.
var is_manual: bool = false

var _cooldown: float = 0.0
var _target: Robot
var _search_time: float = 0.0
var _wait_for_trigger_release: bool = false

@onready var camera: Camera3D = $Head/Camera
@onready var _head: Node3D = $Head
@onready var _muzzle: Marker3D = $Head/Muzzle


func _ready() -> void:
	add_to_group("turrets")
	$Head/GunBarrels.visible = kind == Kind.GUN
	$Head/RailBarrel.visible = kind == Kind.RAIL
	_show_level()


func _unhandled_input(event: InputEvent) -> void:
	if is_manual and event is InputEventMouseMotion:
		var turn: Vector2 = event.screen_relative * deg_to_rad(0.1) * GameSettings.mouse_speed
		_head.rotation.y -= turn.x
		_head.rotation.x = clampf(_head.rotation.x - turn.y, deg_to_rad(MIN_PITCH), deg_to_rad(MAX_PITCH))


func _physics_process(delta: float) -> void:
	_cooldown -= delta
	if is_manual:
		_control_by_player()
	else:
		_control_by_itself(delta)


func set_manual(value: bool) -> void:
	is_manual = value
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
	_show_level()


func get_refund() -> int:
	return roundi(spent * REFUND)


func get_title() -> String:
	return "%s, уровень %d" % [NAMES[kind], level]


func _control_by_player() -> void:
	if not Input.is_action_pressed("shoot"):
		_wait_for_trigger_release = false
	elif not _wait_for_trigger_release and _cooldown <= 0.0:
		var from: Vector3 = camera.global_position
		var to: Vector3 = from - camera.global_basis.z * 90.0
		var hit: Dictionary = _cast_ray(from, to)
		_shoot(hit.position if hit else to, MANUAL_SPEED)


func _control_by_itself(delta: float) -> void:
	_search_time -= delta
	if _search_time <= 0.0 or not _is_good_target(_target):
		_search_time = 0.25
		_target = _find_target()
	if _target == null:
		return
	var point: Vector3 = _target.global_position + Vector3.UP * 0.9
	var direction: Vector3 = _muzzle.global_position.direction_to(point) if _head.global_position.distance_to(point) > 2.0 else _head.global_position.direction_to(point)
	var weight: float = 1.0 - exp(-TURN_SPEED * delta)
	var yaw: float = atan2(-direction.x, -direction.z) - global_rotation.y
	_head.rotation.y = lerp_angle(_head.rotation.y, yaw, weight)
	_head.rotation.x = lerp_angle(_head.rotation.x, asin(direction.y), weight)
	if _cooldown <= 0.0 and (-_head.global_basis.z).dot(direction) > 0.985:
		_shoot(point, 1.0)


## Робот, которому ближе всех до базы: он самый опасный.
func _find_target() -> Robot:
	var core: Node3D = get_tree().get_first_node_in_group("core")
	var best: Robot = null
	var best_distance: float = INF
	for node: Node in get_tree().get_nodes_in_group("enemies"):
		var robot := node as Robot
		if not _is_good_target(robot):
			continue
		var distance: float = robot.global_position.distance_to(core.global_position)
		if distance < best_distance:
			best = robot
			best_distance = distance
	return best


func _is_good_target(robot: Robot) -> bool:
	if not is_instance_valid(robot) or not robot.health.is_alive():
		return false
	var point: Vector3 = robot.global_position + Vector3.UP * 0.9
	if _head.global_position.distance_to(point) > RANGE[kind]:
		return false
	# Стена между башней и роботом мешает стрелять.
	var hit: Dictionary = _cast_ray(_head.global_position, point)
	return hit.is_empty() or hit.collider.has_method("take_damage")


func _shoot(point: Vector3, speed: float) -> void:
	_cooldown = INTERVAL[kind] / pow(LEVEL_SPEED, level - 1) / speed
	var from: Vector3 = _muzzle.global_position
	var end: Vector3 = from + from.direction_to(point) * 90.0
	var hit: Dictionary = _cast_ray(from, end)
	if hit:
		end = hit.position
		var impact: Impact = IMPACT.instantiate()
		get_parent().add_child(impact)
		impact.play(hit.position, hit.normal)
		if hit.collider.has_method("take_damage"):
			hit.collider.take_damage(DAMAGE[kind])
	var beam: LaserBeam = LASER_BEAM.instantiate()
	get_parent().add_child(beam)
	beam.show_between(from, end)
	$ShotSound.pitch_scale = 1.25 if kind == Kind.GUN else 0.6
	$ShotSound.play()


func _cast_ray(from: Vector3, to: Vector3) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(from, to, HIT_LAYERS, [get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(query)


## Уровень видно по числу огней на корпусе.
func _show_level() -> void:
	for i in MAX_LEVEL:
		$Lights.get_child(i).visible = i < level
