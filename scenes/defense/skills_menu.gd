class_name SkillsMenu
extends CanvasLayer
## Окно прокачки (T): вкладки с навыками за очки и вкладка выбора способности.
## Открывается и героем, и из режима командира. Бой при этом не останавливается.
## Очки у каждого свои: их дают за всё, что заработала команда.

@export var waves: DefenseWaves
@export var commander: Commander

## Навык -> его строка: точки ступеней, значение, кнопки «Улучшить» и «Макс.».
var _rows: Dictionary[String, Array] = {}
var _cards: Dictionary[HeroAbilities.Kind, Button] = {}
## Вкладка -> кнопка «до максимума» под её списком.
var _fill_buttons: Dictionary[String, Button] = {}
## Вкладка -> её кнопка и содержимое.
var _tabs: Dictionary[String, Array] = {}

const ABILITY_TAB: String = "Способность Q"

## В сетевой игре герой появляется не сразу.
@onready var _hero: Player = Player.find_local(get_tree())


func _ready() -> void:
	add_to_group("player_ui")
	%Window.hide()
	%Window.add_to_group("menu_window")
	for group: String in HeroSkills.GROUPS:
		_add_group(group)
	_add_tab(ABILITY_TAB, %Right)
	_show_tab(ABILITY_TAB)
	for kind: HeroAbilities.Kind in HeroAbilities.TITLES:
		_add_card(kind)
	waves.skill_learned.connect(func(_id: String) -> void: %LearnSound.play())
	waves.all_waves_cleared.connect(close)
	waves.team_defeated.connect(close)
	waves.match_restarted.connect(_on_match_restarted)
	%CloseButton.pressed.connect(close)
	%LearnAllButton.pressed.connect(waves.request_all_skills)
	commander.get_node("%SkillsButton").pressed.connect(open)
	if _hero:
		watch(_hero)


## Наш герой вошёл в игру.
func watch(hero: Player) -> void:
	_hero = hero
	_hero.abilities.is_enabled = true


func _process(_delta: float) -> void:
	if _hero == null:
		return
	var points: int = waves.get_free_points(_hero)
	(commander.get_node("%SkillsButton") as Button).text = "T  Прокачка (%d)" % points if points > 0 else "T  Прокачка"
	if %Window.visible:
		_update(points)


## Окно ловит Esc раньше меню паузы.
func _input(event: InputEvent) -> void:
	if not %Window.visible:
		return
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("skills") or event.is_action_pressed("commander"):
		close()
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("skills") and commander.is_controlled() and commander.mode < Commander.Mode.TURRET:
		open()


func open() -> void:
	if _hero == null or waves.outcome != WaveManager.Outcome.NONE:
		return
	%Window.show()
	commander.set_controlled(false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_update(waves.get_free_points(_hero))


func close() -> void:
	if not %Window.visible:
		return
	%Window.hide()
	if waves.outcome == WaveManager.Outcome.NONE:
		commander.set_controlled(true)


## Новый сетевой бой начинается без прокачки.
func _on_match_restarted() -> void:
	if waves.is_endless or _hero == null:
		return
	_hero.skills.clear()
	_hero.apply_skills()
	_hero.abilities.reset()


func _add_group(group: String) -> void:
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 6)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# Длинный список прокручивается, а кнопка «до максимума» всегда на виду под ним.
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 358)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.add_child(list)
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 8)
	page.add_child(scroll)
	%Pages.add_child(page)
	_add_tab(group, page)
	for id: String in HeroSkills.GROUPS[group]:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var texts: Array = []
		for width: float in [260.0, 100.0, 230.0]:
			var label := Label.new()
			label.custom_minimum_size.x = width
			label.add_theme_font_size_override("font_size", 16)
			row.add_child(label)
			texts.append(label)
		texts[0].text = HeroSkills.SKILLS[id][0]
		texts[1].add_theme_color_override("font_color", Color(1.0, 0.82, 0.3))
		var button := Button.new()
		button.text = "Улучшить"
		button.custom_minimum_size = Vector2(120, 32)
		button.focus_mode = Control.FOCUS_NONE
		button.pressed.connect(waves.request_skill.bind(id))
		row.add_child(button)
		var most := Button.new()
		most.text = "Макс."
		most.custom_minimum_size = Vector2(80, 32)
		most.focus_mode = Control.FOCUS_NONE
		most.add_theme_color_override("font_color", Color(1.0, 0.85, 0.3))
		most.pressed.connect(waves.request_skills_max.bind([id]))
		row.add_child(most)
		list.add_child(row)
		_rows[id] = [texts[1], texts[2], button, most]
	var fill := Button.new()
	fill.custom_minimum_size = Vector2(0, 40)
	fill.focus_mode = Control.FOCUS_NONE
	fill.add_theme_font_size_override("font_size", 17)
	fill.add_theme_color_override("font_color", Color(1.0, 0.85, 0.3))
	fill.pressed.connect(waves.request_skills_max.bind(HeroSkills.GROUPS[group]))
	var frame := StyleBoxFlat.new()
	frame.bg_color = Color(0.3, 0.21, 0.05, 0.9)
	frame.border_color = Color(1.0, 0.8, 0.3, 0.9)
	frame.set_border_width_all(2)
	frame.set_corner_radius_all(6)
	fill.add_theme_stylebox_override("normal", frame)
	page.add_child(fill)
	_fill_buttons[group] = fill


