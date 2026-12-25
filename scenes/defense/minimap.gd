extends Control
## Мини-карта: база, башни, мобы и герой. Рисуется простыми фигурами.

## Какой кусок мира показываем: x и z.
@export var area := Rect2(-58, -58, 116, 116)

const ENEMY := Color(1.0, 0.3, 0.25)
const FLYER := Color(1.0, 0.6, 0.2)
const TURRET := Color(0.4, 0.9, 1.0)
const CORE := Color(0.4, 1.0, 0.6)
## Столько секунд мигает постройка, которую бьют.
const ALERT_TIME: float = 1.2

## Наша команда. У красных карта перевёрнута: своя база всегда снизу.
var _team: int = Team.BLUE

var _redraw_time: float = 0.0
## Здоровье и тревога по номеру постройки: саму башню могут разрушить,
## и ссылка на неё станет негодной.
var _health: Dictionary[int, int] = {}
var _alerts: Dictionary[int, float] = {}



func _ready() -> void:
	var waves: Node = get_tree().get_first_node_in_group("wave_manager")
	# У круглой карты размер берём из правил боя.
	if not Network.is_bases and waves is DefenseWaves:
		area = waves.area.grow(4.0)


func _process(delta: float) -> void:
	for id: int in _alerts.keys():
		_alerts[id] -= delta
		if _alerts[id] <= 0.0:
			_alerts.erase(id)
	_redraw_time -= delta
	if _redraw_time <= 0.0:
		# Десяти раз в секунду для карты хватает.
		_redraw_time = 0.1
		_team = Team.get_local(get_tree())
		_check_damage()
		queue_redraw()


func _check_damage() -> void:
	var known: Dictionary[int, int] = {}
	for structure: Structure in _get_structures():
		var id: int = structure.get_instance_id()
		known[id] = structure.health.current
		if _health.get(id, 0) > structure.health.current:
			_alerts[id] = ALERT_TIME
	_health = known


func _get_structures() -> Array[Node]:
	return get_tree().get_nodes_in_group("turrets") + get_tree().get_nodes_in_group("core")


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.04, 0.07, 0.11, minf(HudLayout.plate * 1.1, 1.0)))
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.6, 0.8, 1.0, 0.35), false, 1.5)
	for building: Building in get_tree().get_nodes_in_group("buildings"):
		var half := Vector2(building.size.x, building.size.z) * 0.5
		var corners := PackedVector2Array()
		for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			corners.append(_to_map(building.to_global(Vector3(corner.x * half.x, 0, corner.y * half.y))))
		draw_colored_polygon(corners, Color(0.75, 0.85, 0.95, 0.3))
	# Открытые порталы мигают: оттуда придёт волна.
	for portal: EnemyPortal in get_tree().get_nodes_in_group("enemy_portals"):
		var place: Vector2 = _to_map(portal.global_position)
		if portal.is_open:
			draw_circle(place, 5.0 + sin(Time.get_ticks_msec() * 0.006) * 1.5, Color(ENEMY, 0.55))
		draw_arc(place, 6.0, 0.0, TAU, 16, ENEMY if portal.is_open else Color(1, 1, 1, 0.3), 1.5)
	for structure: Structure in _get_structures():
		var is_core: bool = structure.is_in_group("core")
		var point: Vector2 = _to_map(structure.global_position)
		draw_circle(point, 6.0 if is_core else 4.0, ENEMY if structure.team != _team else (CORE if is_core else TURRET))
		if fmod(_alerts.get(structure.get_instance_id(), 0.0), 0.4) > 0.2:
			draw_arc(point, 9.0, 0.0, TAU, 16, Color.RED, 2.0)
	for robot: Robot in get_tree().get_nodes_in_group("enemies"):
		if robot.health.is_alive() and not robot.is_cloaked:
			var color: Color = FLYER if robot.is_flying else ENEMY
			draw_circle(_to_map(robot.global_position), clampf(robot.bounty / 18.0, 2.0, 6.0), TURRET if robot.team == _team else color)
	for rover: Rover in get_tree().get_nodes_in_group("rovers"):
		if rover.driver == 0 and not rover.is_broken:
			draw_rect(Rect2(_to_map(rover.global_position) - Vector2(3.5, 3.5), Vector2(7, 7)), Color(1.0, 0.65, 0.2))
	# Цель задания: ромб, который пульсирует.
	for mission: Mission in get_tree().get_nodes_in_group("missions"):
		if mission.is_active():
			var place: Vector2 = _to_map(mission.get_goal_point())
			var half: float = 6.5 + sin(Time.get_ticks_msec() * 0.008) * 1.5
			var color: Color = Mission.DANGER if mission.state == Mission.State.FIGHT else Mission.COLOR
			draw_colored_polygon(PackedVector2Array([place + Vector2(0, -half), place + Vector2(half, 0), place + Vector2(0, half), place + Vector2(-half, 0)]), color)
	for hero: Player in get_tree().get_nodes_in_group("player"):
		if hero.is_local:
			_draw_hero(hero)
		elif hero.health.is_alive() and hero.team == _team:
			draw_circle(_to_map(hero.global_position), 4.0, hero.get_color())


## Герой — стрелка, которая показывает, куда он смотрит.
func _draw_hero(hero: Player) -> void:
	if not hero.health.is_alive():
		return
	var forward: Vector3 = -hero.get_camera().global_basis.z
	var ahead: Vector2 = Vector2(forward.x, forward.z).normalized() * (-1.0 if _team == Team.RED else 1.0)
	var side := ahead.orthogonal()
	var point: Vector2 = _to_map(hero.global_position)
	draw_colored_polygon(PackedVector2Array([point + ahead * 9.0, point - ahead * 5.0 + side * 5.0, point - ahead * 5.0 - side * 5.0]), Color.WHITE)


func _to_map(point: Vector3) -> Vector2:
	var part: Vector2 = (Vector2(point.x, point.z) - area.position) / area.size
	if _team == Team.RED:
		part = Vector2.ONE - part
	return part.clamp(Vector2(0.03, 0.03), Vector2(0.97, 0.97)) * size
