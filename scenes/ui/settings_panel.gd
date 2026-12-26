class_name SettingsPanel
extends Control
## Экран настроек. Один и тот же в главном меню и в меню паузы.
## Изменения видны и слышны сразу, в файл пишутся при закрытии.

## Списки качества картинки: сначала общий, потом по одному на каждую часть.
var _language: OptionButton
var _level: OptionButton
var _target: OptionButton
var _stats: OptionButton
var _options: Dictionary[String, OptionButton] = {}
var _glow: HSlider
var _glow_label: Label

@onready var _fullscreen: CheckButton = %Fullscreen
@onready var _vsync: CheckButton = %Vsync
@onready var _shake: CheckButton = %Shake
@onready var _voice: CheckButton = %Voice
@onready var _sharpness: HSlider = %Sharpness
@onready var _sharpness_label: Label = %SharpnessLabel
@onready var _volume: HSlider = %Volume
@onready var _volume_label: Label = %VolumeLabel
@onready var _music: HSlider = %Music
@onready var _music_label: Label = %MusicLabel
@onready var _mouse: HSlider = %Mouse
@onready var _mouse_label: Label = %MouseLabel


func _ready() -> void:
	hide()
	_language = _add_row("Язык", ["Русский", "English"])
	# Названия языков пишем на них самих.
	_language.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_language.item_selected.connect(_choose_language)
	# Слева строк и так много: язык стоит справа, под остальными кнопками.
	_move_right()
	_stats = _add_row("Данные сверху", ["Нет", "FPS", "FPS, пинг, потери", "Всё"])
	_stats.tooltip_text = "Экран со всеми данными открывает F4"
	_stats.item_selected.connect(func(index: int) -> void: GameSettings.stats = index)
	_move_right()
	_level = _add_row("Качество", [Graphics.LEVEL_NAMES[Graphics.TOASTER]] + Graphics.LEVEL_NAMES.slice(0, Graphics.TOASTER))
	_level.item_selected.connect(_choose_level)
	for id: String in Graphics.OPTIONS:
		_options[id] = _add_row(Graphics.OPTIONS[id][0], Graphics.OPTIONS[id][1])
		_options[id].item_selected.connect(_choose_option.bind(id))
	_target = _add_row("Держать FPS", Graphics.TARGETS.map(func(fps: int) -> String: return "Не следить" if fps == 0 else str(fps)))
	_target.item_selected.connect(_choose_target)
	_glow_label = Label.new()
	%Graphics.add_child(_glow_label)
	# Слева и так много строк, переключатель окна живёт справа.
	_fullscreen.reparent(%Voice.get_parent(), false)
	_glow = HSlider.new()
	_glow.custom_minimum_size = Vector2(0, 24)
	_glow.focus_mode = Control.FOCUS_NONE
	_glow.max_value = 1.0
	_glow.step = 0.05
	%Graphics.add_child(_glow)
	var screen_button := Button.new()
	screen_button.text = "Настроить экран боя"
	screen_button.focus_mode = Control.FOCUS_NONE
	screen_button.pressed.connect(func() -> void: add_child(HudEditor.new()))
	%Voice.get_parent().add_child(screen_button)
	refresh()
	for button: CheckButton in [_fullscreen, _vsync, _shake, _voice]:
		button.toggled.connect(func(_is_on: bool) -> void: _change())
	for slider: HSlider in [_sharpness, _volume, _music, _mouse, _glow]:
		slider.value_changed.connect(func(_value: float) -> void: _change())
	%BackButton.pressed.connect(close)


## Последнюю строку слева переносит направо, под остальные кнопки.
func _move_right() -> void:
	var row := HBoxContainer.new()
	%Voice.get_parent().add_child(row)
	for part: Control in %Rows.get_children().slice(-2):
		part.reparent(row, false)


