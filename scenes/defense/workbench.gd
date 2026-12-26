class_name Workbench
extends CanvasLayer
## Верстак (F): ставит на оружие прицел, ствол, рукоять, батарею и планку.
## Внизу — места на пушке, справа — что туда можно поставить.
## Купленный обвес свой до конца боя, переставлять его можно сколько угодно
## и сразу на несколько пушек. Справа видно, что изменится.

@export var waves: DefenseWaves
@export var commander: Commander
@export var arsenal: Arsenal

const STAGE: PackedScene = preload("res://scenes/defense/model_stage.tscn")
## Пушка стоит боком, стволом вправо.
const START_YAW: float = -1.35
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
## Какое место на пушке сейчас выбрано и его кнопка внизу.
var _slot: String = "optic"
var _slot_buttons: Dictionary[String, Button] = {}
var _buttons: Dictionary[String, Array] = {}
var _lists: Dictionary[String, VBoxContainer] = {}
var _stats: Dictionary[String, Label] = {}
var _stage: ModelStage

@onready var _hero: Player = Player.find_local(get_tree())


func _ready() -> void:
	add_to_group("player_ui")
	%Window.hide()
	%Window.add_to_group("menu_window")
	for i in HeroGear.WEAPONS.size():
		_add_tab(i)
	for slot: String in Attachments.SLOTS:
		_add_slot(slot)
	for title: String in ["Урон в тело", "Выстрелов в минуту", "Отдача", "Разброс с бедра", "Прицеливание", "Зарядов", "Перезарядка"]:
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
	if event.is_action_pressed("workbench") and commander.is_controlled() and commander.mode < Commander.Mode.TURRET:
		open()


func open() -> void:
	if _hero == null or waves.outcome != WaveManager.Outcome.NONE:
		return
	_weapon = arsenal.get_selected()
	_stage = STAGE.instantiate()
	_stage.start_yaw = START_YAW
	_stage.is_spinning = false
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


func select_slot(slot: String) -> void:
	_slot = slot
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
	Attachments.dress(model, weapon)
	Paints.apply(model, Progress.get_paint())
	_stage.start_yaw = _stage.get_node("Turntable").rotation.y if _stage.has_model() else START_YAW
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
		var chosen: int = Attachments.get_part(parts, slot)
		_lists[slot].visible = slot == _slot
		_slot_buttons[slot].set_pressed_no_signal(slot == _slot)
		_slot_buttons[slot].text = "%s\n%s" % [Attachments.SLOT_TITLES[slot], Attachments.PARTS[slot][chosen - 1].title if chosen else "пусто"]
		for i in _buttons[slot].size():
			var button: Button = _buttons[slot][i]
			var is_mine: bool = has_part(slot, i)
			button.set_pressed_no_signal(chosen == i)
			var price: Label = button.get_node("Price")
			var cost: int = Attachments.PARTS[slot][i - 1].price if i > 0 else 0
			price.text = "стоит" if chosen == i else "поставить" if is_mine else "%d кр." % cost
			price.modulate = Color.WHITE if is_mine else Color(1.0, 1.0, 1.0, 0.6)
			button.modulate.a = 1.0 if is_mine or waves.credits >= cost else 0.5
	%Hint.text = Attachments.PARTS[_hovered_slot][_hovered_part - 1].hint if _hovered_slot and _hovered_part > 0 else "Наведи мышь на обвес, чтобы увидеть, что он изменит."
	_update_stats(parts)
	%Recoil.show_weapon(Attachments.fit(HeroGear.WEAPONS[_weapon], _get_shown_parts()))


func _update_stats(parts: int) -> void:
	var now: WeaponData = Attachments.fit(HeroGear.WEAPONS[_weapon], parts)
	var then: WeaponData = Attachments.fit(HeroGear.WEAPONS[_weapon], _get_shown_parts())
	var body: Callable = func(weapon: WeaponData) -> float: return weapon.damage * weapon.pellets * weapon.damage_factor * Blaster.BODY_FACTOR
	_show_stat("Урон в тело", body.call(now), body.call(then), "%.1f", true)
	_show_stat("Выстрелов в минуту", 60.0 * now.get_rate(), 60.0 * then.get_rate(), "%.0f", true)
	_show_stat("Отдача", now.kick, then.kick, "%.2f°", false)
	_show_stat("Разброс с бедра", now.spread + now.move_spread, then.spread + then.move_spread, "%.1f°", false)
	_show_stat("Прицеливание", now.aim_time, then.aim_time, "%.2f с", false)
	_show_stat("Зарядов", now.magazine, then.magazine, "%.0f", true)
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
	tab.custom_minimum_size = Vector2(108, 34)
	tab.add_theme_font_size_override("font_size", 14)
	tab.pressed.connect(select_weapon.bind(index))
	%Tabs.add_child(tab)
	_tabs.append(tab)


func _add_slot(slot: String) -> void:
	var place := Button.new()
	place.toggle_mode = true
	place.focus_mode = Control.FOCUS_NONE
	place.custom_minimum_size = Vector2(118, 50)
	place.clip_text = true
	place.add_theme_font_size_override("font_size", 13)
	place.pressed.connect(select_slot.bind(slot))
	%Places.add_child(place)
	_slot_buttons[slot] = place

	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 4)
	%Slots.add_child(list)
	_lists[slot] = list
	_buttons[slot] = []
	for i in Attachments.PARTS[slot].size() + 1:
		_buttons[slot].append(_add_card(list, slot, i))


## Строка с названием слева и ценой справа.
func _add_card(list: VBoxContainer, slot: String, index: int) -> Button:
	var button := Button.new()
	button.toggle_mode = true
	button.theme_type_variation = &"Slot"
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(290, 36)
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.add_theme_font_size_override("font_size", 15)
	button.text = "  " + (Attachments.PARTS[slot][index - 1].title if index > 0 else "Без обвеса")
	button.pressed.connect(choose.bind(slot, index))
	button.mouse_entered.connect(_hover.bind(slot, index))
	button.mouse_exited.connect(_hover.bind("", 0))
	var price := Label.new()
	price.name = "Price"
	price.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	price.offset_right = -10.0
	price.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	price.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	price.mouse_filter = Control.MOUSE_FILTER_IGNORE
	price.add_theme_font_size_override("font_size", 13)
	button.add_child(price)
	list.add_child(button)
	return button


func _add_stat(title: String) -> void:
	var name_label := Label.new()
	name_label.text = title
	name_label.add_theme_font_size_override("font_size", 14)
	name_label.add_theme_color_override("font_color", Color(0.694, 0.694, 0.694))
	%Stats.add_child(name_label)
	var value := Label.new()
	value.add_theme_font_size_override("font_size", 14)
	value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	%Stats.add_child(value)
	_stats[title] = value
