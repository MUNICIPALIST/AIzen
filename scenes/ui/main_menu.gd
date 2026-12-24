extends Control
## Главное меню: игра в одиночку или подключение к серверу.
## Здесь же игра узнаёт, что её запустили как сервер (ключ --server).

@onready var _address: LineEdit = %Address
@onready var _message: Label = %Message
@onready var _solo_button: Button = %SoloButton
@onready var _join_button: Button = %JoinButton
@onready var _quit_button: Button = %QuitButton

## Ключи запуска читаем один раз, а не при каждом возврате в меню.
static var _has_read_arguments: bool = false


func _ready() -> void:
	_solo_button.pressed.connect(_play_solo)
	_join_button.pressed.connect(_join)
	_quit_button.pressed.connect(get_tree().quit)
	_address.text_submitted.connect(func(_text: String) -> void: _join())
	_address.text = Network.address
	if Network.port != Network.DEFAULT_PORT:
		_address.text += ":%d" % Network.port
	_message.text = Network.message
	if not _has_read_arguments:
		_has_read_arguments = true
		_read_arguments()


func _play_solo() -> void:
	_open(Network.Mode.SOLO)


func _join() -> void:
	# Адрес бывает с портом: 127.0.0.1:7777. Без порта берём обычный.
	var parts: PackedStringArray = _address.text.strip_edges().split(":")
	var port_text: String = parts[1] if parts.size() == 2 else str(Network.DEFAULT_PORT)
	if parts.size() > 2 or parts[0].is_empty() or not _is_port(port_text):
		_message.text = "Адрес должен быть таким: 127.0.0.1 или 127.0.0.1:7777"
		return
	Network.address = parts[0]
	Network.port = port_text.to_int()
	_open(Network.Mode.CLIENT)


## Ключи пишутся после «--», например: AIzen.exe --headless -- --server --port=7777
func _read_arguments() -> void:
	var arguments: PackedStringArray = OS.get_cmdline_user_args()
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
	if "--server" in arguments:
		_open(Network.Mode.SERVER)
	elif Array(arguments).any(func(text: String) -> bool: return text.begins_with("--join=")):
		_open(Network.Mode.CLIENT)


func _is_port(text: String) -> bool:
	return text.is_valid_int() and text.to_int() >= 1 and text.to_int() <= 65535


func _open(mode: Network.Mode) -> void:
	Network.mode = mode
	Network.message = ""
	# Откладываем: меню нельзя убрать, пока выполняется его же код.
	Network.open_level.call_deferred(get_tree())
