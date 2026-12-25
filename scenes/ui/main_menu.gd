extends Control
## Главное меню: выбираем режим карточкой, потом играем одному или с друзьями.
## О самих режимах написано в карточках (mode_card.gd).
## При первом открытии проверяет, нет ли новой версии игры.
## Здесь же игра узнаёт, что её запустили как сервер (ключ --server).

const LEVELS: Dictionary[String, String] = {
	"defense": Network.DEFENSE_LEVEL,
	"bases": Network.BASES_LEVEL,
	"arena": Network.LEVEL,
}
const TIPS: Array[String] = [
	"Попадание в голову убивает сразу. У шагателя и босса это слабое место.",
	"Присядь (Ctrl) перед выстрелом: разброс станет меньше.",
	"Красная бочка ранит всех рядом. Подпусти врагов ближе и стреляй.",
	"На верстаке (F) можно поставить прицел до ×8.",
	"Мортира не бьёт дронов: рядом нужен пулемёт.",
	"Крио замедляет врагов, и другие башни успевают больше.",
	"Прыгни к стене и держи вперёд: герой ухватится за край и залезет.",
	"Рисунок отдачи у каждой пушки свой и всегда одинаковый. Он виден на верстаке (F).",
	"Подрывник бежит прямо на тебя. Собьёшь его в толпе — взорвутся все.",
	"Красный круг на земле? Сейчас туда упадёт снаряд, отбегай.",
	"Щит реактора продаётся в магазине (B) и защищает всех, кто стоит внутри.",
	"Каждый день три новых задания. Они на кнопке с твоим уровнем в главном меню.",
	"Мало здоровья? Встань на зелёную ремонтную станцию.",
]
## Насколько картинка больше экрана: запас, чтобы она могла плавно двигаться.
const PICTURE_ZOOM: float = 1.07
## Вид карты в каждом стиле, снят в самой игре.
const VIEWS: String = "res://assets/menu/%s_%d.jpg"
## Стиль «Меняется в бою»: виды сменяют друг друга через столько секунд.
const VIEW_TIME: float = 4.0

@onready var _address: LineEdit = %Address
@onready var _message: Label = %Message
@onready var _solo_button: Button = %SoloButton
@onready var _join_button: Button = %JoinButton
@onready var _picture: TextureRect = %Picture
@onready var _next_picture: TextureRect = %NextPicture
@onready var _cards: Array[Button] = [%DefenseCard, %BasesCard, %ArenaCard]
@onready var _teams: Dictionary[int, Button] = {-1: %AnyTeam, Team.BLUE: %BlueTeam, Team.RED: %RedTeam}
@onready var _version_label: Label = %VersionLabel
@onready var _update_panel: Control = %UpdatePanel
@onready var _update_label: Label = %UpdateLabel
@onready var _update_bar: ProgressBar = %UpdateBar
@onready var _skip_button: Button = %SkipButton

## Ключи запуска читаем один раз, а не при каждом возврате в меню.
static var _has_read_arguments: bool = false

var _levels: Array[Button] = []
var _updater: Updater
## Выбранная карточка.
var _card: Button
var _time: float = 0.0
var _fade: Tween
## Какой вид показан и сколько он ещё продержится.
var _view: int = 0
var _view_left: float = VIEW_TIME
## Какой уровень сейчас загружается. Пусто — никакой.
var _loading_path: String = ""


