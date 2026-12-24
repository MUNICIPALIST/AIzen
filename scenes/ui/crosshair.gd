extends Control
## Рисует прицел в центре экрана.

@export var color: Color = Color(1.0, 1.0, 1.0, 0.9)
@export var gap: float = 6.0
@export var line_length: float = 8.0
@export var thickness: float = 2.0

const HIT_TIME: float = 0.22

var _hit_left: float = 0.0
var _hit_color: Color


## Крестик поверх прицела: белый — попал, красный — уничтожил.
func show_hit(is_kill: bool) -> void:
	# Отметку «уничтожил» обычное попадание не перебивает.
	if _hit_left > 0.0 and _hit_color == Color.RED and not is_kill:
		return
	_hit_left = HIT_TIME * (1.6 if is_kill else 1.0)
	_hit_color = Color.RED if is_kill else Color.WHITE


func _process(delta: float) -> void:
	if _hit_left > 0.0:
		_hit_left -= delta
		queue_redraw()


func _draw() -> void:
	var center: Vector2 = size / 2.0
	draw_circle(center, thickness, color)
	for direction: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		var start: Vector2 = center + direction * gap
		var end: Vector2 = start + direction * line_length
		# Тёмная обводка, чтобы прицел был виден и на светлом фоне.
		draw_line(start - direction, end + direction, Color(0.0, 0.0, 0.0, 0.6), thickness + 2.0)
		draw_line(start, end, color, thickness)
	if _hit_left > 0.0:
		var fade: float = clampf(_hit_left / HIT_TIME, 0.0, 1.0)
		var shift: float = 9.0 + 6.0 * (1.0 - fade) + (4.0 if _hit_color == Color.RED else 0.0)
		for corner: Vector2 in [Vector2(1, 1), Vector2(1, -1), Vector2(-1, 1), Vector2(-1, -1)]:
			var from: Vector2 = center + corner * shift
			draw_line(from, from + corner * 8.0, Color(0, 0, 0, 0.5 * fade), thickness + 3.0)
			draw_line(from, from + corner * 8.0, Color(_hit_color, fade), thickness + 0.5)
