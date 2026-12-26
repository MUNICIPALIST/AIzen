class_name Arsenal
extends CanvasLayer
## Снаряжение героя в обороне: оружие (клавиши 1–9, 0 или колёсико),
## граната (G) и магазин (B). Покупки действуют до конца боя.
## В магазине два 3D-показа: сам товар и герой, на котором он надет.
## Покупает не он, а DefenseWaves: по сети решает сервер.

@export var waves: DefenseWaves
@export var commander: Commander

const GRENADE_RANGE: float = 24.0
const NUKE_RANGE: float = 34.0
const STAGE: PackedScene = preload("res://scenes/defense/model_stage.tscn")
const HERO_MODEL: PackedScene = preload("res://assets/models/hero/hero.glb")
const CORE_MODEL: PackedScene = preload("res://assets/models/center_base/fort.glb")
const SKELETON: NodePath = ^"Robot_Skeleton/Skeleton3D"
## Порядок карточек в магазине.
const ITEMS: Array[String] = ["shotgun", "storm", "needle", "pulse", "cannon", "thunder", "judge", "rocket", "hail", "nuke", "jetpack", "armor", "speed", "regen", "shield", "guards", "wave", "core"]
const TITLES: Dictionary[String, String] = {
	"armor": "Броня", "speed": "Ускоритель", "regen": "Саморемонт", "jetpack": "Джетпак", "nuke": "Ядерный заряд", "core": "Ремонт базы",
}
const HINTS: Dictionary[String, String] = {
	"armor": "Каждая ступень: +5 здоровья. Герой носит её на себе.",
	"speed": "Каждая ступень: любое оружие стреляет на 20% быстрее.",
	"regen": "Ранец лечит, если герой 5 секунд не получал урона.",
	"jetpack": "Держи пробел в воздухе — летишь. На земле топливо копится само. Вторая ступень: бак и тяга больше.",
	"nuke": "Один бросок, клавиша N. Сносит дома, скалы и всех врагов в круге 14 метров. Сам отойди подальше!",
	"core": "Возвращает базе 30 здоровья.",
}
## Как лучше повернуть героя, чтобы покупку было видно.
const HERO_YAWS: Dictionary[String, float] = {"armor": 0.35, "speed": 0.5, "regen": 2.6, "jetpack": 2.6, "core": 0.35}

var levels: Dictionary[String, int] = {"speed": 0, "armor": 0, "regen": 0, "jetpack": 0}

## Номера купленного оружия по порядку. Нулевое есть сразу.
var _owned: Array[int] = [0]
var _index: int = 0
var _grenade_time: float = 0.0
var _nukes: int = 0
var _selected: String = "shotgun"
var _cards: Dictionary[String, Button] = {}
var _item_stage: ModelStage
var _hero_stage: ModelStage
var _doll: Skeleton3D

## В сетевой игре герой появляется не сразу.
@onready var _hero: Player = Player.find_local(get_tree())


func _ready() -> void:
	HudLayout.bind("weapon", [%Weapons])
	add_to_group("player_ui")
	add_to_group("arsenal")
	add_to_group(BattleSave.GROUP)
	%Shop.hide()
	%Shop.add_to_group("menu_window")
	%Bar.hide()
	waves.credits_changed.connect(func(_credits: int) -> void: _update_shop())
	waves.bought.connect(_on_bought)
	waves.buy_refused.connect(func() -> void: %DenySound.play())
	waves.all_waves_cleared.connect(close_shop)
	waves.team_defeated.connect(close_shop)
	waves.match_restarted.connect(_on_match_restarted)
	for core: Structure in get_tree().get_nodes_in_group("core"):
		core.health.changed.connect(func(_current: int, _maximum: int) -> void: _update_shop())
		core.guard.changed.connect(_update_shop)
	for item: String in ITEMS:
		_add_card(item)
	%BuyButton.pressed.connect(_buy)
	%CloseButton.pressed.connect(close_shop)
	commander.get_node("%ShopButton").pressed.connect(open_shop)


## Наш герой вошёл в сетевую игру.
func watch(hero: Player) -> void:
	_hero = hero


## Видно ли оружие в углу экрана. Под него рисуется панель.
func is_bar_visible() -> bool:
	return %Bar.visible