func _ready() -> void:
	if Toaster.needs_restart():
		Toaster.restart(get_tree())
		return
	# Общая группа: выбрана всегда только одна карточка.
	var group := ButtonGroup.new()
	for card: Button in _cards:
		card.button_group = group
		card.pressed.connect(_choose.bind(card))
	_solo_button.pressed.connect(_play_solo)
	%LanguageButton.pressed.connect(_switch_language)
	_show_language()
	_join_button.pressed.connect(_join)
	_address.text_submitted.connect(func(_text: String) -> void: _join())
	%ServerButton.toggled.connect(func(is_on: bool) -> void: _address.visible = is_on)
	for team: int in _teams:
		_teams[team].pressed.connect(_set_team.bind(team))
		if team >= 0:
			_teams[team].add_theme_color_override("font_color", Team.COLORS[team].lightened(0.3))
	%QuitButton.pressed.connect(get_tree().quit)
	%SettingsButton.pressed.connect(%SettingsPanel.open)
	%ControlsButton.pressed.connect(%ControlsPanel.show)
	%CreditsButton.pressed.connect(%CreditsPanel.show)
	%ProgressButton.pressed.connect(%ProgressPanel.open)
	%ProgressPanel.closed.connect(_show_progress)
	_show_progress()
	_skip_button.pressed.connect(_skip_update)
	_add_levels()
	_add_styles()
	%Nickname.text = GameSettings.nickname
	%Nickname.max_length = Nickname.MAX_LENGTH
	%Nickname.text_changed.connect(func(text: String) -> void: GameSettings.nickname = Nickname.clean(text))
	# Сохраняем, когда закончили писать.
	%Nickname.focus_exited.connect(GameSettings.save_file)
	%Nickname.text_submitted.connect(func(_text: String) -> void: _solo_button.grab_focus(true))
	_connect_sounds()

	_address.text = Network.address
	if Network.port != Network.DEFAULT_PORT:
		_address.text += ":%d" % Network.port
	%ServerButton.button_pressed = _address.text != Network.SERVER_ADDRESS
	_message.text = Network.message
	_version_label.text = "Версия " + Network.get_version()
	Network.wished_team = GameSettings.last_team
	_teams[Network.wished_team].button_pressed = true
	var last: int = _cards.find_custom(func(card: Button) -> bool: return card.mode == GameSettings.last_mode)
	_choose(_cards[maxi(last, 0)], true)
	# Enter сразу начинает игру, стрелками можно ходить по кнопкам.
	_solo_button.grab_focus(true)

	if not _has_read_arguments:
		_has_read_arguments = true
		_read_arguments()


func _process(delta: float) -> void:
	_time += delta
	# Картинка медленно плывёт, а мышь чуть сдвигает её, как в окне с глубиной.
	var mouse: Vector2 = (get_local_mouse_position() / size - Vector2(0.5, 0.5)).clampf(-0.5, 0.5)
	var drift := Vector2(sin(_time * 0.11), cos(_time * 0.09)) * 0.008
	for picture: TextureRect in [_picture, _next_picture]:
		picture.pivot_offset = size * 0.5
		picture.scale = Vector2.ONE * PICTURE_ZOOM
		picture.position = picture.position.lerp((drift - mouse * 0.03) * size, 1.0 - exp(-4.0 * delta))
	if GameSettings.map_style == StyleList.CHANGING and _card.mode != "arena":
		_view_left -= delta
		if _view_left <= 0.0:
			_view = (_view + 1) % StyleList.CHANGING
			_show_picture()
	if _updater and %UpdatePanel.visible:
		_update_bar.value = _updater.get_progress()
	if _loading_path:
		_watch_loading()


## Показывает режим: картинку, описание и нужные ему кнопки.
func _choose(card: Button, is_instant: bool = false) -> void:
	if card == _card:
		return
	_card = card
	card.button_pressed = true
	%Description.text = card.description
	_solo_button.text = "Против компьютера" if card.mode == "bases" else ("Играть одному" if card.has_online else "Играть")
	_solo_button.add_theme_font_size_override("font_size", 19 if card.mode == "bases" else 22)
	_join_button.visible = card.has_online
	# Место под строку остаётся, чтобы кнопки не прыгали.
	%OnlineRow.modulate.a = 1.0 if card.has_online else 0.0
	%ServerButton.disabled = not card.has_online
	_address.visible = card.has_online and %ServerButton.button_pressed
	%TeamRow.visible = card.mode == "bases"
	%LevelRow.modulate.a = 1.0 if card.mode != "arena" else 0.0
	%StyleRow.modulate.a = 1.0 if card.mode != "arena" else 0.0
	_show_picture(is_instant)