func _add_row(title: String, choices: Array) -> OptionButton:
	var label := Label.new()
	label.text = title
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	%Rows.add_child(label)
	var list := OptionButton.new()
	list.focus_mode = Control.FOCUS_NONE
	list.custom_minimum_size = Vector2(170, 0)
	for choice: String in choices:
		list.add_item(choice)
	%Rows.add_child(list)
	return list


func _choose_language(index: int) -> void:
	GameSettings.language = [PhraseBook.RUSSIAN, PhraseBook.ENGLISH][index]
	PhraseBook.set_language(GameSettings.language)


func _choose_level(index: int) -> void:
	# «Тостер» стоит в списке первым: он самый лёгкий.
	var was_toaster: bool = Toaster.is_on
	Graphics.set_level(index - 1 if index > 0 else Graphics.TOASTER)
	if Toaster.is_on != was_toaster:
		Toaster.refresh(get_tree())
	_apply_graphics()


## Если кадров мало, игра сама чуть уменьшит чёткость, и наоборот.
func _choose_target(index: int) -> void:
	Graphics.target_fps = Graphics.TARGETS[index]
	Graphics.auto_part = 1.0
	_apply_graphics()


func _choose_option(index: int, id: String) -> void:
	Graphics.set_option(id, index)
	_apply_graphics()


func _apply_graphics() -> void:
	GameSettings.apply(get_window())
	refresh()


## Esc закрывает настройки, а не меню под ними.
func _input(event: InputEvent) -> void:
	if is_visible_in_tree() and event.is_action_pressed("ui_cancel") and find_children("*", "HudEditor", false, false).is_empty():
		close()
		get_viewport().set_input_as_handled()


func open() -> void:
	refresh()
	show()


func close() -> void:
	GameSettings.save_file()
	hide()


## Показывает текущие настройки, не считая это изменением.
func refresh() -> void:
	_fullscreen.set_pressed_no_signal(GameSettings.fullscreen)
	_vsync.set_pressed_no_signal(GameSettings.vsync)
	_stats.select(GameSettings.stats)
	_shake.set_pressed_no_signal(GameSettings.shake)
	_voice.set_pressed_no_signal(GameSettings.voice)
	_sharpness.set_value_no_signal(GameSettings.render_scale)
	_volume.set_value_no_signal(GameSettings.volume)
	_glow.set_value_no_signal(GameSettings.glow)
	_music.set_value_no_signal(GameSettings.music_volume)
	_mouse.set_value_no_signal(GameSettings.mouse_speed)
	_language.select(int(GameSettings.language == PhraseBook.ENGLISH))
	_level.select((Graphics.get_level() + 1) % Graphics.LEVEL_NAMES.size())
	_target.select(maxi(Graphics.TARGETS.find(Graphics.target_fps), 0))
	for id: String in _options:
		_options[id].select(Graphics.values[id])
	_update_labels()


func _change() -> void:
	GameSettings.fullscreen = _fullscreen.button_pressed
	GameSettings.vsync = _vsync.button_pressed
	GameSettings.shake = _shake.button_pressed
	GameSettings.voice = _voice.button_pressed
	if not is_equal_approx(GameSettings.render_scale, _sharpness.value):
		GameSettings.render_scale = _sharpness.value
		Graphics.auto_part = 1.0
	GameSettings.volume = _volume.value
	GameSettings.glow = _glow.value
	GameSettings.music_volume = _music.value
	GameSettings.mouse_speed = _mouse.value
	GameSettings.apply(get_window())
	_update_labels()


func _update_labels() -> void:
	_sharpness_label.text = "Чёткость: %d%% (меньше — выше FPS)" % roundi(_sharpness.value * 100.0)
	_glow_label.text = "Свечение ярких вещей: %d%%" % roundi(_glow.value * 100.0)
	_volume_label.text = "Громкость: %d%%" % roundi(_volume.value * 100.0)
	_music_label.text = "Музыка: %d%%" % roundi(_music.value * 100.0)
	_mouse_label.text = "Скорость мыши: %d%%" % roundi(_mouse.value * 100.0)
