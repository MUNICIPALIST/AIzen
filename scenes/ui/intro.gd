class_name Intro
extends Control
## Заставка при запуске игры. В первый раз — ролик, снятый в самой игре, потом
## логотип. В следующие запуски только логотип, это полторы секунды.
## Любая клавиша пропускает. Ролик можно посмотреть снова: нажать на логотип
## в главном меню.

const PROMO: String = "res://assets/brand/promo.ogv"
## Номер ролика. Снял новый — подними, и все увидят его один раз.
const PROMO_NUMBER: int = 1
## Слова ролика: на какой секунде появляются и на какой исчезают.
const WORDS: Array[Array] = [
	["Строй", 1.3, 2.7], ["Стреляй", 2.75, 3.95], ["Летай", 4.0, 5.3], ["Дави", 5.33, 6.1], ["Выстой", 6.4, 7.5],
]
const BLACK := Color(0.039, 0.039, 0.043)
## Сколько собирается логотип, сколько стоит и сколько открывается меню.
const BUILD_TIME: float = 0.9
const HOLD_TIME: float = 0.55
const OPEN_TIME: float = 0.55

## Где знак и логотип стоят в меню: туда они и прилетают.
var _mark_home: Control
var _home: Control
var _tween: Tween
## Чёрная шторка: 1 — закрывает всё, 0 — уехала.
var _cover: float = 1.0

@onready var _mark: BrandMark = $Mark
@onready var _logo: BrandLogo = $Logo
@onready var _film: VideoStreamPlayer = $Film
@onready var _word: Label = $Word
@onready var _hint: Label = $Hint


func _ready() -> void:
	_film.finished.connect(_show_logo)
	set_process(false)
	set_process_input(false)


## Первый показ после запуска. На сервере и при входе по ключу её нет.
func start(mark_home: Control, home: Control) -> void:
	_mark_home = mark_home
	_home = home
	if DisplayServer.get_name() == "headless" or not OS.get_cmdline_user_args().is_empty():
		return
	if GameSettings.promo_seen < PROMO_NUMBER:
		GameSettings.promo_seen = PROMO_NUMBER
		GameSettings.save_file()
		play_promo()
	else:
		_show_logo()


func play_promo() -> void:
	_begin()
	if not ResourceLoader.exists(PROMO):
		_show_logo()
		return
	_mark.hide()
	_logo.hide()
	_film.stream = load(PROMO)
	_film.show()
	_hint.show()
	_film.play()
	set_process(true)


## Закрыть сразу, без красоты: например, когда нашлось обновление.
func stop() -> void:
	if _tween:
		_tween.kill()
	_film.stop()
	set_process(false)
	set_process_input(false)
	hide()


func _begin() -> void:
	if _tween:
		_tween.kill()
	_cover = 1.0
	_word.text = ""
	_hint.hide()
	_film.hide()
	show()
	queue_redraw()
	set_process_input(true)


func _show_logo() -> void:
	_begin()
	_film.stop()
	set_process(false)
	_mark.show()
	_mark.progress = 0.0
	_mark.size = Vector2(180, 230)
	_mark.position = Vector2((size.x - _mark.size.x) * 0.5, size.y * 0.5 - 158.0)
	_logo.show()
	_logo.progress = 0.0
	_logo.size = Vector2(456, 61)
	_logo.position = Vector2((size.x - _logo.size.x) * 0.5, size.y * 0.5 + 108.0)
	_tween = create_tween()
	_tween.tween_interval(0.15)
	_tween.tween_property(_mark, "progress", 1.0, BUILD_TIME * 0.7)
	_tween.parallel().tween_property(_logo, "progress", 1.0, BUILD_TIME).set_delay(BUILD_TIME * 0.3)
	_tween.tween_interval(HOLD_TIME)
	_tween.tween_callback(_open)


## Логотип улетает на своё место, шторка уходит под углом букв.
func _open() -> void:
	set_process_input(false)
	if _tween:
		_tween.kill()
	_mark.show()
	_mark.progress = 1.0
	_logo.show()
	_logo.progress = 1.0
	_tween = create_tween().set_parallel().set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_CUBIC)
	_tween.tween_property(_mark, "position", _mark_home.global_position - global_position, OPEN_TIME)
	_tween.tween_property(_mark, "size", _mark_home.size, OPEN_TIME)
	_tween.tween_property(_logo, "position", _home.global_position - global_position, OPEN_TIME)
	_tween.tween_property(_logo, "size", _home.size, OPEN_TIME)
	_tween.tween_method(_set_cover, 1.0, 0.0, OPEN_TIME)
	_tween.chain().tween_callback(stop)


func _set_cover(value: float) -> void:
	_cover = value
	queue_redraw()


func _process(_delta: float) -> void:
	var at: float = _film.stream_position
	var text: String = ""
	for row: Array in WORDS:
		if at >= row[1] and at < row[2]:
			text = row[0]
	_word.text = text


func _input(event: InputEvent) -> void:
	if (event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton) and event.is_pressed() and not event.is_echo():
		get_viewport().set_input_as_handled()
		if _film.is_playing():
			_show_logo()
		else:
			_open()


func _draw() -> void:
	var lean: float = size.y * BrandLogo.SLANT
	var edge: float = (size.x + lean) * _cover
	draw_colored_polygon(PackedVector2Array([Vector2(-1, 0), Vector2(edge, 0), Vector2(edge - lean, size.y), Vector2(-1 - lean, size.y)]), BLACK)
