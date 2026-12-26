class_name BridgeView
extends Control
## Экран командного мостика: прицел, захваченные цели, перегрев и приказы.

const BLUE := Color(1.0, 1.0, 1.0)
const ORANGE := Color(1.0, 0.62, 0.25)
const RED := Color(1.0, 0.32, 0.22)
const DIM := Color(0.692, 0.692, 0.692, 0.55)
const BOX := Vector2(104, 50)
const GAP: float = 6.0

var bridge: BaseBridge:
	set(value):
		bridge = value
		visible = value != null

var _font: Font = ThemeDB.fallback_font
var _hit: float = 0.0
var _flash: Dictionary[String, float] = {}
var _tick := AudioStreamPlayer.new()
var _deny := AudioStreamPlayer.new()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for item: Array in [[_tick, preload("res://assets/audio/ui_hover.wav"), -4.0], [_deny, preload("res://assets/audio/ui_deny.wav"), -8.0]]:
		item[0].stream = item[1]
		item[0].volume_db = item[2]
		item[0].bus = &"SFX"
		add_child(item[0])
	hide()


func show_hit() -> void:
	_hit = 1.0


func show_lock() -> void:
	_tick.pitch_scale = 0.9 + 0.06 * bridge.locks.size()
	_tick.play()


func show_order(id: String) -> void:
	_flash[id] = 1.0


func deny() -> void:
	_deny.play()


func _process(delta: float) -> void:
	if not visible:
		return
	_hit = maxf(_hit - delta * 5.0, 0.0)
	for id: String in _flash:
		_flash[id] = maxf(_flash[id] - delta * 1.5, 0.0)
	queue_redraw()


func _draw() -> void:
	if not is_instance_valid(bridge) or not bridge.get_camera().current:
		return
	_draw_sight(size * 0.5)
	_draw_targets()
	_draw_powers()


func _draw_sight(middle: Vector2) -> void:
	var color: Color = RED if bridge.is_overheated else BLUE.lerp(RED, _hit)
	QuickDraw.dot(self, middle, 1.8, color)
	QuickDraw.arc(self, middle, 26.0, 0.0, TAU, 48, Color(color, 0.55), 1.5)
	for i in 4:
		var way: Vector2 = Vector2.RIGHT.rotated(PI / 2.0 * i)
		draw_line(middle + way * 20.0, middle + way * (34.0 - _hit * 6.0), color, 2.0, true)
	# Перегрев пушек — дуга справа, перезарядка ракет — слева.
	QuickDraw.arc(self, middle, 46.0, -PI / 4.0, PI / 4.0, 24, Color(1, 1, 1, 0.14), 4.0)
	if bridge.heat > 0.01:
		QuickDraw.arc(self, middle, 46.0, PI / 4.0, PI / 4.0 - PI / 2.0 * minf(bridge.heat, 1.0), 24, RED if bridge.is_overheated else ORANGE, 4.0)
	var ready: float = 1.0 - bridge.waits.volley / float(BaseBridge.POWERS.volley[2])
	QuickDraw.arc(self, middle, 46.0, PI * 0.75, PI * 1.25, 24, Color(1, 1, 1, 0.14), 4.0)
	QuickDraw.arc(self, middle, 46.0, PI * 0.75, PI * 0.75 + PI / 2.0 * ready, 24, BLUE if ready >= 1.0 else DIM, 4.0)
	if bridge.is_locking():
		var reach: float = size.y * 0.5 * tan(deg_to_rad(BaseBridge.LOCK_ANGLE)) / tan(deg_to_rad(bridge.get_camera().fov * 0.5))
		QuickDraw.arc(self, middle, reach, 0.0, TAU, 72, Color(ORANGE, 0.45), 1.5)
		_write(middle - Vector2(0, reach + 10.0), tr("Захвачено: %d из %d") % [bridge.locks.size(), bridge.get_max_locks()], 15, ORANGE)
	if bridge.is_overheated:
		_write(middle + Vector2(0, -58), tr("ПЕРЕГРЕВ"), 15, RED)
	elif bridge.is_auto:
		_write(middle + Vector2(0, -58), tr("АВТОНАВЕДЕНИЕ"), 13, BLUE)


func _draw_targets() -> void:
	var camera: Camera3D = bridge.get_camera()
	for robot: Robot in get_tree().get_nodes_in_group("enemies"):
		if robot.team == bridge.get_team() or not robot.health.is_alive() or robot.is_cloaked or camera.is_position_behind(robot.get_aim_point()):
			continue
		var point: Vector2 = camera.unproject_position(robot.get_aim_point())
		if not Rect2(Vector2.ZERO, size).has_point(point):
			continue
		var is_locked: bool = robot in bridge.locks
		var is_focus: bool = Turret.focuses[bridge.get_team()] == robot
		var far: float = camera.global_position.distance_to(robot.global_position)
		var reach: float = clampf(420.0 / maxf(far, 1.0), 7.0, 40.0) * (1.4 if is_locked else 1.0)
		var color: Color = ORANGE if is_locked else RED if is_focus else Color(RED, 0.4)
		var corners := PackedVector2Array([point + Vector2(0, -reach), point + Vector2(reach, 0), point + Vector2(0, reach), point + Vector2(-reach, 0), point + Vector2(0, -reach)])
		for i in corners.size() - 1:
			draw_line(corners[i], corners[i + 1], color, 2.0 if is_locked or is_focus else 1.0, true)
		if is_locked or is_focus:
			_write(point + Vector2(0, reach + 14.0), "%d" % roundi(far) + " " + tr("м"), 12, color)


func _draw_powers() -> void:
	var count: int = BaseBridge.POWERS.size()
	var place := Vector2((size.x - count * (BOX.x + GAP) + GAP) * 0.5, size.y - BOX.y - 84.0)
	for id: String in BaseBridge.POWERS:
		var data: Array = BaseBridge.POWERS[id]
		var is_open: bool = bridge.is_power_open(id)
		var wait: float = bridge.waits[id]
		var box := Rect2(place, BOX)
		draw_rect(box, Color(0.047, 0.047, 0.047, 0.78))
		if is_open and wait > 0.0:
			draw_rect(Rect2(place, Vector2(BOX.x * (1.0 - wait / float(data[2])), BOX.y)), Color(BLUE, 0.13))
		draw_rect(box, Color(BLUE, 0.9) if is_open and wait <= 0.0 else Color(DIM, 0.25), false, 1.5)
		if _flash.get(id, 0.0) > 0.0:
			draw_rect(box, Color(ORANGE, _flash[id] * 0.6))
		var color: Color = Color.WHITE if is_open and wait <= 0.0 else DIM
		_write(place + Vector2(BOX.x * 0.5, 19), tr(data[3]), 15, ORANGE if is_open and wait <= 0.0 else DIM)
		var text: String = tr(data[0]) if is_open else tr("база %d уровня") % data[1]
		if is_open and wait > 0.0:
			text = tr("%d с") % ceili(wait)
		_write(place + Vector2(BOX.x * 0.5, 39), text, 12, color)
		place.x += BOX.x + GAP


func _write(point: Vector2, text: String, font_size: int, color: Color) -> void:
	var wide: float = _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	draw_string_outline(_font, point - Vector2(wide * 0.5, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 4, Color(0, 0, 0, 0.55))
	draw_string(_font, point - Vector2(wide * 0.5, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
