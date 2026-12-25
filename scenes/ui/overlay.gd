extends CanvasLayer
## Живёт поверх всей игры, от запуска до выхода (автозагрузка Overlay).
## Включает сохранённые настройки, показывает FPS и ловит F11.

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

@onready var _fps_label: Label = $FpsLabel


func _ready() -> void:
	# У сервера нет ни экрана, ни звука.
	if DisplayServer.get_name() == "headless":
		set_process(false)
		hide()
		return
	RenderingServer.viewport_set_measure_render_time(get_window().get_viewport_rid(), true)
	GameSettings.load_file()
	PhraseBook.set_language(GameSettings.language)
	GameSettings.apply(get_window())
	get_tree().node_added.connect(_on_node_added)


## У каждого уровня свой свет: настраиваем его, как только он появился.
func _on_node_added(node: Node) -> void:
	if node is WorldEnvironment and node.get_viewport() == get_window():
		Graphics.apply_world(node)
	elif Toaster.is_on and node is Node3D:
		# Материал узел получает в своём _ready, поэтому ждём конца кадра.
		Toaster.simplify.call_deferred(node)


func _process(delta: float) -> void:
	_fps_label.visible = GameSettings.show_fps
	_time_left -= delta
	if _time_left <= 0.0:
		_time_left = UPDATE_INTERVAL
		_fps_label.text = "%d FPS" % Engine.get_frames_per_second()
	_keep_fps(delta)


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
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F11:
		GameSettings.fullscreen = not GameSettings.fullscreen
		GameSettings.apply(get_window())
		GameSettings.save_file()
		get_tree().call_group("settings_panel", "refresh")
		get_viewport().set_input_as_handled()