func _add_tab(title: String, page: Control) -> void:
	var tab := Button.new()
	tab.text = title
	tab.toggle_mode = true
	tab.focus_mode = Control.FOCUS_NONE
	tab.custom_minimum_size = Vector2(125, 36)
	tab.pressed.connect(_show_tab.bind(title))
	%Tabs.add_child(tab)
	_tabs[title] = [tab, page]


func _show_tab(title: String) -> void:
	for other: String in _tabs:
		(_tabs[other][0] as Button).set_pressed_no_signal(other == title)
		(_tabs[other][1] as Control).visible = other == title


func _add_card(kind: HeroAbilities.Kind) -> void:
	var card := Button.new()
	card.custom_minimum_size = Vector2(405, 50)
	card.alignment = HORIZONTAL_ALIGNMENT_LEFT
	card.focus_mode = Control.FOCUS_NONE
	card.toggle_mode = true
	card.clip_text = true
	card.text = "%s\n%s" % [HeroAbilities.TITLES[kind], HeroAbilities.HINTS[kind]]
	card.add_theme_font_size_override("font_size", 13)
	card.add_theme_color_override("font_pressed_color", HeroAbilities.COLORS[kind].lightened(0.3))
	card.pressed.connect(func() -> void: _hero.abilities.select(kind))
	%Abilities.add_child(card)
	_cards[kind] = card


func _update(points: int) -> void:
	%Points.text = "Очки прокачки: %d" % points
	%NextPoint.text = "Следующее очко через %d кредитов заработка команды" % (HeroSkills.POINT_PRICE - waves.earned % HeroSkills.POINT_PRICE)
	%LearnAllButton.disabled = points <= 0 or _rows.keys().all(func(id: String) -> bool: return _hero.skills.get(id, 0) >= HeroSkills.get_max(id))
	for id: String in _rows:
		var rank: int = _hero.skills.get(id, 0)
		var maximum: int = HeroSkills.get_max(id)
		_rows[id][0].text = "●".repeat(rank) + "○".repeat(maximum - rank)
		var now: String = HeroSkills.describe(id, rank)
		_rows[id][1].text = now if rank == maximum else "%s → %s" % [now, HeroSkills.describe(id, rank + 1)]
		_rows[id][2].disabled = rank == maximum or points <= 0
		_rows[id][2].text = "Готово" if rank == maximum else "Улучшить"
		_rows[id][3].disabled = _rows[id][2].disabled
	for group: String in _fill_buttons:
		var is_full: bool = HeroSkills.GROUPS[group].all(func(id: String) -> bool: return _hero.skills.get(id, 0) >= HeroSkills.get_max(id))
		_fill_buttons[group].disabled = is_full or points <= 0
		_fill_buttons[group].text = "Вкладка вкачана полностью" if is_full else "Вкачать вкладку до максимума"
	for kind: HeroAbilities.Kind in _cards:
		_cards[kind].set_pressed_no_signal(kind == _hero.abilities.selected)
	%AbilityTitle.text = "Одна на выбор, менять можно в любой момент. Перезарядка %d с" % HeroSkills.get_cooldown(_hero.skills)
