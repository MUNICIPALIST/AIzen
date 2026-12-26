@tool
class_name BrandMark
extends Control
## Знак игры: шпиль в виде буквы G, разорванный когтями. Нарисован кодом, поэтому
## чёткий в любом размере. Те же куски лежат в assets/brand/icon.svg.

## Прямоугольник, в котором записаны точки кусков.
const SOURCE := Rect2(8, -30, 184, 236)
## Куда ведут раны: вдоль левого ската, снизу вверх.
const STRIKE := Vector2(0.67, -0.743)
## Знак ниже этого (в точках экрана) рисуется с одной широкой раной: три слились бы.
const SMALL_HEIGHT: float = 48.0
const BIG: Array[Array] = [
	[119.4, -8.5, 55.7, 54.6, 13.1, 106.2, 8, 72, 100, -30],
	[147.6, 22.7, 117.2, 51.7, 100, 32.7, 52.5, 85.4, 57.2, 117.3, 21.3, 160.9, 14.2, 113.7, 64.6, 62.6, 120.6, -7.1],
	[172.7, 50.6, 144.4, 81.9, 125.5, 60.9, 151.6, 27.2],
	[64.2, 164, 133.5, 164, 99.9, 206, 28, 206, 22.8, 171.3, 59.7, 133.9],
	[185.5, 115.4, 136.5, 160.3, 136.3, 160.4, 139.5, 139, 100, 139, 133.3, 102, 145.1, 102, 187.5, 102],
	[172, 206, 108.5, 206, 146.1, 169, 185.5, 115.9],
]
const SMALL: Array[Array] = [
	[144.3, 19.1, 111.6, 47.1, 100, 34.2, 53.5, 85.7, 56.2, 103.4, 19.7, 150.6, 8, 72, 100, -30],
	[163.3, 40.2, 134.3, 72.3, 121.9, 58.5, 147.1, 22.2],
	[181.9, 139.8, 172, 206, 28, 206, 22, 166.1, 60.1, 129.9, 65.1, 163, 134.9, 163, 138.4, 139.8, 100, 139.8, 134.1, 102, 187.5, 102],
]

## Насколько знак собран: 0 — пусто, 1 — готов.
@export_range(0.0, 1.0) var progress: float = 1.0:
	set(value):
		progress = value
		queue_redraw()
@export var color := Color.WHITE:
	set(value):
		color = value
		queue_redraw()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


## Рисует целиком внутри своего размера, по середине.
func _draw() -> void:
	var zoom: float = minf(size.x / SOURCE.size.x, size.y / SOURCE.size.y)
	var start: Vector2 = (size - SOURCE.size * zoom) * 0.5 - SOURCE.position * zoom
	var on_screen: float = SOURCE.size.y * zoom * get_viewport_transform().get_scale().y
	var parts: Array[Array] = SMALL if on_screen < SMALL_HEIGHT else BIG
	for i in parts.size():
		# Куски съезжаются вдоль ран: один сверху, другой снизу.
		var from: float = 0.5 * i / (parts.size() - 1)
		var part: float = clampf((progress - from) / 0.5, 0.0, 1.0)
		if part <= 0.0:
			continue
		part = 1.0 - pow(1.0 - part, 4.0)
		var shift: Vector2 = STRIKE * (110.0 if i % 2 == 0 else -110.0) * (1.0 - part)
		var shape := PackedVector2Array()
		for k in range(0, parts[i].size(), 2):
			shape.append(start + (Vector2(parts[i][k], parts[i][k + 1]) + shift) * zoom)
		var tint := Color(color, color.a * part)
		draw_colored_polygon(shape, tint)
		if part >= 1.0:
			# Тонкая сглаженная кромка: без неё наклонные края рубленые.
			shape.append(shape[0])
			draw_polyline(shape, tint, 0.6, true)
