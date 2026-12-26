class_name BigMap
extends TacticalMap
## Большая карта на весь экран: M открывает и закрывает.
## Бой при этом идёт, и герой может бежать дальше. Узел создаёт Commander.

const FONT_SIZE: int = 15
const TEXT := Color(1.0, 1.0, 1.0)

var commander: Commander


func _ready() -> void:
	super()
	name = "BigMap"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	icon_size = 1.45
	# Пока карта открыта, панель армии и усиления под ней не рисуются.
	add_to_group("menu_window")
	hide()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("map") and commander.is_controlled():
		visible = not visible
		get_viewport().set_input_as_handled()


func _aim_map() -> void:
	if not commander.is_controlled():
		# Открыли паузу или другое окно.
		hide()
	var side: float = minf(size.y * 0.86, size.x - 480.0)
	frame = Rect2((size - Vector2.ONE * side) * 0.5, Vector2.ONE * side)
	center = area.get_center()
	zoom = side / area.size.x
	turn = Team.get_turn(_team)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.006, 0.006, 0.006, 0.5))
	_draw_ground(0.95)
	_draw_grid()
	_draw_names()
	_draw_things()
	_draw_titles()
	draw_rect(frame, Color(1.0, 1.0, 1.0, 0.6), false, 2.0)
	_draw_enemies()
	_draw_legend()


func _draw_grid() -> void:
	for i in range(1, 6):
		var shift: float = frame.size.x * i / 6.0
		draw_line(frame.position + Vector2(shift, 0), frame.position + Vector2(shift, frame.size.y), Color(1, 1, 1, 0.05), 1.0)
		draw_line(frame.position + Vector2(0, shift), frame.position + Vector2(frame.size.x, shift), Color(1, 1, 1, 0.05), 1.0)
	_write(frame.position + Vector2(frame.size.x * 0.5, 17.0), ["север", "восток", "юг", "запад"][roundi(turn / (PI * 0.5)) % 4], 13, Color(TEXT, 0.6))


func _draw_names() -> void:
	for building: Building in get_tree().get_nodes_in_group("buildings"):
		if building.size.x * building.size.z > 60.0:
			_write(to_map(building.global_position) + Vector2(0, 5), building.title, 13, Color(TEXT, 0.85))


## Подписи великанов, машин и товарищей поверх значков.
func _draw_titles() -> void:
	for robot: Robot in get_tree().get_nodes_in_group("enemies"):
		if robot.health.is_alive() and not robot.is_cloaked and robot.team != _team and robot.bounty >= GIANT_BOUNTY:
			_write(to_map(robot.global_position) + Vector2(0, -17), _get_name(robot), 13, ENEMY)
	for rover: Rover in get_tree().get_nodes_in_group("rovers"):
		if rover.driver == 0 and not rover.is_broken:
			_write(to_map(rover.global_position) + Vector2(0, 17), tr(rover.title), 11, Color(TEXT, 0.85))
	for hero: Player in get_tree().get_nodes_in_group("player"):
		if hero.health.is_alive() and not hero.is_local and hero.team == _team:
			_write(to_map(hero.global_position) + Vector2(0, -14), hero.nickname, 13, hero.get_color())


func _get_name(robot: Robot) -> String:
	return DefenseWaves.NAMES.get(robot.scene_file_path.get_file().get_basename(), "Робот")


## Слева: сколько врагов и какие.
func _draw_enemies() -> void:
	var counts: Dictionary[String, int] = {}
	var total: int = 0
	for robot: Robot in get_tree().get_nodes_in_group("enemies"):
		if robot.health.is_alive() and not robot.is_cloaked and robot.team != _team:
			var title: String = _get_name(robot)
			counts[title] = counts.get(title, 0) + 1
			total += 1
	var titles: Array[String] = counts.keys()
	titles.sort_custom(func(a: String, b: String) -> bool: return counts[a] > counts[b])
	var place := Vector2(frame.position.x - 214.0, frame.position.y)
	draw_rect(Rect2(place, Vector2(200, 44 + maxi(titles.size(), 1) * 22)), Color(0.035, 0.035, 0.035, 0.8))
	_write_line(place + Vector2(14, 25), tr("Врагов на карте: %d" % total), ENEMY if total > 0 else TEXT)
	if total == 0:
		_write_line(place + Vector2(14, 50), tr("Пока тихо"), Color(TEXT, 0.7))
	for i in titles.size():
		_write_line(place + Vector2(14, 50 + i * 22), "%s ×%d" % [tr(titles[i]), counts[titles[i]]], TEXT)


## Справа: что значат значки.
func _draw_legend() -> void:
	var names: Array[String] = ["Ты", "Враг", "Летающий враг", "Великан или босс", "Башня", "База", "Машина", "Задание", "Отсюда идёт волна"]
	if Network.is_four:
		names = ["Ты", "Боец", "Летающий враг", "Великан или босс", "Башня", "База", "Точка", "Машина"]
	elif Network.is_bases:
		names = ["Ты", "Враг", "Летающий враг", "Великан или босс", "Башня", "База", "Свой боец"]
	var place := Vector2(frame.end.x + 14.0, frame.position.y)
	draw_rect(Rect2(place, Vector2(200, 46 + names.size() * 25)), Color(0.035, 0.035, 0.035, 0.8))
	for i in names.size():
		var spot: Vector2 = place + Vector2(20, 22 + i * 25)
		match names[i]:
			"Ты":
				_draw_arrow(spot, Vector2.UP, 7.0, Color.WHITE)
			"Враг":
				_draw_arrow(spot, Vector2.UP, 6.0, ENEMY)
			"Боец":
				_draw_arrow(spot, Vector2.UP, 6.0, Color(0.714, 0.714, 0.714))
			"Точка":
				QuickDraw.dot(self, spot, 8.0, Outpost.NOBODY)
			"Свой боец":
				_draw_arrow(spot, Vector2.UP, 6.0, OWN)
			"Летающий враг":
				_draw_shape(spot, 6.0, 4, 0.0, FLYER)
			"Великан или босс":
				_draw_arrow(spot, Vector2.UP, 6.5, ENEMY)
				QuickDraw.ring(self, spot, 10.0, ENEMY)
			"Башня":
				_draw_shape(spot, 7.0, 4, PI * 0.25, OWN)
				QuickDraw.dot(self, spot, 2.5, EDGE)
			"База":
				_draw_shape(spot, 8.0, 6, 0.0, CORE)
			"Машина":
				_draw_box(spot, 5.0, ROVER)
			"Задание":
				_draw_shape(spot, 7.0, 4, 0.0, Mission.COLOR)
			"Отсюда идёт волна":
				QuickDraw.dot(self, spot, 6.0, Color(ENEMY, 0.45))
				QuickDraw.ring(self, spot, 8.0, ENEMY)
		_write_line(spot + Vector2(18, 5), tr(names[i]), TEXT)
	_write_line(place + Vector2(14, 32 + names.size() * 25), tr("M — закрыть карту"), Color(TEXT, 0.6))


func _write_line(place: Vector2, text: String, color: Color) -> void:
	draw_string(get_theme_default_font(), place, text, HORIZONTAL_ALIGNMENT_LEFT, 182.0, FONT_SIZE, color)


## Подпись по центру, с тёмной каймой.
func _write(place: Vector2, text: String, font_size: int, color: Color) -> void:
	var font: Font = get_theme_default_font()
	text = tr(text)
	place.x -= font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x * 0.5
	draw_string_outline(font, place, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 5, EDGE)
	draw_string(font, place, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
