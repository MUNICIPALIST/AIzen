class_name RecoilView
extends Control
## Рисунок отдачи: куда уйдут выстрелы очереди, если не держать прицел мышью.
## Первый выстрел внизу. Чтобы попадать в одну точку, веди мышь обратно.

const PLAIN := Color(0.537, 0.537, 0.537)
const ACCENT := Color(1.0, 1.0, 1.0)

var _points: PackedVector2Array = []
var _height: float = 1.0


func show_weapon(weapon: WeaponData) -> void:
	_points = [Vector2.ZERO]
	var place := Vector2.ZERO
	for i in mini(weapon.magazine, 24) - 1:
		var push: Vector2 = weapon.get_recoil(i)
		place += Vector2(push.x, -push.y)
		_points.append(place)
	_height = maxf(-place.y, 0.1)
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.034, 0.034, 0.034, 0.72))
	var font: Font = get_theme_default_font()
	draw_string(font, Vector2(8, 17), tr("Рисунок отдачи"), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, PLAIN)
	draw_string(font, Vector2(8, size.y - 8), tr("вверх на %.1f°" % _height), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, PLAIN)
	if _points.is_empty():
		return
	# Рисунок занимает всю высоту, какой бы сильной ни была отдача.
	var widest: float = 0.1
	for point: Vector2 in _points:
		widest = maxf(widest, absf(point.x))
	var zoom: float = minf((size.y - 62.0) / _height, (size.x * 0.5 - 14.0) / widest)
	var start := Vector2(size.x * 0.5, size.y - 30.0)
	for i in range(1, _points.size()):
		draw_line(start + _points[i - 1] * zoom, start + _points[i] * zoom, Color(PLAIN, 0.4), 1.0, true)
	for i in _points.size():
		draw_circle(start + _points[i] * zoom, 3.0, ACCENT if i > 0 else Color.WHITE)
