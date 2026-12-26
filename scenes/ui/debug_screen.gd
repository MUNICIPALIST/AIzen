class_name DebugScreen
extends Control
## Экран данных (F4), как F3 в Minecraft: где стоит герой, что происходит
## в бою, что с сетью и сколько тратит компьютер. Создаёт его Overlay.
## Пока экран закрыт, он ничего не считает.

const UPDATE_TIME: float = 0.25
const FONT_SIZE: int = 14
const LINE: float = 19.0
const GRAPH := Vector2(300, 64)
const SAMPLES: int = 150
## Сторона квадрата карты в метрах, вместо чанка. По таким квадратам
## разложены мелочи на земле.
const SQUARE: float = 24.0
const SIDES: Array[String] = ["север", "северо-восток", "восток", "юго-восток", "юг", "юго-запад", "запад", "северо-запад"]
const TITLE := Color(1.0, 0.8, 0.4)

var net := NetStats.new()
## Время последних кадров, мс, и последние задержки сети.
var frames: Array[float] = []
var pings: Array[float] = []

var _left: Array[Array] = []
var _right: Array[Array] = []
var _time: float = 0.0


func _ready() -> void:
	hide()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED


## Overlay зовёт каждый кадр: по этим числам считается и строка сверху.
func add_frame(milliseconds: float) -> void:
	frames.append(milliseconds)
	if frames.size() > SAMPLES:
		frames.pop_front()


## FPS в худшем одном кадре из ста: показывает рывки, которых не видно в среднем.
func get_low_fps() -> int:
	if frames.is_empty():
		return 0
	var sorted: Array[float] = frames.duplicate()
	sorted.sort()
	return roundi(1000.0 / maxf(sorted[int(sorted.size() * 0.99) - 1], 0.1))


func _process(delta: float) -> void:
	if not visible:
		return
	_time -= delta
	if _time <= 0.0:
		_time = UPDATE_TIME
		pings.append(float(net.ping) if net.is_connected else 0.0)
		if pings.size() > SAMPLES:
			pings.pop_front()
		_collect()
	queue_redraw()


func _add(column: Array[Array], text: String, color: Color = Color.WHITE) -> void:
	column.append([text, color])


func _collect() -> void:
	_left.clear()
	_right.clear()
	var view: RID = get_window().get_viewport_rid()
	_add(_left, "GrimSpire %s" % Network.get_version(), TITLE)
	_add(_left, tr("%d FPS, худший 1%%: %d") % [Engine.get_frames_per_second(), get_low_fps()])
	_add(_left, tr("Кадр: процессор %.1f мс, видеокарта %.1f мс") % [
		RenderingServer.viewport_get_measured_render_time_cpu(view) + RenderingServer.get_frame_setup_time_cpu(), RenderingServer.viewport_get_measured_render_time_gpu(view)])
	_add(_left, tr("За секунду худшие: скрипты %.1f мс, физика %.1f мс") % [Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0])
	_add_hero()
	_add_battle()
	_add_net()
	_add_computer()


func _add_hero() -> void:
	var hero: Player = Player.find_local(get_tree())
	if hero == null:
		return
	var spot: Vector3 = hero.global_position
	var way: Vector3 = -hero.get_viewport().get_camera_3d().global_basis.z if hero.get_viewport().get_camera_3d() else Vector3.FORWARD
	var turn: float = fposmod(rad_to_deg(atan2(way.x, -way.z)), 360.0)
	_add(_left, "")
	_add(_left, tr("Герой"), TITLE)
	_add(_left, "XYZ: %.2f / %.2f / %.2f" % [spot.x, spot.y, spot.z])
	_add(_left, tr("Квадрат карты: %d, %d (внутри %d, %d)") % [floori(spot.x / SQUARE), floori(spot.z / SQUARE), floori(fposmod(spot.x, SQUARE)), floori(fposmod(spot.z, SQUARE))])
	_add(_left, tr("Смотрит: %s (%d° / %d°)") % [tr(SIDES[roundi(turn / 45.0) % 8]), roundi(turn), roundi(rad_to_deg(asin(clampf(way.y, -1.0, 1.0))))])
	_add(_left, tr("Скорость: %.1f м/с, на земле: %s") % [hero.velocity.length(), tr("да") if hero.is_on_floor() else tr("нет")])


func _add_battle() -> void:
	var waves: WaveManager = get_tree().get_first_node_in_group("wave_manager")
	if waves == null:
		return
	_add(_left, "")
	_add(_left, tr(Network.KINDS[Network.get_kind()].title), TITLE)
	_add(_left, tr("Волна %d, сложность: %s") % [waves.wave, tr(Difficulty.LEVELS[Difficulty.level].title)])
	var style: MapStyle = get_tree().get_first_node_in_group("map_style")
	if style:
		_add(_left, tr("Вид карты: %s") % tr(StyleList.TITLES[style.style]))
	var alive: int = 0
	var near: int = 0
	var hero: Player = Player.find_local(get_tree())
	for robot: Robot in get_tree().get_nodes_in_group("enemies"):
		if robot.health.is_alive():
			alive += 1
			near += int(hero != null and robot.global_position.distance_to(hero.global_position) < SQUARE)
	_add(_left, tr("Мобов: %d, рядом: %d") % [alive, near])
	_add(_left, tr("Башен: %d, игроков: %d") % [get_tree().get_nodes_in_group("turrets").size(), get_tree().get_nodes_in_group("player").size()])
	var map: RID = get_viewport().find_world_3d().navigation_map
	_add(_left, tr("Карта проходов: %d областей, версия %d") % [NavigationServer3D.map_get_regions(map).size(), NavigationServer3D.map_get_iteration_id(map)])


