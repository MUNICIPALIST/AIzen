extends Control
## Главное меню: игра в одиночку или подключение к серверу.
## При первом открытии проверяет, нет ли новой версии игры.
## Здесь же игра узнаёт, что её запустили как сервер (ключ --server).

@onready var _address: LineEdit = %Address
@onready var _message: Label = %Message
@onready var _solo_button: Button = %SoloButton
@onready var _join_button: Button = %JoinButton
@onready var _quit_button: Button = %QuitButton
@onready var _version_label: Label = %VersionLabel
@onready var _update_panel: Control = %UpdatePanel
@onready var _update_label: Label = %UpdateLabel
@onready var _update_bar: ProgressBar = %UpdateBar
@onready var _skip_button: Button = %SkipButton

## Ключи запуска читаем один раз, а не при каждом возврате в меню.
static var _has_read_arguments: bool = false

var _updater: Updater


func _ready() -> void:
	_solo_button.pressed.connect(_play_solo)
	%DefenseButton.pressed.connect(func() -> void: Network.open_defense.call_deferred(get_tree()))
	%BasesButton.pressed.connect(func() -> void: Network.open_defense.call_deferred(get_tree(), true))
	_join_button.pressed.connect(_join)
	%JoinBasesButton.pressed.connect(_join.bind(true))
	%TeamButton.pressed.connect(_change_team)
	_show_team()
	_quit_button.pressed.connect(get_tree().quit)
	%SettingsButton.pressed.connect(%SettingsPanel.open)
	%CreditsButton.pressed.connect(%CreditsPanel.show)
	_address.text_submitted.connect(func(_text: String) -> void: _join())
	_address.text = Network.address
	if Network.port != Network.DEFAULT_PORT:
		_address.text += ":%d" % Network.port
	_message.text = Network.message
	_version_label.text = "Версия " + Network.get_version()
	_skip_button.pressed.connect(_skip_update)
	set_process(false)
	if not _has_read_arguments:
		_has_read_arguments = true
		_read_arguments()


func _process(_delta: float) -> void:
	_update_bar.value = _updater.get_progress()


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
	set_process(true)


## Сюда попадаем, если обновлять нечего или не получилось:
## при удаче игра уже перезапускается.
func _on_update_finished(problem: String) -> void:
	_message.text = problem if problem else _message.text
	_skip_update()


func _skip_update() -> void:
	set_process(false)
	_update_panel.hide()
	_updater.queue_free()


func _play_solo() -> void:
	Network.is_defense = false
	_open(Network.Mode.SOLO)


## Любые, синие, красные — и снова любые.
func _change_team() -> void:
	Network.wished_team = wrapi(Network.wished_team + 1, -1, 2)
	_show_team()


func _show_team() -> void:
	var team: int = Network.wished_team
	%TeamButton.text = Team.NAMES[team].to_lower() if team >= 0 else "любые"
	%TeamButton.add_theme_color_override("font_color", Team.COLORS[team] if team >= 0 else Color.WHITE)


func _join(bases: bool = false) -> void:
	# Адрес бывает с портом: 127.0.0.1:7777. Без порта берём обычный.
	var parts: PackedStringArray = _address.text.strip_edges().split(":")
	var port_text: String = parts[1] if parts.size() == 2 else str(Network.DEFAULT_PORT)
	if parts.size() > 2 or parts[0].is_empty() or not _is_port(port_text):
		_message.text = "Адрес должен быть таким: 127.0.0.1 или 127.0.0.1:7777"
		return
	Network.address = parts[0]
	Network.port = port_text.to_int()
	Network.is_defense = "--waves" not in OS.get_cmdline_user_args()
	Network.is_bases = bases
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


func _open(mode: Network.Mode) -> void:
	Network.mode = mode
	Network.message = ""
	# Откладываем: меню нельзя убрать, пока выполняется его же код.
	Network.open_level.call_deferred(get_tree())
