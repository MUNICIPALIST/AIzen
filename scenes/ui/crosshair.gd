extends Control
## Рисует прицел в центре экрана.

@export var color: Color = Color(1.0, 1.0, 1.0, 0.9)
@export var gap: float = 6.0
@export var line_length: float = 8.0
@export var thickness: float = 2.0


func _draw() -> void:
	var center: Vector2 = size / 2.0
	draw_circle(center, thickness, color)
	for direction: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		var start: Vector2 = center + direction * gap
		var end: Vector2 = start + direction * line_length
		# Тёмная обводка, чтобы прицел был виден и на светлом фоне.
		draw_line(start - direction, end + direction, Color(0.0, 0.0, 0.0, 0.6), thickness + 2.0)
		draw_line(start, end, color, thickness)