func _add_net() -> void:
	_add(_right, tr("Сеть"), TITLE)
	if Network.mode != Network.Mode.CLIENT:
		_add(_right, tr("Игра без сервера"))
		return
	_add(_right, "%s:%d" % [Network.address, Network.port])
	if not net.is_connected:
		_add(_right, tr("Нет связи"), Color(1.0, 0.45, 0.38))
		return
	var color: Color = NetStats.get_color(net.ping, net.loss)
	_add(_right, tr("Пинг: %d мс, дрожание: %d мс") % [net.ping, net.jitter], color)
	_add(_right, tr("Потери: %.1f%%") % net.loss, color)
	_add(_right, tr("Приём: %.1f КБ/с, отправка: %.1f КБ/с") % [net.received, net.sent])
	_add(_right, tr("Правила сети: %s") % Network.PROTOCOL)


func _add_computer() -> void:
	_add(_right, "")
	_add(_right, tr("Картинка"), TITLE)
	var window: Window = get_window()
	_add(_right, "%d x %d, 3D: %d%%" % [window.size.x, window.size.y, roundi(window.scaling_3d_scale * 100.0)])
	_add(_right, tr("Качество: %s, цель: %s") % [tr(Graphics.LEVEL_NAMES[Graphics.get_level()]), "%d FPS" % Graphics.target_fps if Graphics.target_fps else tr("нет")])
	_add(_right, tr("Вызовов рисования: %d") % Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	_add(_right, tr("Треугольников: %.2f млн") % (Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000000.0))
	_add(_right, tr("Видеопамять: %d МБ, текстуры: %d МБ") % [Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0])
	_add(_right, "")
	_add(_right, tr("Компьютер"), TITLE)
	_add(_right, RenderingServer.get_video_adapter_name())
	_add(_right, "%s x%d" % [OS.get_processor_name().strip_edges(), OS.get_processor_count()])
	_add(_right, tr("Узлов: %d, объектов физики: %d") % [Performance.get_monitor(Performance.OBJECT_NODE_COUNT), Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS)])
	_add(_right, "Godot %s, %s" % [Engine.get_version_info().string.get_slice(" ", 0), RenderingServer.get_current_rendering_driver_name()])


func _draw() -> void:
	var font: Font = get_theme_default_font()
	# Мы лежим прямо в слое, а не в рамке: размер берём у самого окна.
	size = get_viewport_rect().size
	_draw_column(font, _left, false)
	_draw_column(font, _right, true)
	_draw_graph(font, Vector2(12, size.y - GRAPH.y - 34), frames, tr("Кадр, мс"), [16.7, 1000.0 / 60.0, 1000.0 / 30.0])
	if net.is_connected:
		_draw_graph(font, Vector2(size.x - GRAPH.x - 12, size.y - GRAPH.y - 34), pings, tr("Пинг, мс"), [100.0, 90.0, 180.0])


func _draw_column(font: Font, lines: Array[Array], is_right: bool) -> void:
	var y: float = 40.0 if not is_right else 12.0
	for line: Array in lines:
		if line[0]:
			var width: float = font.get_string_size(line[0], HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
			var x: float = size.x - width - 14.0 if is_right else 14.0
			draw_rect(Rect2(x - 5, y, width + 10, LINE), Color(0.022, 0.022, 0.022, 0.72))
			draw_string(font, Vector2(x, y + 14.5), line[0], HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, line[1])
			y += LINE
		else:
			y += 8.0


## Столбики последних измерений. marks: линия, с какого числа жёлтый и красный.
func _draw_graph(font: Font, at: Vector2, values: Array[float], title: String, marks: Array[float]) -> void:
	draw_rect(Rect2(at - Vector2(4, 20), GRAPH + Vector2(8, 24)), Color(0.022, 0.022, 0.022, 0.72))
	var top: float = marks[0] * 1.2
	for value: float in values:
		top = maxf(top, value)
	draw_string(font, at - Vector2(0, 5), "%s   %s %.1f" % [title, tr("наибольшее"), values.max() if values else 0.0], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1, 1, 1, 0.85))
	var step: float = GRAPH.x / SAMPLES
	for i in values.size():
		var tall: float = values[i] / top * GRAPH.y
		var color := Color(1.0, 0.4, 0.35) if values[i] > marks[2] else (Color(1.0, 0.85, 0.4) if values[i] > marks[1] else Color(0.5, 0.95, 0.6))
		draw_rect(Rect2(at.x + i * step, at.y + GRAPH.y - tall, maxf(step - 0.5, 1.0), tall), color)
	var line: float = at.y + GRAPH.y * (1.0 - marks[0] / top)
	draw_line(Vector2(at.x, line), Vector2(at.x + GRAPH.x, line), Color(1, 1, 1, 0.35))
