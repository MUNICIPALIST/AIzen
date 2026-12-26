@tool
class_name BrandLogo
extends Control
## Логотип GRIMSPIRE, нарисованный кодом: чёткий в любом размере и умеет
## собираться по частям. Те же фигуры лежат в assets/brand/wordmark.svg.

## Размер рисунка, в котором записаны точки букв.
const SOURCE := Vector2(1500, 200)
## На столько срезы букв уходят вбок на каждую единицу высоты.
const SLANT: float = 0.42
## Каждая часть: точки, сдвиг буквы и откуда она прилетает.
const PARTS: Array[Array] = [
	[[0, 0, 154, 0, 135, 46, 50, 46, 50, 154, 108, 154, 108, 121, 78, 121, 96, 78, 158, 78, 158, 200, 0, 200], 0, Vector2(-SLANT, 1.0) * 150.0],
	[[0, 0, 156, 0, 156, 124, 130, 124, 162, 200, 108, 200, 76, 124, 70, 124, 88, 80, 106, 80, 106, 46, 50, 46, 50, 200, 0, 200], 188, Vector2(SLANT, -1.0) * 150.0],
	[[0, 0, 50, 0, 50, 200, 0, 200], 380, Vector2(-SLANT, 1.0) * 150.0],
	[[0, 0, 54, 0, 107, 92, 160, 0, 214, 0, 214, 200, 164, 200, 164, 92, 120, 166, 94, 166, 50, 92, 50, 200, 0, 200], 460, Vector2(SLANT, -1.0) * 150.0],
	[[0, 0, 158, 0, 139, 46, 50, 46, 50, 77, 158, 77, 158, 200, 0, 200, 19, 154, 108, 154, 108, 123, 0, 123], 704, Vector2(-SLANT, 1.0) * 150.0],
	[[0, 0, 156, 0, 156, 124, 70, 124, 88, 80, 106, 80, 106, 46, 50, 46, 50, 200, 0, 200], 892, Vector2(SLANT, -1.0) * 150.0],
	[[0, 0, 50, 0, 50, 200, 0, 200], 1078, Vector2(-SLANT, 1.0) * 150.0],
	[[0, 0, 156, 0, 156, 124, 130, 124, 162, 200, 108, 200, 76, 124, 70, 124, 88, 80, 106, 80, 106, 46, 50, 46, 50, 200, 0, 200], 1158, Vector2(SLANT, -1.0) * 150.0],
	[[0, 0, 150, 0, 131, 46, 50, 46, 50, 78, 122, 78, 104, 121, 50, 121, 50, 154, 150, 154, 131, 200, 0, 200], 1350, Vector2(-SLANT, 1.0) * 150.0],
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
		# Буквы по очереди встают на место: одна снизу, другая сверху.
		var from: float = 0.64 * i / (PARTS.size() - 1)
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
