class_name ProgressPanel
extends Control
## Экран «Прогресс» в главном меню: уровень, задания дня, рекорды,
## раскраски и оружие. Сами правила лежат в scripts/progress.gd.

const STAGE: PackedScene = preload("res://scenes/defense/model_stage.tscn")
const LOCKED := Color(0.38, 0.38, 0.38)

var _weapon: int = 0
## Раскраска, которую сейчас рассматриваем: она может быть ещё закрыта.
var _shown: int = 0
var _stage: ModelStage
var _paints: Array[Button] = []
var _weapons: Array[Button] = []

signal closed


func _ready() -> void:
	hide()
	%BackButton.pressed.connect(close)
	%WearButton.pressed.connect(_wear)
	%View.gui_input.connect(_on_view_input)
	var paint_group := ButtonGroup.new()
	for i in Paints.LIST.size():
		_paints.append(_add_card(%Paints, paint_group, _show_paint.bind(i), Vector2(138, 54)))
	var weapon_group := ButtonGroup.new()
	for i in HeroGear.WEAPONS.size():
		_weapons.append(_add_card(%Weapons, weapon_group, _show_weapon.bind(i), Vector2(104, 44)))


func open() -> void:
	Progress.load_file()
	show()
	_stage = STAGE.instantiate()
	%View.add_child(_stage)
	_shown = Progress.get_paint()
	_refresh()
	_show_model()
	%BackButton.grab_focus(true)


func close() -> void:
	if not visible:
		return
	hide()
	# Закрытый экран не должен занимать видеокарту.
	_stage.queue_free()
	Progress.save_file()
	closed.emit()


func _input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


func _add_card(parent: Node, group: ButtonGroup, action: Callable, card_size: Vector2) -> Button:
	var card := Button.new()
	card.custom_minimum_size = card_size
	card.toggle_mode = true
	card.button_group = group
	card.focus_mode = Control.FOCUS_NONE
	card.add_theme_font_size_override("font_size", 13)
	card.pressed.connect(action)
	parent.add_child(card)
	return card


func _refresh() -> void:
	var level: int = Progress.get_level()
	%Level.text = "Уровень %d" % level
	%Rank.text = Progress.get_title()
	%LevelBar.max_value = Progress.get_need(level)
	%LevelBar.value = Progress.get_level_xp()
	%LevelText.text = Progress.get_level_text()
	%Next.text = _get_next_reward(level)
	_fill_quests()
	_fill_records()
	for i in _paints.size():
		var is_open: bool = Progress.is_paint_open(i)
		var note: String = "надета" if i == Progress.get_paint() else ("открыта" if is_open else ("особая" if Paints.LIST[i].has("hint") else Paints.get_condition(i)))
		_paints[i].text = "%s\n%s" % [Paints.LIST[i].title, note]
		_paints[i].set_pressed_no_signal(i == _shown)
		_tint(_paints[i], is_open)
		_paint_edge(_paints[i], Paints.LIST[i].get("a", Color(0.314, 0.314, 0.314)), Paints.LIST[i].get("b", Color(0.6, 0.12, 0.1)))
	for i in _weapons.size():
		var id: String = HeroGear.WEAPON_IDS[i]
		var is_open: bool = Progress.is_weapon_open(id)
		_weapons[i].text = HeroGear.WEAPONS[i].title if is_open else "%s\nУровень %d" % [HeroGear.WEAPONS[i].title, Progress.WEAPON_LEVELS[id]]
		_weapons[i].set_pressed_no_signal(i == _weapon)
		_tint(_weapons[i], is_open)
	var can_wear: bool = Progress.is_paint_open(_shown)
	%WearButton.disabled = not can_wear or _shown == Progress.get_paint()
	%WearButton.text = "Надета" if _shown == Progress.get_paint() else ("Надеть на всё оружие" if can_wear else "Закрыто")
	%Condition.text = "" if can_wear else "Как открыть: " + Paints.get_condition(_shown)


func _tint(card: Button, is_open: bool) -> void:
	if is_open:
		card.remove_theme_color_override("font_color")
	else:
		card.add_theme_color_override("font_color", LOCKED)


## Две полоски слева показывают цвета раскраски.
func _paint_edge(card: Button, first: Color, second: Color) -> void:
	if card.get_child_count() > 0:
		return
	for i in 2:
		var strip := ColorRect.new()
		strip.color = [first, second][i]
		strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		strip.position = Vector2(5 + i * 6, 7)
		strip.size = Vector2(5, 40)
		card.add_child(strip)


func _get_next_reward(level: int) -> String:
	for next in range(level + 1, Progress.MAX_LEVEL + 1):
		var rewards: PackedStringArray = Progress.get_rewards(next)
		if rewards:
			return "На уровне %d: %s" % [next, ", ".join(rewards)]
	return "Все награды открыты"


func _fill_quests() -> void:
	for child: Node in %Quests.get_children():
		child.free()
	for id: String in Progress.quests:
		var quest: Array = Progress.QUESTS[id]
		var is_done: bool = Progress.is_quest_done(id)
		var title := Label.new()
		title.text = "%s%s" % ["✓ " if is_done else "", quest[0]]
		title.add_theme_font_size_override("font_size", 14)
		title.modulate = Color(0.5, 1.0, 0.6) if is_done else Color.WHITE
		var bar := ProgressBar.new()
		bar.custom_minimum_size = Vector2(0, 6)
		bar.show_percentage = false
		bar.max_value = quest[1]
		bar.value = Progress.quests[id]
		var note := Label.new()
		note.text = "%d из %d     +%d опыта" % [Progress.quests[id], quest[1], quest[2]]
		note.add_theme_font_size_override("font_size", 12)
		note.modulate.a = 0.7
		for part: Control in [title, bar, note]:
			%Quests.add_child(part)


func _fill_records() -> void:
	var lines: PackedStringArray = []
	for id: String in Progress.RECORDS:
		lines.append("%s: %d" % [Progress.RECORDS[id], Progress.get_stat(id)])
	%Records.text = "%s     %s\n%s     %s\n%s     %s" % Array(lines)
	lines.clear()
	for i in Difficulty.LEVELS.size():
		lines.append("%s %s" % [Difficulty.LEVELS[i].title, "★".repeat(Progress.stars[i]) + "☆".repeat(3 - Progress.stars[i])])
	%Stars.text = "%s     %s\n%s     %s\n%s" % Array(lines)


func _show_paint(index: int) -> void:
	_shown = index
	_refresh()
	_show_model()


func _show_weapon(index: int) -> void:
	_weapon = index
	_refresh()
	_show_model()


func _show_model() -> void:
	var model: Node3D = HeroGear.WEAPONS[_weapon].model.instantiate()
	Paints.apply(model, _shown)
	_stage.show_model(model, -1.1)
	%WeaponTitle.text = "%s — %s" % [HeroGear.WEAPONS[_weapon].title, Paints.LIST[_shown].title]


func _wear() -> void:
	Progress.paint = _shown
	Progress.save_file()
	_refresh()


func _on_view_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		_stage.drag(event.relative.x)