## Фон меню — выбранная карта в выбранном стиле. Плавно сменяет прежний.
func _show_picture(is_instant: bool = false) -> void:
	_view_left = VIEW_TIME
	var picture: Texture2D = _card.picture
	if _card.mode != "arena":
		if GameSettings.map_style != StyleList.CHANGING:
			_view = GameSettings.map_style
		picture = load(VIEWS % [_card.mode, _view])
	%Snow.visible = _card.mode != "arena" and _view == StyleList.SNOW
	if _fade:
		_fade.kill()
	if is_instant:
		_picture.texture = picture
		_next_picture.modulate.a = 0.0
		return
	if _next_picture.modulate.a > 0.5:
		_picture.texture = _next_picture.texture
	_next_picture.texture = picture
	_next_picture.modulate.a = 0.0
	_fade = create_tween()
	_fade.tween_property(_next_picture, "modulate:a", 1.0, 0.45)


## Кнопки сложности делаем по таблице: новый уровень появится сам.
func _add_levels() -> void:
	var group := ButtonGroup.new()
	for i in Difficulty.LEVELS.size():
		var button := Button.new()
		button.text = Difficulty.LEVELS[i].title
		button.tooltip_text = Difficulty.LEVELS[i].hint
		button.toggle_mode = true
		button.button_group = group
		button.add_theme_font_size_override("font_size", 14)
		button.pressed.connect(_set_level.bind(i))
		%LevelRow.add_child(button)
		_levels.append(button)
	_set_level(GameSettings.difficulty)


## Стиль карты каждый выбирает себе: на бой он не влияет.
func _add_styles() -> void:
	var group := ButtonGroup.new()
	for style: int in [StyleList.CHANGING, StyleList.SNOW, StyleList.WAR, StyleList.DESERT, StyleList.CITY]:
		var button := Button.new()
		button.text = StyleList.SHORT_TITLES[style]
		button.tooltip_text = StyleList.TITLES[style]
		button.toggle_mode = true
		button.button_group = group
		button.button_pressed = style == GameSettings.map_style
		button.add_theme_font_size_override("font_size", 14)
		button.pressed.connect(func() -> void:
			GameSettings.map_style = style
			_show_picture())
		%StyleRow.add_child(button)


func _set_level(level: int) -> void:
	Difficulty.level = level
	GameSettings.difficulty = level
	_levels[level].button_pressed = true


## Уровень и задания на кнопке справа сверху.
func _show_progress() -> void:
	Progress.load_file()
	%ProgressButton.text = "Уровень %d · %s\nЗадания дня: %d из %d" % [Progress.get_level(), Progress.get_title(), Progress.get_done_quests(), Progress.QUESTS_PER_DAY]
	%LevelBar.max_value = Progress.get_need(Progress.get_level())
	%LevelBar.value = Progress.get_level_xp()


func _set_team(team: int) -> void:
	Network.wished_team = team


func _connect_sounds() -> void:
	for button: Button in find_children("*", "Button", true, false):
		button.pressed.connect(%Click.play)
		button.mouse_entered.connect(%Hover.play)


func _check_for_update(url: String) -> void:
	Updater.clean_up()
	_updater = Updater.new()
	_updater.url = url
	_updater.update_found.connect(_on_update_found)
	_updater.finished.connect(_on_update_finished)
	add_child(_updater)
	_updater.run()


func _on_update_found(version: String) -> void:
	_update_label.text = "Скачиваем версию %s" % version
	_update_panel.show()


## Сюда попадаем, если обновлять нечего или не получилось:
## при удаче игра уже перезапускается.
func _on_update_finished(problem: String) -> void:
	_message.text = problem if problem else _message.text
	_skip_update()


func _skip_update() -> void:
	_update_panel.hide()
	if _updater:
		_updater.queue_free()
		_updater = null


func _play_solo() -> void:
	_set_mode(_card.mode)
	_open(Network.Mode.SOLO)


func _set_mode(mode: String) -> void:
	Network.is_defense = mode != "arena"
	Network.is_bases = mode == "bases"


func _join() -> void:
	# Адрес бывает с портом: 127.0.0.1:7777. Без порта берём обычный.
	var parts: PackedStringArray = _address.text.strip_edges().split(":")
	var port_text: String = parts[1] if parts.size() == 2 else str(Network.DEFAULT_PORT)
	if parts.size() > 2 or parts[0].is_empty() or not _is_port(port_text):
		_message.text = "Адрес должен быть таким: 127.0.0.1 или 127.0.0.1:7777"
		return
	Network.address = parts[0]
	Network.port = port_text.to_int()
	_set_mode(_card.mode if "--waves" not in OS.get_cmdline_user_args() else "arena")
	_open(Network.Mode.CLIENT)


