extends CanvasLayer
## Живёт поверх всей игры, от запуска до выхода (автозагрузка Overlay).
## Включает сохранённые настройки, показывает FPS и ловит F11.

## Как часто обновлять число, в секундах. Чаще — трудно прочитать.
const UPDATE_INTERVAL: float = 0.25

var _time_left: float = 0.0

@onready var _fps_label: Label = $FpsLabel


func _ready() -> void:
	# У сервера нет ни экрана, ни звука.
	if DisplayServer.get_name() == "headless":
		set_process(false)
		hide()
		return
	GameSettings.load_file()
	GameSettings.apply(get_window())
	get_tree().node_added.connect(_on_node_added)


## У каждого уровня свой свет: настраиваем его, как только он появился.
func _on_node_added(node: Node) -> void:
	if node is WorldEnvironment and node.get_viewport() == get_window():
		Graphics.apply_world(node)


func _process(delta: float) -> void:
	_fps_label.visible = GameSettings.show_fps
	_time_left -= delta
	if _time_left <= 0.0:
		_time_left = UPDATE_INTERVAL
		_fps_label.text = "%d FPS" % Engine.get_frames_per_second()


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F11:
		GameSettings.fullscreen = not GameSettings.fullscreen
		GameSettings.apply(get_window())
		GameSettings.save_file()
		get_tree().call_group("settings_panel", "refresh")
		get_viewport().set_input_as_handled()
