class_name GameMenu
extends CanvasLayer
## Меню паузы, победы и поражения.
## В сетевой игре бой на паузу не ставится: остальные продолжают играть.
## У узла Process Mode = Always, поэтому он работает и во время паузы.

## Пауза между концом боя и появлением меню.
@export var result_delay: float = 1.5

## Бой закончен: вернуться в него уже нельзя.
var _is_finished: bool = false
var _finish_tween: Tween

var _player: Player
var _waves: WaveManager

@onready var _title: Label = %Title
@onready var _info: Label = %Info
@onready var _resume_button: Button = %ResumeButton
@onready var _restart_button: Button = %RestartButton
@onready var _main_menu_button: Button = %MainMenuButton
@onready var _quit_button: Button = %QuitButton


func _ready() -> void:
	hide()
	_player = Player.find_local(get_tree())
	_waves = get_tree().get_first_node_in_group("wave_manager")
	_waves.team_defeated.connect(_finish.bind("Поражение"))
	_waves.all_waves_cleared.connect(_finish.bind("Победа!"))
	_resume_button.pressed.connect(_resume)
	_restart_button.pressed.connect(_restart)
	%EndlessButton.pressed.connect(func() -> void: (_waves as DefenseWaves).request_endless())
	_waves.match_restarted.connect(_on_match_restarted)
	_main_menu_button.pressed.connect(_go_to_main_menu)
	%SettingsButton.pressed.connect(%SettingsPanel.open)
	%ControlsButton.pressed.connect(%ControlsPanel.show)
	%BestiaryButton.pressed.connect(%BestiaryPanel.open)
	_quit_button.pressed.connect(_quit)
	%SaveButton.pressed.connect(_save)
	%RetryButton.pressed.connect(_retry)
	%StyleButton.pressed.connect(_next_style)
	_show_style()


## Стили карты по кругу. Новый разойдётся по карте, когда закроешь меню.
func _next_style() -> void:
	GameSettings.map_style = (GameSettings.map_style + 1) % StyleList.TITLES.size()
	GameSettings.save_file()
	_show_style()


func _show_style() -> void:
	%StyleButton.text = "Карта: " + StyleList.TITLES[GameSettings.map_style]


## Наш герой вошёл в сетевую игру.
func watch(player: Player) -> void:
	_player = player
	if visible:
		_player.set_controlled(false)


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel") or _is_finished:
		return
	# Герой погиб, сейчас появятся итоги боя: пауза помешает.
	# В обороне герой вернётся сам, там пауза нужна всегда.
	var is_defense: bool = get_tree().has_group("commander")
	if not Network.is_online() and not is_defense and not _player.health.is_alive():
		return
	if visible:
		_resume()
	else:
		_open("Меню" if Network.is_online() else "Пауза", true)


func _open(title: String, can_resume: bool) -> void:
	_title.text = title
	_info.text = _waves.get_progress_text()
	var summary: String = _waves.get_summary()
	if summary:
		_info.text += "\n" + summary
	%EndlessButton.visible = _waves is DefenseWaves and not Network.is_bases and _waves.outcome == WaveManager.Outcome.VICTORY
	if Network.is_online() and %EndlessButton.visible:
		_info.text += "\nЕсли не продолжить, скоро начнётся новый бой"
	elif Network.is_online() and not can_resume:
		_info.text += "\nНовый бой начнётся сам"
	var tracker: ProgressTracker = get_tree().get_first_node_in_group("progress")
	%ProgressInfo.visible = tracker != null
	if tracker:
		%ProgressInfo.text = tracker.get_report(not can_resume)
	_resume_button.visible = can_resume
	%StyleButton.visible = get_tree().has_group("map_style") and can_resume
	_restart_button.visible = not Network.is_online()
	var saver: BattleSave = _get_saver()
	var is_saved: bool = saver != null and can_resume and saver.can_save()
	%SaveButton.visible = is_saved
	%SaveButton.text = "Сохранить бой"
	_main_menu_button.text = "Сохранить и выйти в меню" if is_saved else "В главное меню"
	%RetryButton.visible = saver != null and _waves.outcome == WaveManager.Outcome.DEFEAT and not saver.checkpoint.is_empty()
	if %RetryButton.visible:
		%RetryButton.text = "Повторить волну %d" % (saver.checkpoint.wave + 1)
	show()
	_give_control(false)
	# Останавливает всё, кроме узлов с Process Mode = Always.
	get_tree().paused = not Network.is_online()


func _resume() -> void:
	if %SettingsPanel.visible:
		%SettingsPanel.close()
	%ControlsPanel.hide()
	hide()
	get_tree().paused = false
	_give_control(true)


## Отдаёт управление игроку или забирает его. В режиме обороны
## решает командир: сейчас управляют героем, башней или камерой сверху.
func _give_control(value: bool) -> void:
	var commander: Commander = get_tree().get_first_node_in_group("commander")
	if commander:
		commander.set_controlled(value)
	elif _player:
		_player.set_controlled(value)


func _finish(title: String) -> void:
	# Засчитываем только первый исход: победу или поражение.
	if _is_finished:
		return
	_is_finished = true
	_finish_tween = create_tween()
	_finish_tween.tween_interval(result_delay)
	_finish_tween.tween_callback(_open.bind(title, false))


## Сервер начал новый бой: убираем итоги и возвращаем управление.
func _on_match_restarted() -> void:
	if not _is_finished:
		return
	_is_finished = false
	_finish_tween.kill()
	_resume()


## Сохранение есть только в одиночной обороне.
func _get_saver() -> BattleSave:
	return _waves.saver if _waves is DefenseWaves else null


func _save() -> bool:
	var saver: BattleSave = _get_saver()
	if saver == null or not saver.can_save():
		return true
	var is_good: bool = saver.save()
	%SaveButton.text = "Бой сохранён" if is_good else "Не удалось сохранить бой"
	return is_good


func _quit() -> void:
	if _save():
		get_tree().quit()


## Проиграли: возвращаемся к началу этой волны.
func _retry() -> void:
	_get_saver().retry()
	_restart()


func _go_to_main_menu() -> void:
	if not _save():
		return
	# Откладываем: нельзя убрать уровень, пока выполняется его же код.
	Network.open_menu.call_deferred(get_tree())


func _restart() -> void:
	# Паузу нужно снять самим: при перезагрузке уровня она остаётся.
	get_tree().paused = false
	LoadingScreen.main.open()
	# Ждём, пока экран загрузки нарисуется: сборка уровня останавливает кадры.
	await get_tree().process_frame
	await get_tree().process_frame
	get_tree().reload_current_scene()
