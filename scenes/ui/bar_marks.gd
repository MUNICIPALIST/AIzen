@tool
extends Control
## Мелочи полоски здоровья: деления и крестик рядом с числом.
## Лежит внутри ProgressBar и рисует поверх него.

## Сколько здоровья в одном делении.
@export var step: float = 1.0
@export var has_cross: bool = true

@onready var _bar: ProgressBar = get_parent()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.changed.connect(queue_redraw)
	_bar.value_changed.connect(func(_value: float) -> void: queue_redraw())


func _draw() -> void:
	# Слишком частые деления слились бы в серую полосу.
	var each: float = step
	while _bar.max_value / each > 25.0:
		each *= 5.0
	var count: int = floori(_bar.max_value / each)
	for i in range(1, count):
		var x: float = size.x * i * each / _bar.max_value
		draw_line(Vector2(x, 0.0), Vector2(x, size.y), Color(0.028, 0.028, 0.028, 0.75), 1.5)
	if has_cross:
		var color := Color(1.0, 0.35, 0.3) if _bar.value <= _bar.max_value * 0.3 else Color(1.0, 1.0, 1.0)
		var center := Vector2(size.x - 9.0, -17.0)
		draw_rect(Rect2(center - Vector2(8, 2.5), Vector2(16, 5)), color)
		draw_rect(Rect2(center - Vector2(2.5, 8), Vector2(5, 16)), color)
