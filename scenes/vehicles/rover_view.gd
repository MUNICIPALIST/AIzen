class_name RoverView
extends Control
## Приборы машины справа внизу, на месте оружия: броня, форсаж, нагрев пулемёта и скорость.

const SIZE := Vector2(330, 99)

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
	var rows: Array[Array] = _rover.get_rows()
	# Без тяжёлого оружия строк три, и панель ниже.
	var top: float = SIZE.y - 15.0 - rows.size() * 21.0
	draw_rect(Rect2(0.0, top, SIZE.x, SIZE.y - top), Color(0.049, 0.049, 0.049, 0.72))
	for i in rows.size():
		var y: float = top + 9.0 + i * 21.0
		draw_string(_font, Vector2(12, y + 13), tr(rows[i][0]), HORIZONTAL_ALIGNMENT_LEFT, 68, 14, Color(0.734, 0.734, 0.734))
		draw_rect(Rect2(82, y + 2, 156, 11), Color(1, 1, 1, 0.12))
		draw_rect(Rect2(82, y + 2, 156 * clampf(rows[i][1], 0.0, 1.0), 11), rows[i][2])
	draw_string(_font, Vector2(246, 56), "%d" % roundi(_rover.get_speed() * 3.6), HORIZONTAL_ALIGNMENT_CENTER, 80, 32, Color.WHITE)
	draw_string(_font, Vector2(246, 74), tr("км/ч"), HORIZONTAL_ALIGNMENT_CENTER, 80, 13, Color(0.664, 0.664, 0.664))
	_draw_mark()


## Круг там, куда попадёт снаряд или бомба.
func _draw_mark() -> void:
	var point: Vector3 = _rover.get_mark()
	var camera: Camera3D = get_viewport().get_camera_3d()
	if not point.is_finite() or camera == null or camera.is_position_behind(point):
		return
	var place: Vector2 = get_global_transform().affine_inverse() * camera.unproject_position(point)
	QuickDraw.ring(self, place, 13.0, Color(1.0, 0.75, 0.3, 0.9))
	QuickDraw.dot(self, place, 2.0, Color(1.0, 0.75, 0.3, 0.9))
