class_name GameMenu
extends CanvasLayer
## Меню паузы, победы и поражения.
## У узла Process Mode = Always, поэтому он работает и во время паузы.

## Пауза между концом боя и появлением меню.
@export var result_delay: float = 1.5

## Бой закончен: вернуться в него уже нельзя.
var _is_finished: bool = false

var _player: Player
var _waves: WaveManager

@onready var _title: Label = %Title
@onready var _info: Label = %Info
@onready var _resume_button: Button = %ResumeButton
@onready var _restart_button: Button = %RestartButton
@onready var _quit_button: Button = %QuitButton


func _ready() -> void:
	hide()
	_player = get_tree().get_first_node_in_group("player")
	_waves = get_tree().get_first_node_in_group("wave_manager")
	_player.health.died.connect(_finish.bind("Поражение"))
	_waves.all_waves_cleared.connect(_finish.bind("Победа!"))
	_resume_button.pressed.connect(_resume)
	_restart_button.pressed.connect(_restart)
	_quit_button.pressed.connect(get_tree().quit)


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel") or _is_finished:
		return
	if visible:
		_resume()
	else:
		_open("Пауза", true)


func _open(title: String, can_resume: bool) -> void:
	_title.text = title
	_info.text = "Волна %d из %d\nОчки: %d" % [_waves.wave, _waves.robots_per_wave.size(), _waves.score]
	_resume_button.visible = can_resume
	show()
	_player.set_controlled(false)
	# Останавливает всё, кроме узлов с Process Mode = Always.
	get_tree().paused = true


func _resume() -> void:
	hide()
	get_tree().paused = false
	_player.set_controlled(true)


func _finish(title: String) -> void:
	# Засчитываем только первый исход: победу или поражение.
	if _is_finished:
		return
	_is_finished = true
	var tween: Tween = create_tween()
	tween.tween_interval(result_delay)
	tween.tween_callback(_open.bind(title, false))


func _restart() -> void:
	# Паузу нужно снять самим: при перезагрузке уровня она остаётся.
	get_tree().paused = false
	get_tree().reload_current_scene()
