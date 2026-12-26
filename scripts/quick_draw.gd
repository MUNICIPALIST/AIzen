class_name QuickDraw
extends RefCounted
## Быстрые фигуры для того, что перерисовывается каждый кадр.
## draw_circle, draw_arc и draw_colored_polygon каждый раз заводят на видеокарте
## новый кусок памяти: на мини-карте с 32 врагами это стоило 30 мс на кадр.
## Треугольники и готовые картинки Godot складывает в одну пачку почти даром.

const SIZE: int = 64
## Толщина кольца в картинке относительно радиуса.
const RING: float = 0.2

static var _dot: ImageTexture
static var _ring: ImageTexture


## Выпуклая фигура или стрелка с вырезом: первая точка видит все остальные.
static func fill(item: CanvasItem, points: PackedVector2Array, color: Color) -> void:
	var colors := PackedColorArray([color, color, color])
	for i in range(1, points.size() - 1):
		item.draw_primitive(PackedVector2Array([points[0], points[i], points[i + 1]]), colors, PackedVector2Array())


static func dot(item: CanvasItem, place: Vector2, radius: float, color: Color) -> void:
	if _dot == null:
		_dot = _paint(func(far: float) -> float: return 1.0 - far)
	# Край картинки размыт, поэтому она чуть шире круга.
	var reach: float = radius * SIZE / (SIZE - 4.0)
	item.draw_texture_rect(_dot, Rect2(place - Vector2.ONE * reach, Vector2.ONE * reach * 2.0), false, color)


static func ring(item: CanvasItem, place: Vector2, radius: float, color: Color) -> void:
	if _ring == null:
		_ring = _paint(func(far: float) -> float: return minf(1.0 - far, far - (1.0 - RING)))
	var reach: float = radius * (1.0 + RING * 0.5) * SIZE / (SIZE - 4.0)
	item.draw_texture_rect(_ring, Rect2(place - Vector2.ONE * reach, Vector2.ONE * reach * 2.0), false, color)


static func _paint(depth: Callable) -> ImageTexture:
	var image := Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	var reach: float = SIZE * 0.5 - 2.0
	for y in SIZE:
		for x in SIZE:
			var far: float = Vector2(x + 0.5 - SIZE * 0.5, y + 0.5 - SIZE * 0.5).length() / reach
			image.set_pixel(x, y, Color(1, 1, 1, clampf(depth.call(far) * reach + 0.5, 0.0, 1.0)))
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


## Дуга. По краям прозрачные полоски, чтобы не было зубцов.
static func arc(item: CanvasItem, center: Vector2, radius: float, from: float, to: float, steps: int, color: Color, width: float) -> void:
	var clear := Color(color, 0.0)
	var inner: float = radius - width * 0.5
	var outer: float = radius + width * 0.5
	var bands: Array[Array] = [[inner - 1.0, inner, clear, color], [inner, outer, color, color], [outer, outer + 1.0, color, clear]]
	var way: Vector2 = Vector2.from_angle(from)
	for i in range(1, steps + 1):
		var next: Vector2 = Vector2.from_angle(lerpf(from, to, float(i) / steps))
		for band: Array in bands:
			item.draw_primitive(
				PackedVector2Array([center + way * band[0], center + way * band[1], center + next * band[1], center + next * band[0]]),
				PackedColorArray([band[2], band[3], band[3], band[2]]), PackedVector2Array())
		way = next
