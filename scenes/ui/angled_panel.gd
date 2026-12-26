@tool
class_name AngledPanel
extends Control
## Подложка для надписей на экране боя: ровная чёрная пластина, край к
## середине экрана срезан под тем же углом, что и буквы логотипа.
## Рисуется кодом, размер берёт от своего узла.

## Цвет полоски сбоку. Белый — всё спокойно, полоски нет.
@export var accent := Color.WHITE:
	set(value):
		if value != accent:
			accent = value
			queue_redraw()
@export var back := Color(0.035, 0.035, 0.04, 0.62)
## Самый большой срез, в точках экрана.
@export var cut: float = 26.0
## Пластина у правого края: срез слева, полоска справа.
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
	var lean: float = minf(h * BrandLogo.SLANT, cut)
	var shape := PackedVector2Array([Vector2(0, 0), Vector2(w, 0), Vector2(w - lean, h), Vector2(0, h)])
	if is_right:
		shape = PackedVector2Array([Vector2(lean, 0), Vector2(w, 0), Vector2(w, h), Vector2(0, h)])
	QuickDraw.fill(self, shape, Color(back, minf(back.a * _get_plate() / 0.55, 1.0)))
	if accent != Color.WHITE:
		var side: float = w - 1.5 if is_right else 1.5
		draw_line(Vector2(side, 0.0), Vector2(side, h), accent, 3.0)
