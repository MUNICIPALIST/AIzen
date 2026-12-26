class_name ArmyPanel
extends CanvasLayer
## Покупка армии в режимах «Две базы» и «Четыре базы». У командира — клавиши 5–9, у героя
## с Alt: без него те же цифры меняют оружие. C меняет путь, у героя тоже с Alt. Вверху — здоровье
## чужих баз, точки и часы.
## Y, U, I — приказы армии: в атаку, защищать базу, ко мне (у командира — к курсору).

@export var waves: BasesMatch
@export var commander: Commander

const ORDERS: Dictionary[String, String] = {"order_attack": "Y  В атаку", "order_defend": "U  Защищать базу", "order_gather": "I  Ко мне"}

var _lane: int = 0
var _order_buttons: Array[Button] = []
var _buttons: Dictionary[String, Button] = {}
## Соперники: номер команды, её надпись и полоска.
var _foes: Dictionary[int, Array] = {}
var _posts: Array[Label] = []

@onready var _hero: Player = Player.find_local(get_tree())


func _ready() -> void:
	add_to_group("player_ui")
	HudLayout.bind("base", [%FoeLabel, %FoeBar])
	HudLayout.bind("money", [%Clock])
	HudLayout.bind("army", [$Box])
	for kind: String in BasesMatch.UNITS:
		var button := Button.new()
		button.theme_type_variation = &"Chip"
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.focus_mode = Control.FOCUS_NONE
		button.add_theme_font_size_override("font_size", 14)
		button.pressed.connect(_buy.bind(kind))
		%Units.add_child(button)
		_buttons[kind] = button
	%LaneButton.pressed.connect(_change_lane)
	for action: String in ORDERS:
		var button := Button.new()
		button.theme_type_variation = &"Chip"
		button.toggle_mode = true
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.focus_mode = Control.FOCUS_NONE
		button.add_theme_font_size_override("font_size", 14)
		button.pressed.connect(_order.bind(_order_buttons.size()))
		button.text = ORDERS[action]
		%Orders.add_child(button)
		_order_buttons.append(button)
	waves.buy_refused.connect(%DenySound.play)
	if _hero:
		watch(_hero)


## Наш герой вошёл в игру: теперь известно, за кого играем.
func watch(hero: Player) -> void:
	_hero = hero
	_show_foes()
	%TeamLabel.text = ["Ты за синих", "Ты за красных", "Ты за зелёных", "Ты за жёлтых"][hero.team]
	%TeamLabel.modulate = Team.COLORS[hero.team]


## По полоске на соперника. На четырёх базах их три, и у каждой цвет команды.
func _show_foes() -> void:
	for team: int in _foes:
		for part: Control in _foes[team]:
			if part != %FoeLabel and part != %FoeBar:
				part.queue_free()
	_foes.clear()
	var teams: Array = range(waves.get_cores().size()).filter(func(team: int) -> bool: return team != _hero.team)
	# По кругу: слева сосед слева, посередине дальний, справа сосед справа.
	teams.sort_custom(func(a: int, b: int) -> bool: return posmod(a - _hero.team, 4) > posmod(b - _hero.team, 4))
	if teams.size() == 1:
		_foes[teams[0]] = [%FoeLabel, %FoeBar]
		return
	%FoeLabel.hide()
	%FoeBar.hide()
	for i in teams.size():
		var parts: Array = []
		for sample: Control in [%FoeLabel, %FoeBar]:
			var part: Control = sample.duplicate()
			part.unique_name_in_owner = false
			part.show()
			part.offset_left = (i - 1) * 168.0 - 78.0
			part.offset_right = part.offset_left + 156.0
			add_child(part)
			parts.append(part)
		var fill := StyleBoxFlat.new()
		fill.bg_color = Team.COLORS[teams[i]]
		parts[1].add_theme_stylebox_override("fill", fill)
		parts[0].add_theme_font_size_override("font_size", 14)
		_foes[teams[i]] = parts
		HudLayout.bind("base", parts)
	for i in waves.posts.size():
		var label := Label.new()
		label.anchor_left = 0.5
		label.anchor_right = 0.5
		label.offset_left = (i - 2) * 34.0 - 15.0
		label.offset_right = label.offset_left + 30.0
		label.offset_top = 124.0
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_font_size_override("font_size", 17)
		label.add_theme_constant_override("outline_size", 6)
		label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
		label.text = waves.posts[i].letter
		add_child(label)
		_posts.append(label)
	HudLayout.bind("base", _posts)