func _process(delta: float) -> void:
	_grenade_time = maxf(_grenade_time - delta, 0.0)
	%Bar.visible = _hero != null and commander.mode == Commander.Mode.HERO and _hero.health.is_alive() and _hero.vehicle == null and not %Shop.visible
	if %Bar.visible:
		_update_bar()


## Магазин ловит Esc раньше меню паузы.
func _input(event: InputEvent) -> void:
	if not %Shop.visible:
		return
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("shop") or event.is_action_pressed("commander"):
		close_shop()
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if _hero == null or waves.outcome != WaveManager.Outcome.NONE:
		return
	if event.is_action_pressed("shop") and commander.is_controlled() and commander.mode < Commander.Mode.TURRET:
		open_shop()
		return
	if not _hero.is_controlled() or not _hero.health.is_alive() or _hero.vehicle:
		return
	# С Alt те же цифры нанимают бойцов, см. ArmyPanel.
	for i in 0 if event is InputEventKey and event.alt_pressed else HeroGear.WEAPONS.size():
		if event.is_action_pressed("slot_%d" % (i + 1)):
			select(_owned.find(i))
	if event.is_action_pressed("grenade"):
		_throw_grenade()
	elif event.is_action_pressed("nuke") and _nukes > 0:
		_nukes -= 1
		_throw(NUKE_RANGE, true)
	elif event is InputEventMouseButton and event.pressed:
		match event.button_index:
			MOUSE_BUTTON_WHEEL_UP:
				select(posmod(_index - 1, _owned.size()))
			MOUSE_BUTTON_WHEEL_DOWN:
				select(posmod(_index + 1, _owned.size()))


## Берёт в руки одно из купленных. Минус один — такого ещё нет.
func select(index: int) -> void:
	if index < 0 or index == _index:
		return
	_index = index
	_hero.set_weapon(HeroGear.WEAPONS[_owned[index]])


## Номер оружия в руках и есть ли у героя такое. Спрашивает верстак.
func get_selected() -> int:
	return _owned[_index]


func owns(weapon: int) -> bool:
	return weapon in _owned


