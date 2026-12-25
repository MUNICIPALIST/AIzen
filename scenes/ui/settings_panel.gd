class_name SettingsPanel
extends Control
## Экран настроек. Один и тот же в главном меню и в меню паузы.
## Изменения видны и слышны сразу, в файл пишутся при закрытии.

@onready var _fullscreen: CheckButton = %Fullscreen
@onready var _vsync: CheckButton = %Vsync
@onready var _show_fps: CheckButton = %ShowFps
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
	refresh()
	for button: CheckButton in [_fullscreen, _vsync, _show_fps, _shake, _voice]:
		button.toggled.connect(func(_is_on: bool) -> void: _change())
	for slider: HSlider in [_sharpness, _volume, _music, _mouse]:
		slider.value_changed.connect(func(_value: float) -> void: _change())
	%BackButton.pressed.connect(close)


## Esc закрывает настройки, а не меню под ними.
func _input(event: InputEvent) -> void:
	if is_visible_in_tree() and event.is_action_pressed("ui_cancel"):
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
	_show_fps.set_pressed_no_signal(GameSettings.show_fps)
	_shake.set_pressed_no_signal(GameSettings.shake)
	_voice.set_pressed_no_signal(GameSettings.voice)
	_sharpness.set_value_no_signal(GameSettings.render_scale)
	_volume.set_value_no_signal(GameSettings.volume)
	_music.set_value_no_signal(GameSettings.music_volume)
	_mouse.set_value_no_signal(GameSettings.mouse_speed)
	_update_labels()


func _change() -> void:
	GameSettings.fullscreen = _fullscreen.button_pressed
	GameSettings.vsync = _vsync.button_pressed
	GameSettings.show_fps = _show_fps.button_pressed
	GameSettings.shake = _shake.button_pressed
	GameSettings.voice = _voice.button_pressed
	GameSettings.render_scale = _sharpness.value
	GameSettings.volume = _volume.value
	GameSettings.music_volume = _music.value
	GameSettings.mouse_speed = _mouse.value
	GameSettings.apply(get_window())
	_update_labels()


func _update_labels() -> void:
	_sharpness_label.text = "Чёткость картинки: %d%% (меньше — выше FPS)" % roundi(_sharpness.value * 100.0)
	_volume_label.text = "Громкость: %d%%" % roundi(_volume.value * 100.0)
	_music_label.text = "Музыка: %d%%" % roundi(_music.value * 100.0)
	_mouse_label.text = "Скорость мыши: %d%%" % roundi(_mouse.value * 100.0)