func _update_foes() -> void:
	for team: int in _foes:
		var health: Health = waves.get_core(team).health
		_foes[team][1].max_value = health.maximum
		_foes[team][1].value = health.current
		if _foes.size() == 1:
			_foes[team][0].text = "База врага: %d%s" % [health.current, " (компьютер)" if waves.is_bot(team) else ""]
		else:
			_foes[team][0].text = "%s: %d" % [tr(Team.NAMES[team]), health.current] if health.is_alive() else tr(Team.NAMES[team]) + " ✕"
	for i in _posts.size():
		var post: Outpost = waves.posts[i]
		_posts[i].modulate = Team.COLORS[post.taker] if post.progress > 0.0 and fmod(Time.get_ticks_msec() * 0.001, 0.6) < 0.3 else post.get_color()


## Открыт ли магазин, верстак или прокачка. Тогда лишние панели прячем,
## иначе они рисуются поверх окна.
static func is_window_open(tree: SceneTree) -> bool:
	for window: Control in tree.get_nodes_in_group("menu_window"):
		if window.is_visible_in_tree():
			return true
	return false


func _process(_delta: float) -> void:
	visible = not is_window_open(get_tree())
	if _hero == null:
		return
	_update_foes()
	var left: int = waves.get_time_left()
	%Clock.text = "%d:%02d" % [left / 60, left % 60] if left > 0 else "Базы рушатся!"
	var size: int = waves.get_army_size(_hero.team)
	%Army.text = "Армия: %d из %d" % [size, BasesMatch.get_army_limit()]
	%Free.text = "Свой отряд через %d с" % waves.get_seconds_to_wave()
	# Кнопки бойцов нужны командиру, а герою — пока он держит Alt.
	var is_buying: bool = commander.mode == Commander.Mode.COMMAND or Input.is_key_pressed(KEY_ALT) or HudLayout.is_full
	%LaneButton.visible = is_buying
	%Units.visible = is_buying
	%Orders.visible = is_buying
	for i in _order_buttons.size():
		_order_buttons[i].set_pressed_no_signal(_hero.team < waves.orders.size() and waves.orders[_hero.team] == i)
	_order_buttons[BasesMatch.Order.GATHER].text = "I  К курсору" if commander.mode == Commander.Mode.COMMAND else ORDERS.order_gather
	%TeamLabel.visible = HudLayout.is_full
	%Free.visible = HudLayout.is_full
	if not HudLayout.is_full:
		%Army.text = "Армия %d/%d  ·  отряд через %d с" % [size, BasesMatch.get_army_limit(), waves.get_seconds_to_wave()]
	var prefix: String = "" if commander.mode == Commander.Mode.COMMAND else "Alt+"
	%LaneButton.text = "%sC  Путь: %s" % [prefix, waves.get_lane_names()[_lane]]
	var number: int = 5
	for kind: String in _buttons:
		var unit: Array = BasesMatch.UNITS[kind]
		_buttons[kind].text = "%s%d  %s%s: %d" % [prefix, number, tr(unit[0]), " ×%d" % unit[1] if unit[1] > 1 else "", unit[2]]
		number += 1
		var wait: int = waves.get_unlock_left(kind)
		if wait > 0:
			_buttons[kind].text += tr("  ·  через %d с") % wait
		_buttons[kind].disabled = wait > 0 or waves.credits < unit[2] or size + unit[1] > BasesMatch.get_army_limit()


func _unhandled_input(event: InputEvent) -> void:
	if _hero == null or not commander.is_controlled():
		return
	for i in ORDERS.size():
		if event.is_action_pressed(ORDERS.keys()[i]):
			_order(i)
			return
	if commander.mode != Commander.Mode.COMMAND and not (event is InputEventKey and event.alt_pressed):
		return
	if event.is_action_pressed("lane"):
		_change_lane()
	for i in _buttons.size():
		if event.is_action_pressed("unit_%d" % (i + 1)):
			_buy(_buttons.keys()[i])


## Приказ виден сразу по подсвеченной кнопке, а у героя — короткой строкой.
func _order(order: int) -> void:
	var is_above: bool = commander.mode == Commander.Mode.COMMAND
	waves.request_order(order, commander.get_pointed_place() if is_above else _hero.global_position, not is_above)
	get_tree().call_group("player_ui", "show_news", ["Армия идёт в атаку", "Армия защищает базу", "Армия собирается"][order])
	%BuySound.play()


func _change_lane() -> void:
	_lane = (_lane + 1) % waves.get_lane_names().size()


func _buy(kind: String) -> void:
	if _buttons[kind].disabled:
		%DenySound.play()
		return
	waves.request_units(kind, _lane)
	%BuySound.play()
