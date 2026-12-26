class_name MissionView
extends Control
## Показывает текущее задание: плашку под мини-картой и метку на экране,
## которая ведёт к цели. Если цель сбоку или сзади, метка стоит у края.

const EDGE: float = 46.0
## Наверху место занято волной и базой.
const TOP: float = 104.0

@onready var _panel: Control = $Panel
@onready var _title: Label = $Panel/Title
@onready var _info: Label = $Panel/Info
@onready var _bar: ProgressBar = $Panel/Bar


func _ready() -> void:
	HudLayout.bind("mission", [_panel])


func _process(_delta: float) -> void:
	var mission: Mission = _find_mission()
	_panel.visible = mission != null
	queue_redraw()
	if mission == null:
		return
	var is_fight: bool = mission.state != Mission.State.WAIT
	_title.text = mission.get_task()
	_title.modulate = Mission.DANGER.lightened(0.35) if is_fight else Color.WHITE
	var time: String = "" if mission.state == Mission.State.CARRY else "%d:%02d   " % [int(mission.time_left) / 60, int(mission.time_left) % 60]
	_info.text = "%s+%d и %s" % [time, mission.reward, mission.get_site().gift]
	_bar.value = mission.progress


static func _pick(node: Node) -> bool:
	return node is Mission and node.is_active()


func _find_mission() -> Mission:
	for node: Node in get_tree().get_nodes_in_group("missions"):
		if _pick(node):
			return node
	return null


func _draw() -> void:
	var mission: Mission = _find_mission()
	var camera: Camera3D = get_viewport().get_camera_3d()
	var hero: Player = Player.find_local(get_tree())
	if mission == null or camera == null or hero == null or not hero.health.is_alive():
		return
	var goal: Vector3 = mission.get_goal_point() + Vector3.UP * 2.2
	var middle := Vector2(size.x * 0.5, (TOP + size.y - EDGE) * 0.5)
	var place: Vector2 = camera.unproject_position(goal)
	var is_behind: bool = camera.is_position_behind(goal)
	var room := Rect2(EDGE, TOP, size.x - EDGE * 2.0, size.y - EDGE - TOP)
	var is_out: bool = is_behind or not room.has_point(place)
	if is_out:
		var way: Vector2 = place - middle
		if is_behind:
			# Сзади изображение перевёрнуто.
			way = -way
		if way.length() < 1.0:
			way = Vector2.DOWN
		var reach: Vector2 = room.size * 0.5
		place = middle + way * minf(reach.x / maxf(absf(way.x), 0.01), reach.y / maxf(absf(way.y), 0.01))
	var color: Color = Mission.COLOR if mission.state != Mission.State.FIGHT else Mission.DANGER
	# Рядом с целью и под прицелом метка не должна мешать стрелять.
	var gap: float = hero.global_position.distance_to(goal)
	var fade: float = 0.9 if is_out else clampf(gap / 14.0, 0.25, 0.9)
	var half: float = 8.0
	var shape := PackedVector2Array([place + Vector2(0, -half), place + Vector2(half, 0), place + Vector2(0, half), place + Vector2(-half, 0)])
	QuickDraw.fill(self, shape, Color(color, fade))
	shape.append(shape[0])
	draw_polyline(shape, Color(0, 0, 0, fade * 0.7), 1.5, true)
	var font: Font = get_theme_default_font()
	var at: Vector2 = place + Vector2(-40.0, half + 16.0)
	draw_string_outline(font, at, tr("%d м" % roundi(gap)), HORIZONTAL_ALIGNMENT_CENTER, 80, 14, 5, Color(0, 0, 0, fade * 0.8))
	draw_string(font, at, tr("%d м" % roundi(gap)), HORIZONTAL_ALIGNMENT_CENTER, 80, 14, Color(1, 1, 1, fade))
