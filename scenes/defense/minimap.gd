extends Control
## Мини-карта: база, башни, мобы и герой. Рисуется простыми фигурами.

## Какой кусок мира показываем: x и z.
@export var area := Rect2(-37, -50, 74, 92)

const ENEMY := Color(1.0, 0.3, 0.25)
const FLYER := Color(1.0, 0.6, 0.2)
const TURRET := Color(0.4, 0.9, 1.0)
const CORE := Color(0.4, 1.0, 0.6)
## Столько секунд мигает постройка, которую бьют.
const ALERT_TIME: float = 1.2

var _redraw_time: float = 0.0
## Здоровье и тревога по номеру постройки: саму башню могут разрушить,
## и ссылка на неё станет негодной.
var _health: Dictionary[int, int] = {}
var _alerts: Dictionary[int, float] = {}

@onready var _hero: Player = Player.find_local(get_tree())


func _process(delta: float) -> void:
	for id: int in _alerts.keys():
		_alerts[id] -= delta
		if _alerts[id] <= 0.0:
			_alerts.erase(id)
	_redraw_time -= delta
	if _redraw_time <= 0.0:
		# Десяти раз в секунду для карты хватает.
		_redraw_time = 0.1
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
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.04, 0.07, 0.11, 0.62))
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.6, 0.8, 1.0, 0.35), false, 1.5)
	for pad: TowerPad in get_tree().get_nodes_in_group("tower_pads"):
		draw_arc(_to_map(pad.global_position), 3.0, 0.0, TAU, 12, Color(1, 1, 1, 0.3), 1.0)
	for structure: Structure in _get_structures():
		var is_core: bool = structure.is_in_group("core")
		var point: Vector2 = _to_map(structure.global_position)
		draw_circle(point, 6.0 if is_core else 4.0, CORE if is_core else TURRET)
		if fmod(_alerts.get(structure.get_instance_id(), 0.0), 0.4) > 0.2:
			draw_arc(point, 9.0, 0.0, TAU, 16, Color.RED, 2.0)
	for robot: Robot in get_tree().get_nodes_in_group("enemies"):
		if robot.health.is_alive():
			draw_circle(_to_map(robot.global_position), clampf(robot.bounty / 18.0, 2.0, 6.0), FLYER if robot.is_flying else ENEMY)
	_draw_hero()


## Герой — стрелка, которая показывает, куда он смотрит.
func _draw_hero() -> void:
	if not _hero.health.is_alive():
		return
	var forward: Vector3 = -_hero.get_camera().global_basis.z
	var ahead := Vector2(forward.x, forward.z).normalized()
	var side := ahead.orthogonal()
	var point: Vector2 = _to_map(_hero.global_position)
	draw_colored_polygon(PackedVector2Array([point + ahead * 9.0, point - ahead * 5.0 + side * 5.0, point - ahead * 5.0 - side * 5.0]), Color.WHITE)


func _to_map(point: Vector3) -> Vector2:
	var part: Vector2 = (Vector2(point.x, point.z) - area.position) / area.size
	return part.clamp(Vector2(0.03, 0.03), Vector2(0.97, 0.97)) * size
