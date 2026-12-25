class_name TacticalMap
extends Control
## Карта боя сверху. Общая часть маленькой карты в углу (Minimap) и большой
## на клавише M (BigMap): план местности и значки поверх него.
## План нарисован заранее программой deploy/bake_map.gd.

const BASES_AREA := Rect2(-58, -58, 116, 116)
const ENEMY := Color(1.0, 0.27, 0.22)
const FLYER := Color(1.0, 0.62, 0.15)
const OWN := Color(0.35, 0.85, 1.0)
const CORE := Color(0.4, 1.0, 0.6)
const ROVER := Color(1.0, 0.7, 0.25)
const EDGE := Color(0.02, 0.04, 0.06, 0.9)
## Моб с такой наградой уже великан: у него большой значок.
const GIANT_BOUNTY: int = 60
## Столько секунд мигает постройка, которую бьют.
const ALERT_TIME: float = 1.2

## Какой кусок мира нарисован на плане: x и z.
var area: Rect2 = BASES_AREA
## Что в середине карты, сколько точек экрана в метре и насколько она повёрнута.
var center: Vector2
var zoom: float = 1.0
var turn: float = 0.0
## Место карты внутри узла.
var frame: Rect2
## Во сколько раз крупнее значки.
var icon_size: float = 1.0

var _team: int = Team.BLUE
var _picture: Texture2D
var _check_time: float = 0.0
## Здоровье и тревога по номеру постройки: саму башню могут разрушить,
## и ссылка на неё станет негодной.
var _health: Dictionary[int, int] = {}
var _alerts: Dictionary[int, float] = {}


## Размер круглой карты берём из правил боя.
static func get_area(waves: DefenseWaves) -> Rect2:
	return waves.area.grow(4.0)


func _ready() -> void:
	clip_contents = true
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mouse_filter = MOUSE_FILTER_IGNORE
	var waves: Node = get_tree().get_first_node_in_group("wave_manager")
	if Network.is_round() and waves is DefenseWaves:
		area = get_area(waves)
	_picture = load("res://assets/map/%s.png" % Network.get_kind())


func _process(delta: float) -> void:
	for id: int in _alerts.keys():
		_alerts[id] -= delta
		if _alerts[id] <= 0.0:
			_alerts.erase(id)
	_check_time -= delta
	if _check_time <= 0.0:
		_check_time = 0.1
		_team = Team.get_local(get_tree())
		_check_damage()
	if is_visible_in_tree():
		_aim_map()
		queue_redraw()


## Наследник решает, где лежит карта и на что смотрит.
func _aim_map() -> void:
	pass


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


func to_map(point: Vector3) -> Vector2:
	return (Vector2(point.x, point.z) - center).rotated(turn) * zoom + frame.get_center()


## Куда смотрит предмет на карте.
func _get_way(forward: Vector3) -> Vector2:
	var way: Vector2 = Vector2(forward.x, forward.z).rotated(turn)
	return way.normalized() if way.length() > 0.01 else Vector2.UP


func _is_seen(point: Vector2, margin: float = 0.0) -> bool:
	return frame.grow(margin).has_point(point)


func _draw_ground(alpha: float) -> void:
	draw_rect(frame, Color(0.04, 0.06, 0.08, alpha))
	draw_set_transform(frame.get_center(), turn, Vector2.ONE * zoom)
	draw_texture_rect(_picture, Rect2(area.position - center, area.size), false, Color(1, 1, 1, alpha))
	draw_set_transform(Vector2.ZERO)


func _draw_things() -> void:
	_draw_portals()
	for structure: Structure in _get_structures():
		_draw_structure(structure)
	for post: Outpost in get_tree().get_nodes_in_group("outposts"):
		_draw_post(post)
	for rover: Rover in get_tree().get_nodes_in_group("rovers"):
		if rover.driver == 0 and not rover.is_broken:
			_draw_box(to_map(rover.global_position), 4.0 * icon_size, ROVER)
	_draw_missions()
	for robot: Robot in get_tree().get_nodes_in_group("enemies"):
		if robot.health.is_alive() and not robot.is_cloaked:
			_draw_robot(robot)
	for hero: Player in get_tree().get_nodes_in_group("player"):
		if hero.health.is_alive() and (hero.is_local or hero.team == _team):
			_draw_hero(hero)


## Открытые порталы пульсируют: оттуда придёт волна.
func _draw_portals() -> void:
	var beat: float = fmod(Time.get_ticks_msec() * 0.001, 1.0)
	for portal: EnemyPortal in get_tree().get_nodes_in_group("enemy_portals"):
		var place: Vector2 = to_map(portal.global_position)
		if not portal.is_open:
			draw_arc(place, 5.0 * icon_size, 0.0, TAU, 20, Color(1, 1, 1, 0.35), 1.5, true)
			continue
		draw_circle(place, 5.0 * icon_size, Color(ENEMY, 0.45))
		draw_arc(place, 6.0 * icon_size, 0.0, TAU, 24, ENEMY, 2.0, true)
		draw_arc(place, (6.0 + beat * 10.0) * icon_size, 0.0, TAU, 24, Color(ENEMY, 1.0 - beat), 1.5, true)


## На четырёх базах у каждой команды свой цвет, иначе — свои и чужие.
func get_team_color(team: int, foe: Color, own: Color) -> Color:
	if Network.is_four:
		return Team.COLORS[team]
	return own if team == _team else foe