func open_shop() -> void:
	%Shop.show()
	commander.set_controlled(false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_open_stages()
	show_item(_selected)


func close_shop() -> void:
	if not %Shop.visible:
		return
	%Shop.hide()
	# Закрытый магазин не должен занимать видеокарту.
	_item_stage.queue_free()
	_hero_stage.queue_free()
	if waves.outcome == WaveManager.Outcome.NONE:
		commander.set_controlled(true)


## Показывает товар: модель, описание и героя, на котором он надет.
func show_item(item: String) -> void:
	_selected = item
	_item_stage.show_model(_create_model(item))
	var weapon: int = HeroGear.WEAPON_IDS.find(item)
	if weapon > 0:
		_hero_stage.turn_to(-0.9)
	else:
		_hero_stage.turn_to(HERO_YAWS.get(item, 0.35))
	_update_shop()


func _throw_grenade() -> void:
	if _grenade_time > 0.0:
		return
	_grenade_time = HeroSkills.BASE_GRENADE_COOLDOWN - HeroSkills.get_bonus(_hero.skills, "grenade_cooldown")
	_throw(GRENADE_RANGE)


func _throw(reach: float, is_nuke: bool = false) -> void:
	var from: Vector3 = _hero.get_aim_point() + Vector3.UP * 0.4
	var target: Vector3 = _hero.get_look_point()
	if from.distance_to(target) > reach:
		target = from + from.direction_to(target) * reach
	# Граната падает на землю под точкой прицела.
	var query := PhysicsRayQueryParameters3D.create(target + Vector3.UP * 0.5, target + Vector3.DOWN * 30.0, 1)
	var ground: Dictionary = _hero.get_world_3d().direct_space_state.intersect_ray(query)
	if ground:
		target = ground.position
	_hero.throw_grenade(from, target, is_nuke)
	$ThrowSound.play()


## Покупка состоялась: берём оружие в руки или надеваем улучшение.
func _on_bought(item: String, count: int) -> void:
	%BuySound.play()
	var weapon: int = HeroGear.WEAPON_IDS.find(item)
	if weapon > 0:
		_owned.append(weapon)
		# Порядок клавиш всегда один и тот же.
		_owned.sort()
		_index = _owned.find(weapon)
		_hero.set_weapon(HeroGear.WEAPONS[weapon])
	elif item == "nuke":
		_nukes += 1
	elif item in levels:
		levels[item] = count
		_hero.set_gear_levels(levels)
	if %Shop.visible:
		show_item(_selected)


## Для сохранения боя: что куплено и что в руках.
func get_save() -> Dictionary:
	var parts: Dictionary = {}
	for weapon: int in _owned:
		parts[weapon] = _hero.get_fitting(weapon)
	return {"owned": _owned, "index": _index, "levels": levels, "nukes": _nukes, "parts": parts}


func load_save(state: Dictionary) -> void:
	_owned.assign(state.owned)
	_index = clampi(state.index, 0, _owned.size() - 1)
	_nukes = state.nukes
	for item: String in levels:
		levels[item] = state.levels.get(item, 0)
	for weapon: int in state.parts:
		_hero.set_fitting(weapon, state.parts[weapon])
	_hero.set_weapon(HeroGear.WEAPONS[_owned[_index]])
	_hero.set_gear_levels(levels)


## Новый сетевой бой: покупки прошлого боя пропадают.
func _on_match_restarted() -> void:
	if waves.is_endless or _hero == null:
		return
	_owned = [0]
	_index = 0
	_nukes = 0
	for item: String in levels:
		levels[item] = 0
	_hero.clear_fittings()
	_hero.set_weapon(HeroGear.WEAPONS[0])
	_hero.set_gear_levels(levels)


# --- Окно магазина ---

func _add_card(item: String) -> void:
	var card := Button.new()
	card.custom_minimum_size = Vector2(176, 52)
	card.alignment = HORIZONTAL_ALIGNMENT_LEFT
	card.focus_mode = Control.FOCUS_NONE
	card.toggle_mode = true
	card.theme_type_variation = &"Slot"
	card.add_theme_constant_override("icon_max_width", 40)
	card.add_theme_font_size_override("font_size", 13)
	card.add_theme_constant_override("h_separation", 8)
	card.pressed.connect(show_item.bind(item))
	card.gui_input.connect(_on_card_input.bind(item))
	%Cards.add_child(card)
	_cards[item] = card
	var stage: ModelStage = STAGE.instantiate()
	add_child(stage)
	card.icon = stage.take_picture(_create_model(item), 128)


## Двойной клик по карточке покупает сразу.
func _on_card_input(event: InputEvent, item: String) -> void:
	if event is InputEventMouseButton and event.double_click and event.button_index == MOUSE_BUTTON_LEFT:
		show_item(item)
		_buy()


func _buy() -> void:
	# Нажатие на недоступный товар до сервера не доходит, только звук отказа.
	if %BuyButton.disabled:
		%DenySound.play()
	else:
		waves.request_buy(_selected)


func _open_stages() -> void:
	_item_stage = _create_stage(%ItemView)
	_hero_stage = _create_stage(%HeroView)
	var model: Node3D = HERO_MODEL.instantiate()
	_hero_stage.show_figure(model, 1.95, 0.35)
	_hero_stage.is_spinning = false
	_doll = model.get_node(SKELETON)
	var aim := HeroAim.new()
	aim.name = "Aim"
	aim.weight = 1.0
	_doll.add_child(aim)
	HeroSkins.dress(_doll, _hero.look if _hero else GameSettings.get_look())
	var player: AnimationPlayer = model.get_node("AnimationPlayer")
	player.get_animation("Idlecombat").loop_mode = Animation.LOOP_LINEAR
	player.play("Idlecombat")


func _create_stage(view: SubViewportContainer) -> ModelStage:
	var stage: ModelStage = STAGE.instantiate()
	view.add_child(stage)
	# Модель крутят, протягивая по ней мышью.
	if view.gui_input.get_connections().is_empty():
		view.gui_input.connect(_on_view_input.bind(view))
	return stage


func _on_view_input(event: InputEvent, view: SubViewportContainer) -> void:
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		(_item_stage if view == %ItemView else _hero_stage).drag(event.relative.x)


func _create_model(item: String) -> Node3D:
	if item == "core":
		return _create_core_model()
	if item in CoreGuard.PRICES:
		return _create_guard_model(item)
	if item == "nuke":
		return _create_nuke_model()
	if item == "jetpack":
		return HeroGear.JETPACK.instantiate()
	var weapon: int = HeroGear.WEAPON_IDS.find(item)
	if weapon > 0:
		var gun: Node3D = HeroGear.WEAPONS[weapon].model.instantiate()
		Paints.apply(gun, Progress.get_paint())
		return gun
	# Для улучшения показываем детали ступени, которую можно купить.
	var next: int = mini(levels[item] + 1, HeroGear.PRICES[item].size())
	var parts: Node3D = HeroGear.PARTS.instantiate()
	for part: Node3D in parts.find_children("*", "MeshInstance3D", true, false):
		var place: Array = HeroGear.PLACES[String(part.name)]
		part.visible = place[0] == item and place[1] == next
	return parts


## База первого уровня: остальные части крепости в магазине не нужны.
func _create_core_model() -> Node3D:
	var model: Node3D = CORE_MODEL.instantiate()
	for part: String in ["L2", "L3", "L4", "L5", "Halo"]:
		model.find_child(part).hide()
	return model


func _create_nuke_model() -> Node3D:
	var shell: Node3D = MortarShell.create()
	shell.set_physics_process(false)
	shell.set_script(null)
	shell.scale = Vector3.ONE * 1.6
	var holder := Node3D.new()
	holder.add_child(shell)
	return holder


func _create_guard_model(item: String) -> Node3D:
	var color := Color(0.3, 0.75, 1.0)
	if item == "guards":
		return CoreGuard.create_orb(color)
	var model: Node3D = _create_core_model()
	var extra := MeshInstance3D.new()
	if item == "shield":
		var ball := SphereMesh.new()
		ball.radius = 6.5
		ball.height = 6.5
		ball.is_hemisphere = true
		extra.mesh = ball
	else:
		var ring := TorusMesh.new()
		ring.inner_radius = 6.0
		ring.outer_radius = 6.6
		extra.mesh = ring
		extra.position.y = 0.8
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = Color(color, 0.28 if item == "shield" else 0.9)
	extra.material_override = material
	model.add_child(extra)
	return model


## Одевает куклу так, будто выбранный товар уже куплен.
func _dress_doll() -> void:
	var preview: Dictionary[String, int] = levels.duplicate()
	if _selected in preview:
		preview[_selected] = mini(preview[_selected] + 1, HeroGear.PRICES[_selected].size())
	HeroGear.wear(_doll, preview)
	var weapon: int = maxi(HeroGear.WEAPON_IDS.find(_selected), 0)
	var shown: WeaponData = HeroGear.WEAPONS[weapon if weapon > 0 else _owned[_index]].duplicate()
	shown.paint = Progress.get_paint()
	HeroGear.hold(_doll, shown)


func _get_count(item: String) -> int:
	if item in CoreGuard.PRICES:
		return waves.get_own_core().guard.levels[item]
	if item in levels:
		return levels[item]
	if item == "nuke":
		return _nukes
	return int(HeroGear.WEAPON_IDS.find(item) in _owned)


func _get_title(item: String) -> String:
	var weapon: int = HeroGear.WEAPON_IDS.find(item)
	return HeroGear.WEAPONS[weapon].title if weapon > 0 else TITLES.get(item, CoreGuard.TITLES.get(item, ""))


func _update_shop() -> void:
	if not %Shop.visible:
		return
	%ShopCredits.text = "Кредиты: %d" % waves.credits
	for item: String in ITEMS:
		var state: String = _get_state(item)
		_cards[item].text = "%s\n%s" % [_get_title(item), state if state else "%d кредитов" % HeroGear.get_price(item, _get_count(item))]
		_cards[item].set_pressed_no_signal(item == _selected)
	_dress_doll()
	%ItemTitle.text = _get_title(_selected)
	var weapon: int = HeroGear.WEAPON_IDS.find(_selected)
	%ItemHint.text = _start_big(HeroGear.WEAPONS[weapon].hint) if weapon > 0 else HINTS.get(_selected, CoreGuard.HINTS.get(_selected, ""))
	%Stats.visible = weapon > 0
	if weapon > 0:
		_show_stats(HeroGear.WEAPONS[weapon])
	var problem: String = _get_state(_selected)
	var price: int = HeroGear.get_price(_selected, _get_count(_selected))
	%BuyButton.disabled = problem != "" or waves.credits < price
	%BuyButton.text = _start_big(problem) if problem else "Купить: %d" % price


## Почему купить нельзя. Пустая строка — товар продаётся.
func _get_state(item: String) -> String:
	if item == "core":
		return "база цела" if waves.get_own_core().health.current >= waves.get_own_core().health.maximum else ""
	if not Progress.is_weapon_open(item):
		return "с %d уровня" % Progress.WEAPON_LEVELS[item]
	if HeroGear.get_price(item, _get_count(item)) >= 0:
		return ""
	var weapon: int = HeroGear.WEAPON_IDS.find(item)
	return "куплено, клавиша %d" % ((weapon + 1) % 10) if weapon > 0 else "куплено всё"


func _start_big(text: String) -> String:
	return text.left(1).to_upper() + text.substr(1)


func _show_stats(weapon: WeaponData) -> void:
	%DamageBar.value = weapon.damage * weapon.pellets * weapon.burst / 14.0
	%SpeedBar.value = weapon.get_rate() / 14.0
	%AccuracyBar.value = 1.0 - weapon.spread / 8.0
	%PierceBar.value = weapon.pierce / 6.0


func _update_bar() -> void:
	%Weapons.offset_top = -164.0 if HudLayout.is_full else -72.0
	%Weapons.offset_bottom = -44.0 if HudLayout.is_full else -18.0
	if not HudLayout.is_full:
		_show_short_bar()
		return
	var parts: PackedStringArray = []
	for i in _owned:
		var text: String = "%d %s" % [(i + 1) % 10, HeroGear.WEAPONS[i].title] if _owned.size() < 5 or i == _owned[_index] else str((i + 1) % 10)
		parts.append("[b][color=#ffd24d]%s[/color][/b]" % text if i == _owned[_index] else "[color=#b8c4d0]%s[/color]" % text)
	var grenade: String = "[color=#7dff9a]G Граната[/color]" if _grenade_time <= 0.0 else "[color=#8a94a0]G Граната %d[/color]" % ceili(_grenade_time)
	if _nukes > 0:
		grenade += "     [color=#ff8a4d]N Ядерный заряд: %d[/color]" % _nukes
	var is_ready: bool = _hero.abilities.cooldown <= 0.0
	var ability: String = "[color=%s]Q %s[/color]" % ["#d9a6ff" if is_ready else "#8a94a0", _hero.abilities.get_status()]
	var points: int = waves.get_free_points(_hero)
	var skills: String = "[color=%s]T Прокачка%s[/color]" % ["#ffd24d" if points > 0 else "#7de0ff", " (%d)" % points if points > 0 else ""]
	%Weapons.text = "[right]%s\n%s     %s\n[color=#7de0ff]R Перезарядка     F Верстак[/color]\n%s     [color=#7de0ff]B Магазин[/color][/right]" % ["   ".join(parts), ability, grenade, skills]


## Короткая строка: чем стреляем, готовы ли способность и граната.
func _show_short_bar() -> void:
	const READY: String = "#dfe9f2"
	const WAITS: String = "#77828e"
	var ability: String = _hero.abilities.get_status()
	var points: int = waves.get_free_points(_hero)
	var lines: PackedStringArray = ["[color=%s]%s[/color]" % [READY if _hero.abilities.cooldown <= 0.0 else WAITS, ability]]
	lines.append("[color=%s]Граната%s[/color]" % ([READY, ""] if _grenade_time <= 0.0 else [WAITS, " %d" % ceili(_grenade_time)]))
	if _nukes > 0:
		lines.append("[color=#ff8a4d]N Ядерный заряд: %d[/color]" % _nukes)
	if points > 0:
		lines.append("[color=#ffd24d]Очки: %d[/color]" % points)
	%Weapons.text = "[right][b][color=#ffd24d]%s[/color][/b]\n[font_size=15]%s[/font_size][/right]" % [HeroGear.WEAPONS[_owned[_index]].title, "  ·  ".join(lines)]
