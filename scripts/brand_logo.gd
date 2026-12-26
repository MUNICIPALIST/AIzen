@tool
class_name BrandLogo
extends Control
## Логотип AIZEN, нарисованный кодом: чёткий в любом размере и умеет
## собираться по частям. Те же фигуры лежат в assets/brand/wordmark.svg.

## Размер рисунка, в котором записаны точки букв.
const SOURCE := Vector2(916, 200)
## На столько срезы букв уходят вбок на каждую единицу высоты.
const SLANT: float = 0.42
## Каждая часть: точки, сдвиг буквы и откуда она прилетает.
const PARTS: Array[Array] = [
	[[0, 200, 84, 0, 134, 0, 50, 200], 0, Vector2(-SLANT, 1.0) * 190.0],
	[[141, 16.7, 218, 200, 166, 200, 115, 78.6], 0, Vector2(-SLANT, -1.0) * 190.0],
	[[0, 0, 50, 0, 50, 200, 0, 200], 252, Vector2(-70, 0)],
	[[19, 0, 176, 0, 176, 40, 72, 154, 176, 154, 157, 200, 0, 200, 0, 160, 104, 46, 0, 46], 336, Vector2(-70, 0)],
	[[0, 0, 150, 0, 131, 46, 50, 46, 50, 78, 122, 78, 104, 121, 50, 121, 50, 154, 150, 154, 131, 200, 0, 200], 546, Vector2(-70, 0)],
	[[0, 200, 0, 0, 52, 0, 136, 122, 136, 0, 186, 0, 186, 200, 134, 200, 50, 78, 50, 200], 730, Vector2(-70, 0)],
]

## Насколько логотип собран: 0 — пусто, 1 — готов.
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


## Рисует целиком внутри своего размера, прижимая к левому краю по середине.
func _draw() -> void:
	var zoom: float = minf(size.x / SOURCE.x, size.y / SOURCE.y)
	var start := Vector2(0.0, (size.y - SOURCE.y * zoom) * 0.5)
	for i in PARTS.size():
		# Сначала сходятся половины A, потом по очереди выезжают буквы.
		var from: float = 0.0 if i < 2 else 0.28 + (i - 2) * 0.12
		var part: float = clampf((progress - from) / 0.36, 0.0, 1.0)
		if part <= 0.0:
			continue
		part = 1.0 - pow(1.0 - part, 4.0)
		var shift: Vector2 = Vector2(PARTS[i][1], 0.0) + PARTS[i][2] * (1.0 - part)
		var shape := PackedVector2Array()
		for k in range(0, PARTS[i][0].size(), 2):
			shape.append(start + (Vector2(PARTS[i][0][k], PARTS[i][0][k + 1]) + shift) * zoom)
		var tint := Color(color, color.a * part)
		draw_colored_polygon(shape, tint)
		if part >= 1.0:
			# Тонкая сглаженная кромка: без неё наклонные края рубленые.
			shape.append(shape[0])
			draw_polyline(shape, tint, 0.6, true)
