class_name ServerBrowser
extends Control
## Окно «Серверы»: кто где играет, сколько мест занято и какая задержка.
## Наши серверы и этот компьютер в списке всегда, свои адреса игрок добавляет сам.

## Игрок выбрал сервер: куда, во что играть и за кого.
signal chosen(address: String, port: int, kind: String, team: int)

## Столько секунд между обновлениями списка.
const REFRESH_TIME: float = 4.0
const PIP: String = "●"
const EMPTY_PIP: String = "○"

## Адрес -> строка списка.
var _rows: Dictionary[String, Row] = {}
var _wait: float = 0.0
var _kind: String = "defense"
var _team: int = -1
var _selected: String = ""
var _kind_buttons: Dictionary[String, Button] = {}
var _team_buttons: Dictionary[int, Button] = {}


## Одна строка: сервер и то, что он про себя ответил.
class Row:
	var address: String
	var port: int
	var title: String
	var is_own: bool = false
	## Показывать, только если отвечает.
	var is_quiet: bool = false
	var info: Dictionary = {}
	var is_known: bool = false
	var query: ServerQuery
	var button: Button
	var labels: Array[Label] = []


func _ready() -> void:
	hide()
	%CloseButton.pressed.connect(hide)
	%RefreshButton.pressed.connect(_ask_all)
	%AddButton.pressed.connect(_add_own)
	%NewAddress.text_submitted.connect(func(_text: String) -> void: _add_own())
	%EnterButton.pressed.connect(_enter)
	%ForgetButton.pressed.connect(_forget)
	var group := ButtonGroup.new()
	for kind: String in Network.KINDS:
		if not Network.KINDS[kind].is_online:
			continue
		var button: Button = _make_choice(Network.KINDS[kind].title, group, %KindRow)
		button.pressed.connect(_set_kind.bind(kind))
		_kind_buttons[kind] = button
	var teams := ButtonGroup.new()
	for team in range(-1, Team.NAMES.size()):
		var button: Button = _make_choice("Любая" if team < 0 else Team.NAMES[team], teams, %TeamRow)
		if team >= 0:
			button.add_theme_color_override("font_color", Team.COLORS[team].lightened(0.3))
		button.pressed.connect(_set_team.bind(team))
		_team_buttons[team] = button


func _make_choice(text: String, group: ButtonGroup, parent: Control) -> Button:
	var button := Button.new()
	button.text = text
	button.theme_type_variation = &"Slot"
	button.toggle_mode = true
	button.button_group = group
	button.add_theme_font_size_override("font_size", 15)
	parent.add_child(button)
	return button


func open(kind: String) -> void:
	show()
	_set_kind(kind if _kind_buttons.has(kind) else "defense")
	_set_team(Network.wished_team)
	_fill()
	_ask_all()
	%EnterButton.grab_focus(true)


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		hide()
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if not visible:
		return
	_wait -= delta
	if _wait <= 0.0:
		_ask_all()


# --- Список ---

func _fill() -> void:
	for server: Array in Network.SERVERS:
		_add_row(server[0], server[1], server[2], false, server[3])
	_add_row("127.0.0.1", Network.DEFAULT_PORT, "Этот компьютер", false, true)
	for text: String in GameSettings.servers:
		var parts: PackedStringArray = split_address(text)
		if parts:
			_add_row(parts[0], parts[1].to_int(), text, true, false)
	if not _rows.has(_selected):
		_select(_rows.keys()[0])


func _add_row(address: String, port: int, title: String, is_own: bool, is_quiet: bool) -> void:
	var key: String = "%s:%d" % [address, port]
	if _rows.has(key):
		return
	var row := Row.new()
	row.address = address
	row.port = port
	row.title = title
	row.is_own = is_own
	row.is_quiet = is_quiet
	row.button = Button.new()
	row.button.toggle_mode = true
	row.button.theme_type_variation = &"Slot"
	row.button.custom_minimum_size = Vector2(0, 58)
	row.button.visible = not is_quiet
	row.button.pressed.connect(_select.bind(key))
	row.button.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.double_click and event.button_index == MOUSE_BUTTON_LEFT:
			_enter())
	var line := HBoxContainer.new()
	line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 12)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_theme_constant_override("separation", 14)
	row.button.add_child(line)
	# Название, что там идёт, игроки, задержка.
	for width: float in [210.0, 260.0, 0.0, 74.0]:
		var label := Label.new()
		label.custom_minimum_size.x = width
		label.size_flags_vertical = Control.SIZE_FILL
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.clip_text = true
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.add_theme_font_size_override("font_size", 15)
		if width == 0.0:
			label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(label)
		row.labels.append(label)
	row.labels[0].add_theme_font_size_override("font_size", 17)
	row.labels[3].horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.query = ServerQuery.new()
	row.query.answered.connect(_on_answered.bind(key))
	add_child(row.query)
	%List.add_child(row.button)
	_rows[key] = row
	_show_row(row)


func _ask_all() -> void:
	_wait = REFRESH_TIME
	for key: String in _rows:
		_rows[key].query.ask(_rows[key].address, _rows[key].port)


func _on_answered(info: Dictionary, key: String) -> void:
	if not _rows.has(key):
		return
	var row: Row = _rows[key]
	row.info = info
	row.is_known = true
	row.button.visible = not row.is_quiet or not info.is_empty()
	_show_row(row)
	if key == _selected:
		_show_choice()


