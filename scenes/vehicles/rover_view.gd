class_name RoverView
extends Control
## Приборы машины справа внизу, на месте оружия: броня, форсаж, нагрев пулемёта и скорость.

const SIZE := Vector2(330, 78)
const ROWS: Array[String] = ["Броня", "Форсаж", "Нагрев"]

var _rover: Rover
var _font: Font = ThemeDB.fallback_font


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	offset_left = -SIZE.x - 14.0
	offset_right = -14.0
	offset_top = -SIZE.y - 14.0
	offset_bottom = -14.0
	hide()


func show_rover(rover: Rover) -> void:
	_rover = rover
	visible = rover != null


func _process(_delta: float) -> void:
	if visible:
		queue_redraw()


func _draw() -> void:
	if not is_instance_valid(_rover):
		return
	draw_rect(Rect2(Vector2.ZERO, SIZE), Color(0.04, 0.07, 0.11, 0.72))
	var parts: Array[float] = [float(_rover.armor) / Rover.ARMOR, _rover.boost, minf(_rover.heat, 1.0)]
	var colors: Array[Color] = [
		Color(0.45, 0.9, 0.55) if parts[0] > 0.35 else Color(1.0, 0.35, 0.25),
		Color(0.4, 0.75, 1.0),
		Color(1.0, 0.3, 0.2) if _rover.is_overheated else Color(1.0, 0.7, 0.25),
	]
	for i in 3:
		var y: float = 10.0 + i * 21.0
		draw_string(_font, Vector2(12, y + 13), tr(ROWS[i]), HORIZONTAL_ALIGNMENT_LEFT, 68, 14, Color(0.8, 0.88, 0.95))
		draw_rect(Rect2(82, y + 2, 156, 11), Color(1, 1, 1, 0.12))
		draw_rect(Rect2(82, y + 2, 156 * clampf(parts[i], 0.0, 1.0), 11), colors[i])
	draw_string(_font, Vector2(246, 46), "%d" % roundi(_rover.get_speed() * 3.6), HORIZONTAL_ALIGNMENT_CENTER, 80, 32, Color.WHITE)
	draw_string(_font, Vector2(246, 64), tr("км/ч"), HORIZONTAL_ALIGNMENT_CENTER, 80, 13, Color(0.7, 0.8, 0.9))
