extends Control
## Окно «Сохранённые бои»: выбрать бой и продолжить его или удалить.

signal chosen(state: Dictionary)
## Список стал другим: главному меню пора обновить кнопку.
signal changed

## Показываем бои только выбранного режима.
var _kind: String = "defense"
var _saves: Array[Dictionary] = []
var _index: int = 0
## Удаление нужно подтвердить вторым нажатием.
var _is_sure: bool = false


func _ready() -> void:
	hide()
	%CloseButton.pressed.connect(hide)
	%EnterButton.pressed.connect(_enter)
	%RemoveButton.pressed.connect(_remove)


func open(kind: String) -> void:
	_kind = kind
	show()
	_fill()
	%EnterButton.grab_focus(true)


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		hide()
		get_viewport().set_input_as_handled()


func _fill() -> void:
	_saves = Saves.get_list(_kind)
	for old: Node in %List.get_children():
		old.free()
	var group := ButtonGroup.new()
	for i in _saves.size():
		var button := Button.new()
		button.toggle_mode = true
		button.button_group = group
		button.custom_minimum_size = Vector2(0, 58)
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		button.text = _describe(_saves[i])
		button.pressed.connect(_select.bind(i))
		button.gui_input.connect(func(event: InputEvent) -> void:
			if event is InputEventMouseButton and event.double_click and event.button_index == MOUSE_BUTTON_LEFT:
				_enter())
		%List.add_child(button)
	if _saves.is_empty():
		hide()
		return
	_select(0)
	%List.get_child(0).button_pressed = true


func _describe(state: Dictionary) -> String:
	var level: Dictionary = Difficulty.LEVELS[clampi(state.difficulty, 0, Difficulty.LEVELS.size() - 1)]
	var shift: int = Time.get_time_zone_from_system().bias * 60
	var time: Dictionary = Time.get_datetime_dict_from_unix_time(int(state.time) + shift)
	var first: String = tr("Волна %d") % (state.wave + 1) + "   ·   " + tr(level.title)
	var second: String = tr("База: %d%%   Башен: %d   Кредиты: %d") % [roundi(100.0 * state.core[0] / maxi(state.core[1], 1)), state.towers.size(), state.credits]
	return "%s\n%s   ·   %02d.%02d %02d:%02d" % [first, second, time.day, time.month, time.hour, time.minute]


func _select(index: int) -> void:
	_index = index
	_set_sure(false)


func _set_sure(value: bool) -> void:
	_is_sure = value
	%RemoveButton.text = "Точно удалить?" if value else "Удалить"
	%Hint.text = "Вернуть удалённый бой нельзя" if value else "Игра сохраняет бой сама: перед каждой волной и при выходе"


func _enter() -> void:
	if _index < _saves.size():
		hide()
		chosen.emit(_saves[_index])


func _remove() -> void:
	if not _is_sure:
		_set_sure(true)
		return
	Saves.remove(_saves[_index].id)
	_fill()
	changed.emit()
