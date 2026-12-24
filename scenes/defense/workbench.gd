class_name Workbench
extends CanvasLayer
## Верстак (F): ставит на оружие прицел, ствол, рукоять и батарею.
## Купленный обвес свой до конца боя, переставлять его можно сколько угодно
## и сразу на несколько пушек. Справа видно, что изменится.

@export var waves: DefenseWaves
@export var commander: Commander
@export var arsenal: Arsenal

const STAGE: PackedScene = preload("res://scenes/defense/model_stage.tscn")
const GOOD := Color(0.45, 1.0, 0.55)
const BAD := Color(1.0, 0.5, 0.4)

## Купленные обвесы: имена вроде «optic2».
var _owned: Array[String] = []
## С каким оружием работаем: номер в HeroGear.WEAPONS.
var _weapon: int = 0
## Обвес под мышкой: показываем, что с ним станет. Пустая строка — никакой.
var _hovered_slot: String = ""
var _hovered_part: int = 0
var _tabs: Array[Button] = []
var _buttons: Dictionary[String, Array] = {}
var _stats: Dictionary[String, Label] = {}
var _stage: ModelStage

@onready var _hero: Player = Player.find_local(get_tree())


func _ready() -> void:
	add_to_group("player_ui")
	%Window.hide()
	for i in HeroGear.WEAPONS.size():
		_add_tab(i)
	for slot: String in Attachments.SLOTS:
		_add_slot(slot)
	for title: String in ["Урон в тело", "Выстрелов в минуту", "Отдача", "Разброс с бедра", "Прицеливание", "Магазин", "Перезарядка"]:
		_add_stat(title)
	waves.bought.connect(_on_bought)
	waves.credits_changed.connect(func(_credits: int) -> void: _update())
	waves.all_waves_cleared.connect(close)
	waves.team_defeated.connect(close)
	waves.match_restarted.connect(_on_match_restarted)
	%CloseButton.pressed.connect(close)


func watch(hero: Player) -> void:
	_hero = hero


## Окно ловит Esc раньше меню паузы.
func _input(event: InputEvent) -> void:
	if not %Window.visible:
		return
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("workbench") or event.is_action_pressed("commander"):
		close()
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("workbench") and commander.is_controlled() and commander.mode != Commander.Mode.TURRET:
		open()


