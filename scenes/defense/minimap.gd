class_name Minimap
extends TacticalMap
## Маленькая карта в углу. У героя она крупная и крутится вместе с камерой:
## вверху всегда то, что впереди. У командира видна вся карта целиком.
## Большую карту открывает M (BigMap).

## Сколько метров от героя до края карты.
const RANGE: float = 42.0


func _aim_map() -> void:
	frame = Rect2(Vector2.ZERO, size)
	var camera: Camera3D = get_viewport().get_camera_3d()
	var hero: Player = Player.find_local(get_tree())
	if camera == null or hero == null or _is_commanding():
		center = area.get_center()
		zoom = size.x / area.size.x
		turn = Team.get_turn(_team)
		icon_size = 0.75
		return
	icon_size = 1.0
	zoom = size.x * 0.5 / RANGE
	# Вселились в бойца или сели за башню — карта идёт за камерой.
	var point: Vector3 = hero.global_position if hero.is_controlled() else camera.global_position
	center = Vector2(point.x, point.z)
	var ahead := Vector2(-camera.global_basis.z.x, -camera.global_basis.z.z)
	if ahead.length() > 0.05:
		turn = -PI * 0.5 - ahead.angle()


func _is_commanding() -> bool:
	var commander: Commander = get_tree().get_first_node_in_group("commander")
	return commander != null and commander.mode == Commander.Mode.COMMAND


func _draw() -> void:
	_draw_ground(clampf(HudLayout.plate * 1.6, 0.35, 1.0))
	_draw_things()
	_draw_north()
	draw_rect(frame, Color(1.0, 1.0, 1.0, 0.45), false, 1.5)
	draw_string(get_theme_default_font(), Vector2(size.x - 17, size.y - 7), "M", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1, 1, 1, 0.65))


## Враг дальше края карты: точка на краю в его стороне.
func _draw_beyond(place: Vector2, color: Color) -> void:
	var way: Vector2 = place - frame.get_center()
	var limit: float = frame.size.x * 0.5 - 4.0
	place = frame.get_center() + way * limit / maxf(absf(way.x), absf(way.y))
	QuickDraw.dot(self, place, 3.4, EDGE)
	QuickDraw.dot(self, place, 2.4, Color(color, 0.8))


## Где север: засечка на краю.
func _draw_north() -> void:
	var way: Vector2 = Vector2.UP.rotated(turn)
	var place: Vector2 = frame.get_center() + way * (frame.size.x * 0.5 - 5.0) / maxf(absf(way.x), absf(way.y))
	_draw_arrow(place, way, 3.5, Color(1, 1, 1, 0.85))
