@tool
class_name AngledPanel
extends Control
## Подложка для надписей на экране боя: тёмная пластина со срезанным углом
## и цветной полоской сбоку. Рисуется кодом, размер берёт от своего узла.

@export var accent := Color(0.33, 0.8, 1.0):
	set(value):
		accent = value
		queue_redraw()
@export var back := Color(0.03, 0.05, 0.08, 0.62)
@export var cut: float = 14.0
## Полоска справа, а не слева: для панелей у правого края.
@export var is_right: bool = false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	show_behind_parent = true
	resized.connect(queue_redraw)
	add_to_group("hud_plate")


## Насколько тёмные подложки выбрал игрок.
func _get_plate() -> float:
	return 0.55 if Engine.is_editor_hint() else HudLayout.plate


func _draw() -> void:
	var w: float = size.x
	var h: float = size.y
	var shape := PackedVector2Array([Vector2(0, 0), Vector2(w - cut, 0), Vector2(w, cut), Vector2(w, h), Vector2(cut, h), Vector2(0, h - cut)])
	if is_right:
		shape = PackedVector2Array([Vector2(cut, 0), Vector2(w, 0), Vector2(w, h - cut), Vector2(w - cut, h), Vector2(0, h), Vector2(0, cut)])
	# К дальнему краю пластина растворяется.
	var colors := PackedColorArray()
	for point: Vector2 in shape:
		var part: float = point.x / w if not is_right else 1.0 - point.x / w
		colors.append(Color(back, minf(back.a * _get_plate() / 0.55, 1.0) * lerpf(1.0, 0.45, part)))
	draw_polygon(shape, colors)
	var edge := shape.duplicate()
	edge.append(shape[0])
	draw_polyline(edge, Color(accent, 0.28 * minf(_get_plate() * 2.0, 1.0)), 1.0, true)
	var side: float = w - 1.5 if is_right else 1.5
	draw_line(Vector2(side, 0.0), Vector2(side, h - cut), accent, 3.0)