## Точка: кружок цвета хозяина с буквой.
func _draw_post(post: Outpost) -> void:
	var place: Vector2 = to_map(post.global_position)
	var reach: float = 8.0 * icon_size
	draw_circle(place, reach + 2.0, EDGE)
	draw_circle(place, reach, Color(post.get_color(), 0.75))
	if post.progress > 0.0 and post.taker >= 0:
		draw_arc(place, reach + 3.0, -PI * 0.5, -PI * 0.5 + TAU * post.progress, 24, Team.COLORS[post.taker], 3.0, true)
	var font: Font = get_theme_default_font()
	draw_string(font, place + Vector2(-font.get_string_size(post.letter, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x * 0.5, 4.5), post.letter, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, EDGE)


func _draw_structure(structure: Structure) -> void:
	var place: Vector2 = to_map(structure.global_position)
	var color: Color = get_team_color(structure.team, ENEMY, OWN)
	var reach: float = 5.0 * icon_size
	if structure.is_in_group("core"):
		reach = 8.0 * icon_size
		_draw_shape(place, reach, 6, 0.0, get_team_color(structure.team, ENEMY, CORE))
	else:
		_draw_shape(place, reach, 4, PI * 0.25, color)
		draw_circle(place, reach * 0.35, EDGE)
	if fmod(_alerts.get(structure.get_instance_id(), 0.0), 0.4) > 0.2:
		draw_arc(place, reach + 5.0, 0.0, TAU, 20, Color.RED, 2.5, true)


## Наземный враг — стрелка туда, куда он идёт, летающий — ромб,
## великан — крупный значок с кольцом.
func _draw_robot(robot: Robot) -> void:
	var place: Vector2 = to_map(robot.global_position)
	var color: Color = get_team_color(robot.team, FLYER if robot.is_flying else ENEMY, OWN)
	if not _is_seen(place, 4.0):
		_draw_beyond(place, color)
		return
	var is_giant: bool = robot.bounty >= GIANT_BOUNTY
	var reach: float = (7.5 if is_giant else 4.2) * icon_size
	if robot.is_flying:
		_draw_shape(place, reach, 4, 0.0, color)
	else:
		_draw_arrow(place, _get_way(-robot.get_node("Visual").global_basis.z), reach, color)
	if is_giant:
		draw_arc(place, reach * 1.45, 0.0, TAU, 24, color, 2.0, true)


## Враг за краем карты. Большой карте это не нужно.
func _draw_beyond(_place: Vector2, _color: Color) -> void:
	pass


func _draw_missions() -> void:
	for mission: Mission in get_tree().get_nodes_in_group("missions"):
		if mission.is_active():
			var reach: float = (6.5 + sin(Time.get_ticks_msec() * 0.008) * 1.2) * icon_size
			var place: Vector2 = to_map(mission.get_goal_point()).clamp(frame.position + Vector2.ONE * 8.0, frame.end - Vector2.ONE * 8.0)
			_draw_shape(place, reach, 4, 0.0, Mission.DANGER if mission.state == Mission.State.FIGHT else Mission.COLOR)


func _draw_hero(hero: Player) -> void:
	var place: Vector2 = to_map(hero.global_position)
	if hero.is_local:
		var way: Vector2 = _get_way(-hero.get_camera().global_basis.z)
		# Светлый клин показывает, что герой сейчас видит.
		var side: float = 34.0 * icon_size
		draw_colored_polygon(PackedVector2Array([place, place + way.rotated(-0.6) * side, place + way * side * 1.12, place + way.rotated(0.6) * side]), Color(1, 1, 1, 0.13))
		_draw_arrow(place, way, 7.5 * icon_size, Color.WHITE)
	else:
		place = place.clamp(frame.position + Vector2.ONE * 6.0, frame.end - Vector2.ONE * 6.0)
		_draw_arrow(place, _get_way(Vector3.FORWARD.rotated(Vector3.UP, hero.get_body_yaw())), 6.0 * icon_size, hero.get_color())


# --- Фигуры с тёмной каймой: их видно и на снегу, и на крышах ---

func _draw_arrow(place: Vector2, way: Vector2, reach: float, color: Color) -> void:
	var side: Vector2 = way.orthogonal()
	for layer in 2:
		var part: float = reach + (1.8 if layer == 0 else 0.0)
		draw_colored_polygon(PackedVector2Array([place + way * part * 1.25, place - way * part + side * part * 0.9, place - way * part * 0.45, place - way * part - side * part * 0.9]), EDGE if layer == 0 else color)


func _draw_shape(place: Vector2, reach: float, corners: int, start: float, color: Color) -> void:
	for layer in 2:
		var points := PackedVector2Array()
		for i in corners:
			points.append(place + Vector2.UP.rotated(start + TAU * i / corners) * (reach + (1.8 if layer == 0 else 0.0)))
		draw_colored_polygon(points, EDGE if layer == 0 else color)


func _draw_box(place: Vector2, half: float, color: Color) -> void:
	draw_rect(Rect2(place - Vector2.ONE * (half + 1.5), Vector2.ONE * (half + 1.5) * 2.0), EDGE)
	draw_rect(Rect2(place - Vector2.ONE * half, Vector2.ONE * half * 2.0), color)