func open() -> void:
	if _hero == null or waves.outcome != WaveManager.Outcome.NONE:
		return
	_weapon = arsenal.get_selected()
	_stage = STAGE.instantiate()
	_stage.start_yaw = -1.1
	%View.add_child(_stage)
	%Window.show()
	commander.set_controlled(false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_show_model()
	_update()


func close() -> void:
	if not %Window.visible:
		return
	%Window.hide()
	_hovered_slot = ""
	_stage.queue_free()
	if waves.outcome == WaveManager.Outcome.NONE:
		commander.set_controlled(true)


## Есть ли такой обвес. Бесплатные и те, что стоят на пушке с завода, есть всегда.
func has_part(slot: String, index: int) -> bool:
	var factory: int = Attachments.get_part(HeroGear.WEAPONS[_weapon].parts, slot)
	return index == 0 or index == factory or Attachments.PARTS[slot][index - 1].price == 0 or slot + str(index) in _owned


## Клик по обвесу: ставит свой или покупает чужой.
func choose(slot: String, index: int) -> void:
	if has_part(slot, index):
		_fit(slot, index)
	else:
		waves.request_buy(slot + str(index))


func select_weapon(index: int) -> void:
	_weapon = index
	_show_model()
	_update()


func _fit(slot: String, index: int) -> void:
	_hero.set_fitting(_weapon, Attachments.set_part(_hero.get_fitting(_weapon), slot, index))
	%FitSound.play()
	_show_model()
	_update()


## Купленное сразу ставим на пушку, которую сейчас собираем.
func _on_bought(item: String, _count: int) -> void:
	if Attachments.get_price(item) < 0:
		return
	_owned.append(item)
	for slot: String in Attachments.SLOTS:
		if item.begins_with(slot) and %Window.visible:
			_fit(slot, item.trim_prefix(slot).to_int())


func _on_match_restarted() -> void:
	if waves.is_endless or _hero == null:
		return
	_owned.clear()


func _show_model() -> void:
	var weapon: WeaponData = Attachments.fit(HeroGear.WEAPONS[_weapon], _get_shown_parts())
	var model: Node3D = weapon.model.instantiate()
	model.find_child("Arm").hide()
	Attachments.dress(model, weapon)
	_stage.start_yaw = _stage.get_node("Turntable").rotation.y if _stage.has_model() else -1.1
	_stage.show_model(model)


func _get_shown_parts() -> int:
	var parts: int = _hero.get_fitting(_weapon)
	return Attachments.set_part(parts, _hovered_slot, _hovered_part) if _hovered_slot else parts


func _hover(slot: String, index: int) -> void:
	_hovered_slot = slot
	_hovered_part = index
	if %Window.visible:
		_show_model()
		_update()


func _update() -> void:
	if not %Window.visible:
		return
	%Credits.text = "Кредиты: %d" % waves.credits
	for i in _tabs.size():
		_tabs[i].visible = arsenal.owns(i)
		_tabs[i].set_pressed_no_signal(i == _weapon)
	var parts: int = _hero.get_fitting(_weapon)
	for slot: String in Attachments.SLOTS:
		for i in _buttons[slot].size():
			var button: Button = _buttons[slot][i]
			var is_mine: bool = has_part(slot, i)
			button.set_pressed_no_signal(Attachments.get_part(parts, slot) == i)
			if i > 0:
				var part: Dictionary = Attachments.PARTS[slot][i - 1]
				button.text = part.title + ("\n" + ("стоит" if button.button_pressed else "есть") if is_mine else "\n%d кредитов" % part.price)
				button.modulate.a = 1.0 if is_mine or waves.credits >= part.price else 0.45
	%Hint.text = Attachments.PARTS[_hovered_slot][_hovered_part - 1].hint if _hovered_slot and _hovered_part > 0 else "Наведи мышь на обвес, чтобы увидеть, что он изменит."
	_update_stats(parts)


func _update_stats(parts: int) -> void:
	var now: WeaponData = Attachments.fit(HeroGear.WEAPONS[_weapon], parts)
	var then: WeaponData = Attachments.fit(HeroGear.WEAPONS[_weapon], _get_shown_parts())
	var body: Callable = func(weapon: WeaponData) -> float: return weapon.damage * weapon.pellets * weapon.damage_factor * Blaster.BODY_FACTOR
	_show_stat("Урон в тело", body.call(now), body.call(then), "%.1f", true)
	_show_stat("Выстрелов в минуту", 60.0 / now.fire_interval, 60.0 / then.fire_interval, "%.0f", true)
	_show_stat("Отдача", now.kick, then.kick, "%.2f°", false)
	_show_stat("Разброс с бедра", now.spread + now.move_spread, then.spread + then.move_spread, "%.1f°", false)
	_show_stat("Прицеливание", now.aim_time, then.aim_time, "%.2f с", false)
	_show_stat("Магазин", now.magazine, then.magazine, "%.0f", true)
	_show_stat("Перезарядка", now.reload_time, then.reload_time, "%.1f с", false)


## Зелёное — станет лучше, красное — хуже.
func _show_stat(title: String, now: float, then: float, format: String, more_is_better: bool) -> void:
	var label: Label = _stats[title]
	label.text = format % then
	label.modulate = Color.WHITE
	if not is_equal_approx(now, then):
		label.text = format % now + "  →  " + format % then
		label.modulate = GOOD if (then > now) == more_is_better else BAD


# --- Сборка окна ---

func _add_tab(index: int) -> void:
	var tab := Button.new()
	tab.text = HeroGear.WEAPONS[index].title
	tab.toggle_mode = true
	tab.focus_mode = Control.FOCUS_NONE
	tab.custom_minimum_size = Vector2(140, 36)
	tab.pressed.connect(select_weapon.bind(index))
	%Tabs.add_child(tab)
	_tabs.append(tab)


func _add_slot(slot: String) -> void:
	var title := Label.new()
	title.text = Attachments.SLOT_TITLES[slot]
	title.add_theme_color_override("font_color", Color(0.75, 0.83, 0.92))
	%Slots.add_child(title)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	%Slots.add_child(row)
	_buttons[slot] = []
	for i in Attachments.PARTS[slot].size() + 1:
		var button := Button.new()
		button.toggle_mode = true
		button.focus_mode = Control.FOCUS_NONE
		button.custom_minimum_size = Vector2(56 if i == 0 else 118, 52)
		button.add_theme_font_size_override("font_size", 13)
		button.text = "нет"
		button.pressed.connect(choose.bind(slot, i))
		button.mouse_entered.connect(_hover.bind(slot, i))
		button.mouse_exited.connect(_hover.bind("", 0))
		row.add_child(button)
		_buttons[slot].append(button)


func _add_stat(title: String) -> void:
	var name_label := Label.new()
	name_label.text = title
	name_label.add_theme_font_size_override("font_size", 14)
	name_label.add_theme_color_override("font_color", Color(0.75, 0.83, 0.92))
	%Stats.add_child(name_label)
	var value := Label.new()
	value.add_theme_font_size_override("font_size", 14)
	value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	%Stats.add_child(value)
	_stats[title] = value
