extends CanvasLayer
## Живёт поверх всей игры, от запуска до выхода (автозагрузка Overlay).
## Включает сохранённые настройки, показывает строку с FPS и пингом,
## открывает экран данных (F4) и ловит F11.

## Как часто обновлять число, в секундах. Чаще — трудно прочитать.
const UPDATE_INTERVAL: float = 0.25

## Как часто проверять, хватает ли кадров.
const WATCH_TIME: float = 1.0

var _time_left: float = 0.0
var _watch: float = 0.0
var _frames: int = 0
var _gpu_time: float = 0.0
## Пауза перед следующей попыткой сделать картинку чётче.
var _patience: float = 0.0
var _scene: Node
## Сколько секунд подряд кадров вдвое меньше нужного.
var _trouble: int = 0
var _debug := DebugScreen.new()

@onready var _fps_label: Label = $FpsLabel


## Карту запустили прямо из редактора (F6 или меню «Карты»), мимо главного
## меню: режим игры узнаём по самой карте.
func _enter_tree() -> void:
	for argument: String in OS.get_cmdline_args():
		for kind: String in Network.KINDS:
			if argument.ends_with(Network.KINDS[kind].level.trim_prefix("res://")):
				Network.set_kind(kind)


func _ready() -> void:
	# У сервера нет ни экрана, ни звука.
	if DisplayServer.get_name() == "headless":
		set_process(false)
		hide()
		return
	add_child(_debug)
	RenderingServer.viewport_set_measure_render_time(get_window().get_viewport_rid(), true)
	GameSettings.load_file()
	PhraseBook.set_language(GameSettings.language)
	GameSettings.apply(get_window())
	get_tree().node_added.connect(_on_node_added)


## У каждого уровня свой свет: настраиваем его, как только он появился.
func _on_node_added(node: Node) -> void:
	if node.get_parent() == get_tree().root and Network.KINDS.values().any(func(kind: Dictionary) -> bool: return kind.level == node.scene_file_path):
		$LoadingScreen.watch_level()
	if node is WorldEnvironment and node.get_viewport() == get_window():
		Graphics.apply_world(node)
	elif Toaster.is_on and node is Node3D:
		# Материал узел получает в своём _ready, поэтому ждём конца кадра.
		Toaster.simplify.call_deferred(node)
	elif node.has_meta(Toaster.WAS):
		# Эту вещь упростили раньше, а потом она лежала в запасе.
		Toaster.restore.call_deferred(node)


func _process(delta: float) -> void:
	# В главном меню на этом месте название игры.
	_fps_label.visible = GameSettings.stats > 0 and get_tree().get_first_node_in_group("main_menu") == null
	_debug.add_frame(delta * 1000.0)
	_time_left -= delta
	if _time_left <= 0.0:
		_time_left = UPDATE_INTERVAL
		if GameSettings.stats > 1 or _debug.visible:
			_debug.net.refresh(get_tree())
		if GameSettings.stats > 0:
			_show_stats()
	_keep_fps(delta)


## Строка сверху: FPS, а если просили — ещё пинг, потери и время кадра.
func _show_stats() -> void:
	var net: NetStats = _debug.net
	var parts: Array[String] = ["%d FPS" % Engine.get_frames_per_second()]
	var color := Color(0.6, 1.0, 0.6)
	if GameSettings.stats > 2:
		parts.append(tr("худший %d") % _debug.get_low_fps())
		parts.append(tr("видеокарта %.1f мс") % RenderingServer.viewport_get_measured_render_time_gpu(get_window().get_viewport_rid()))
	if GameSettings.stats > 1 and net.is_connected:
		parts.append(tr("%d мс") % net.ping)
		parts.append(tr("потери %.1f%%") % net.loss)
		color = NetStats.get_color(net.ping, net.loss)
		if GameSettings.stats > 2:
			parts.append("↓%.0f ↑%.0f" % [net.received, net.sent] + tr(" КБ/с"))
	_fps_label.text = "  ".join(parts)
	_fps_label.add_theme_color_override("font_color", color)
	_fps_label.add_theme_font_size_override("font_size", [18, 18, 16, 13][GameSettings.stats])


## Держит FPS: если видеокарта не успевает, картинка считается чуть мельче,
## а когда запас есть — снова чётче. Надписей это не касается.
func _keep_fps(delta: float) -> void:
	if get_tree().current_scene != _scene:
		# После загрузки уровня первые секунды всегда медленные.
		_scene = get_tree().current_scene
		_watch = -4.0
		_trouble = 0
		if Graphics.is_relieved:
			Graphics.is_relieved = false
			Graphics.apply(get_window())
	_watch += delta
	if Toaster.is_on or Graphics.target_fps == 0 or _watch < 0.0:
		_frames = 0
		_gpu_time = 0.0
		return
	_frames += 1
	_gpu_time += RenderingServer.viewport_get_measured_render_time_gpu(get_window().get_viewport_rid())
	_patience -= delta
	if _watch < WATCH_TIME:
		return
	var fps: float = _frames / _watch
	var gpu: float = _gpu_time / _frames
	var wanted: float = 1000.0 / Graphics.target_fps
	_watch = 0.0
	_frames = 0
	_gpu_time = 0.0
	_help_out(fps, gpu, wanted)
	var part: float = Graphics.auto_part
	if fps < Graphics.target_fps * 0.95 and gpu > wanted * 0.85:
		part *= clampf(sqrt(wanted * 0.88 / gpu), 0.75, 0.95)
		_patience = 8.0
	elif part < 1.0 and gpu < wanted * 0.76 and _patience <= 0.0:
		part += 0.05
		_patience = 3.0
	part = clampf(snappedf(part, 0.05), 0.5, 1.0)
	if not is_equal_approx(part, Graphics.auto_part) and get_window().scaling_3d_scale + 0.001 >= Graphics.MIN_SCALE:
		Graphics.auto_part = part
		Graphics.apply_scale(get_window())


## Чёткость уже не спасает: пять секунд подряд кадров вдвое меньше нужного,
## и виновата видеокарта. Тогда до конца боя выключаем самые тяжёлые эффекты.
func _help_out(fps: float, gpu: float, wanted: float) -> void:
	_trouble = _trouble + 1 if fps < Graphics.target_fps * 0.5 and gpu > wanted * 1.3 else 0
	if _trouble < 5 or Graphics.is_relieved:
		return
	Graphics.is_relieved = true
	Graphics.apply(get_window())
	get_tree().call_group("hud", "show_news", "Мало кадров: эффекты упрощены", Color(1.0, 0.8, 0.4))


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F4 and not event.alt_pressed:
		_debug.visible = not _debug.visible
		get_viewport().set_input_as_handled()
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F11:
		GameSettings.fullscreen = not GameSettings.fullscreen
		GameSettings.apply(get_window())
		GameSettings.save_file()
		get_tree().call_group("settings_panel", "refresh")
		get_viewport().set_input_as_handled()
