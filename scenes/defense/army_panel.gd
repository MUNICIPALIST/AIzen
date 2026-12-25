class_name ArmyPanel
extends CanvasLayer
## Покупка армии в режиме «Две базы». У командира — клавиши 5–9, у героя
## с Alt: без него те же цифры меняют оружие. C меняет путь, у героя тоже с Alt. Вверху — здоровье чужой базы и часы.

@export var waves: BasesMatch
@export var commander: Commander

var _lane: int = 0
var _buttons: Dictionary[String, Button] = {}
var _foe_core: Structure

@onready var _hero: Player = Player.find_local(get_tree())


func _ready() -> void:
	add_to_group("player_ui")
	HudLayout.bind("base", [%FoeLabel, %FoeBar])
	HudLayout.bind("money", [%Clock])
	HudLayout.bind("army", [$Box])
	for kind: String in BasesMatch.UNITS:
		var button := Button.new()
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.focus_mode = Control.FOCUS_NONE
		button.add_theme_font_size_override("font_size", 14)
		button.pressed.connect(_buy.bind(kind))
		%Units.add_child(button)
		_buttons[kind] = button
	%LaneButton.pressed.connect(_change_lane)
	waves.buy_refused.connect(%DenySound.play)
	if _hero:
		watch(_hero)


## Наш герой вошёл в игру: теперь известно, за кого играем.
func watch(hero: Player) -> void:
	_hero = hero
	_foe_core = waves.get_core(Team.other(hero.team))
	%TeamLabel.text = "Ты за красных" if hero.team == Team.RED else "Ты за синих"
	%TeamLabel.modulate = Team.COLORS[hero.team]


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
	%FoeBar.max_value = _foe_core.health.maximum
	%FoeBar.value = _foe_core.health.current
	%FoeLabel.text = "База врага: %d%s" % [_foe_core.health.current, " (компьютер)" if waves.is_bot(Team.other(_hero.team)) else ""]
	var left: int = waves.get_time_left()
	%Clock.text = "%d:%02d" % [left / 60, left % 60] if left > 0 else "Базы рушатся!"
	var size: int = waves.get_army_size(_hero.team)
	%Army.text = "Армия: %d из %d" % [size, BasesMatch.ARMY_LIMIT]
	%Free.text = "Свой отряд через %d с" % waves.get_seconds_to_wave()
	# Кнопки бойцов нужны командиру, а герою — пока он держит Alt.
	var is_buying: bool = commander.mode == Commander.Mode.COMMAND or Input.is_key_pressed(KEY_ALT) or HudLayout.is_full
	%LaneButton.visible = is_buying
	%Units.visible = is_buying
	%TeamLabel.visible = HudLayout.is_full
	%Free.visible = HudLayout.is_full
	if not HudLayout.is_full:
		%Army.text = "Армия %d/%d  ·  отряд через %d с" % [size, BasesMatch.ARMY_LIMIT, waves.get_seconds_to_wave()]
	var prefix: String = "" if commander.mode == Commander.Mode.COMMAND else "Alt+"
	%LaneButton.text = "%sC  Путь: %s" % [prefix, BasesMatch.LANE_NAMES[_lane]]
	var number: int = 5
	for kind: String in _buttons:
		var unit: Array = BasesMatch.UNITS[kind]
		_buttons[kind].text = "%s%d  %s%s: %d" % [prefix, number, unit[0], " ×%d" % unit[1] if unit[1] > 1 else "", unit[2]]
		number += 1
		var wait: int = waves.get_unlock_left(kind)
		if wait > 0:
			_buttons[kind].text += "  ·  через %d с" % wait
		_buttons[kind].disabled = wait > 0 or waves.credits < unit[2] or size + unit[1] > BasesMatch.ARMY_LIMIT


func _unhandled_input(event: InputEvent) -> void:
	if _hero == null or not commander.is_controlled():
		return
	if commander.mode != Commander.Mode.COMMAND and not (event is InputEventKey and event.alt_pressed):
		return
	if event.is_action_pressed("lane"):
		_change_lane()
	for i in _buttons.size():
		if event.is_action_pressed("unit_%d" % (i + 1)):
			_buy(_buttons.keys()[i])


func _change_lane() -> void:
	_lane = 1 - _lane


func _buy(kind: String) -> void:
	if _buttons[kind].disabled:
		%DenySound.play()
		return
	waves.request_units(kind, _lane)
	%BuySound.play()