func _show_row(row: Row) -> void:
	row.labels[0].text = row.title
	if row.info.is_empty():
		row.labels[1].text = "Не отвечает" if row.is_known else "Спрашиваем..."
		row.labels[2].text = ""
		row.labels[3].text = "—"
		row.button.modulate.a = 0.55 if row.is_known else 0.8
		return
	row.button.modulate.a = 1.0
	var names: Array = row.info.names
	row.labels[1].text = get_state_text(row.info)
	row.labels[2].text = "%s  %d / %d%s" % [PIP.repeat(names.size()) + EMPTY_PIP.repeat(Network.MAX_PLAYERS - names.size()), names.size(), Network.MAX_PLAYERS, "\n" + ", ".join(names) if names else ""]
	row.labels[2].add_theme_color_override("font_color", Color(1.0, 0.5, 0.4) if names.size() >= Network.MAX_PLAYERS else (Color(0.55, 1.0, 0.6) if names else Color(0.75, 0.82, 0.9)))
	row.labels[3].text = tr("%d мс") % row.info.ping
	row.labels[3].add_theme_color_override("font_color", Color(0.55, 1.0, 0.6) if row.info.ping < 80 else (Color(1.0, 0.85, 0.4) if row.info.ping < 160 else Color(1.0, 0.5, 0.4)))


## Что сейчас на сервере, словами.
static func get_state_text(info: Dictionary) -> String:
	var server := TranslationServer
	if info.names.is_empty():
		return server.translate("Свободен: режим выбираешь ты")
	var state: String = server.translate(Network.KINDS[info.kind].title) + "\n"
	if Network.KINDS[info.kind].is_versus:
		return state + "%d:%02d" % [info.time / 60, info.time % 60]
	return state + server.translate("Волна %d · %s") % [info.wave, server.translate(Difficulty.LEVELS[info.level].title)]


# --- Выбор ---

func _select(key: String) -> void:
	_selected = key
	for other: String in _rows:
		_rows[other].button.set_pressed_no_signal(other == key)
	_show_choice()


## Снизу — что можно выбрать на этом сервере и пустит ли он.
func _show_choice() -> void:
	var row: Row = _rows[_selected]
	var is_busy: bool = not row.info.is_empty() and not row.info.names.is_empty()
	var kind: String = row.info.kind if is_busy else _kind
	for id: String in _kind_buttons:
		_kind_buttons[id].disabled = is_busy
		_kind_buttons[id].set_pressed_no_signal(id == kind)
	%TeamRow.visible = Network.KINDS[kind].is_versus
	for team: int in _team_buttons:
		_team_buttons[team].visible = team < Network.KINDS[kind].teams
	%ForgetButton.visible = row.is_own
	var problem: String = ""
	if row.is_known and row.info.is_empty():
		problem = "Сервер не отвечает"
	elif row.info and row.info.protocol != Network.PROTOCOL:
		problem = "На сервере другая версия игры"
	elif row.info and row.info.names.size() >= Network.MAX_PLAYERS:
		problem = "Мест нет"
	%EnterButton.disabled = problem != ""
	%Problem.text = problem if problem else ("Там уже играют: войдёшь к ним" if is_busy else "Ты будешь первым: выбери режим")


func _set_kind(kind: String) -> void:
	_kind = kind
	if _rows.has(_selected):
		_show_choice()


func _set_team(team: int) -> void:
	_team = team
	_team_buttons[team].set_pressed_no_signal(true)


func _enter() -> void:
	if %EnterButton.disabled:
		return
	var row: Row = _rows[_selected]
	var kind: String = row.info.kind if row.info and row.info.names else _kind
	hide()
	chosen.emit(row.address, row.port, kind, _team if _team < Network.KINDS[kind].teams else -1)


# --- Свои адреса ---

## «адрес» или «адрес:порт». Пустой массив — написано неправильно.
static func split_address(text: String) -> PackedStringArray:
	var parts: PackedStringArray = text.strip_edges().split(":")
	if parts.size() > 2 or parts[0].is_empty() or " " in parts[0]:
		return []
	var port: String = parts[1] if parts.size() == 2 else str(Network.DEFAULT_PORT)
	if not port.is_valid_int() or port.to_int() < 1 or port.to_int() > 65535:
		return []
	return [parts[0], port]


func _add_own() -> void:
	var parts: PackedStringArray = split_address(%NewAddress.text)
	if parts.is_empty():
		%Problem.text = "Адрес должен быть таким: 127.0.0.1 или 127.0.0.1:7777"
		return
	var key: String = "%s:%s" % [parts[0], parts[1]]
	if not _rows.has(key):
		GameSettings.servers.append(key)
		GameSettings.save_file()
		_add_row(parts[0], parts[1].to_int(), key, true, false)
	_rows[key].button.show()
	%NewAddress.clear()
	_select(key)
	_ask_all()


func _forget() -> void:
	var row: Row = _rows[_selected]
	GameSettings.servers.erase(_selected)
	GameSettings.save_file()
	row.button.queue_free()
	row.query.queue_free()
	_rows.erase(_selected)
	_select(_rows.keys()[0])