## Ключи пишутся после «--», например: AIzen.exe --headless -- --server --port=7777
func _read_arguments() -> void:
	var arguments: PackedStringArray = OS.get_cmdline_user_args()
	# Старые волны на арене по сети: ключ нужен и серверу, и игрокам.
	Network.is_defense = "--waves" not in arguments
	Network.is_bases = "--bases" in arguments
	for argument: String in arguments:
		var value: String = argument.get_slice("=", 1)
		if argument.begins_with("--port="):
			if not _is_port(value):
				printerr("Неверный порт: ", value)
				get_tree().quit(1)
				return
			Network.port = value.to_int()
		elif argument.begins_with("--bind="):
			Network.bind_address = value
		elif argument.begins_with("--join="):
			Network.address = value
	var update_url: String = Updater.DEFAULT_URL
	for argument: String in arguments:
		if argument.begins_with("--update-url="):
			update_url = argument.trim_prefix("--update-url=")
	if "--server" in arguments:
		_open(Network.Mode.SERVER)
	elif Array(arguments).any(func(text: String) -> bool: return text.begins_with("--join=")):
		_open(Network.Mode.CLIENT)
	elif Updater.UPDATED_ARGUMENT in arguments:
		_message.text = "Игра обновлена до версии " + Network.get_version()
		# Прошлая версия ещё закрывается, её файл удалим чуть позже.
		get_tree().create_timer(3.0).timeout.connect(Updater.clean_up)
	elif Updater.is_supported():
		_check_for_update(update_url)


func _is_port(text: String) -> bool:
	return text.is_valid_int() and text.to_int() >= 1 and text.to_int() <= 65535


## Уровень загружается в стороне, поэтому полоска двигается, а меню не замирает.
func _open(mode: Network.Mode) -> void:
	if _loading_path:
		return
	Network.mode = mode
	Network.message = ""
	if mode == Network.Mode.SERVER:
		# Откладываем: меню нельзя убрать, пока выполняется его же код.
		Network.open_level.call_deferred(get_tree())
		return
	if _card:
		GameSettings.last_mode = _card.mode
		GameSettings.last_team = Network.wished_team
		GameSettings.save_file()
	# Обновление больше не ждём: иначе игра перезапустится посреди боя.
	_skip_update()
	%LoadingLabel.text = "Загрузка" if mode == Network.Mode.SOLO else "Загрузка, потом подключимся"
	%Tip.text = TIPS.pick_random()
	%LoadingBar.value = 0.0
	%Loading.show()
	_loading_path = LEVELS["bases" if Network.is_bases else ("defense" if Network.is_defense else "arena")]
	ResourceLoader.load_threaded_request(_loading_path)


func _watch_loading() -> void:
	var progress: Array = []
	var status: ResourceLoader.ThreadLoadStatus = ResourceLoader.load_threaded_get_status(_loading_path, progress)
	if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		%LoadingBar.value = progress[0]
		return
	%LoadingBar.value = 1.0
	if status != ResourceLoader.THREAD_LOAD_LOADED:
		_loading_path = ""
		%Loading.hide()
		Network.mode = Network.Mode.SOLO
		_message.text = "Не удалось загрузить уровень"
		return
	set_process(false)
	# Держим уровень в памяти, пока Network его не откроет.
	var level: Resource = ResourceLoader.load_threaded_get(_loading_path)
	set_meta("level", level)
	Network.open_level.call_deferred(get_tree())


## Кнопка показывает язык, на который переключит.
func _show_language() -> void:
	%LanguageButton.text = "English" if GameSettings.language == PhraseBook.RUSSIAN else "Русский"


func _switch_language() -> void:
	GameSettings.language = PhraseBook.ENGLISH if GameSettings.language == PhraseBook.RUSSIAN else PhraseBook.RUSSIAN
	PhraseBook.set_language(GameSettings.language)
	GameSettings.save_file()
	_show_language()
