class_name Arsenal
extends CanvasLayer
## Снаряжение героя в обороне: оружие (клавиши 1–4 или колёсико),
## граната (G) и магазин (B). Покупки действуют до конца боя.

@export var waves: DefenseWaves
@export var commander: Commander
## Первое оружие есть сразу, остальные продаются.
@export var weapons: Array[WeaponData]

const GRENADE: PackedScene = preload("res://scenes/defense/mortar_shell.tscn")
const GRENADE_COOLDOWN: float = 8.0
const GRENADE_RANGE: float = 24.0
const GRENADE_DAMAGE: int = 6
## Каждая ступень улучшений прибавляет столько.
const FIRE_SPEED_STEP: float = 0.2
const ARMOR_STEP: int = 5
const CORE_REPAIR: int = 30
## Саморемонт: сколько секунд без урона ждать и как часто лечить.
const REGEN_DELAY: float = 5.0
const REGEN_INTERVAL: float = 1.0

## Цены улучшений по ступеням.
const PRICES: Dictionary[String, Array] = {
	"speed": [120, 200, 300],
	"armor": [100, 175, 250],
	"regen": [150],
}

var levels: Dictionary[String, int] = {"speed": 0, "armor": 0, "regen": 0}

var _owned: Array[WeaponData] = []
var _index: int = 0
var _grenade_time: float = 0.0
var _regen_time: float = 0.0
var _last_health: int = 0
var _rows: Dictionary[String, Button] = {}

@onready var _hero: Player = Player.find_local(get_tree())


func _ready() -> void:
	%Shop.hide()
	_owned.append(weapons[0])
	_last_health = _hero.health.current
	_hero.health.changed.connect(_on_health_changed)
	waves.credits_changed.connect(func(_credits: int) -> void: _update_shop())
	waves.all_waves_cleared.connect(close_shop)
	waves.team_defeated.connect(close_shop)
	for weapon: WeaponData in weapons.slice(1):
		_add_row(weapon.title, _buy_weapon.bind(weapon))
	_add_row("speed", _buy_level.bind("speed"))
	_add_row("armor", _buy_level.bind("armor"))
	_add_row("regen", _buy_level.bind("regen"))
	_add_row("core", _repair_core)
	%CloseButton.pressed.connect(close_shop)
	_update_shop()


func _process(delta: float) -> void:
	_grenade_time = maxf(_grenade_time - delta, 0.0)
	_regen_time -= delta
	if levels.regen > 0 and _regen_time <= 0.0 and _hero.health.is_alive() and _hero.health.current < _hero.health.maximum:
		_regen_time = REGEN_INTERVAL
		_hero.health.current += 1
	%Bar.visible = commander.mode == Commander.Mode.HERO and not %Shop.visible
	_update_bar()


## Магазин ловит Esc раньше меню паузы.
func _input(event: InputEvent) -> void:
	if not %Shop.visible:
		return
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("shop") or event.is_action_pressed("commander"):
		close_shop()
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if waves.outcome != WaveManager.Outcome.NONE:
		return
	if event.is_action_pressed("shop") and commander.is_controlled() and commander.mode != Commander.Mode.TURRET:
		open_shop()
		return
	if not _hero.is_controlled() or not _hero.health.is_alive():
		return
	for i in weapons.size():
		if event.is_action_pressed("slot_%d" % (i + 1)):
			select(_owned.find(weapons[i]))
	if event.is_action_pressed("grenade"):
		_throw_grenade()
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
	_hero.set_weapon(_owned[index])


func open_shop() -> void:
	%Shop.show()
	commander.set_controlled(false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_update_shop()


func close_shop() -> void:
	if not %Shop.visible:
		return
	%Shop.hide()
	if waves.outcome == WaveManager.Outcome.NONE:
		commander.set_controlled(true)


func _throw_grenade() -> void:
	if _grenade_time > 0.0:
		return
	_grenade_time = GRENADE_COOLDOWN
	var from: Vector3 = _hero.get_aim_point() + Vector3.UP * 0.4
	var target: Vector3 = _hero.get_look_point()
	if from.distance_to(target) > GRENADE_RANGE:
		target = from + from.direction_to(target) * GRENADE_RANGE
	# Граната падает на землю под точкой прицела.
	var query := PhysicsRayQueryParameters3D.create(target + Vector3.UP * 0.5, target + Vector3.DOWN * 30.0, 1)
	var ground: Dictionary = _hero.get_world_3d().direct_space_state.intersect_ray(query)
	if ground:
		target = ground.position
	var grenade: MortarShell = GRENADE.instantiate()
	grenade.flight_time = 0.75
	grenade.arc_height = 2.2
	grenade.scale = Vector3.ONE * 0.7
	_hero.get_parent().add_child(grenade)
	grenade.launch(from, target, GRENADE_DAMAGE)
	$ThrowSound.play()


func _buy_weapon(weapon: WeaponData) -> void:
	if weapon in _owned or not _pay(weapon.price):
		return
	# Порядок клавиш всегда один и тот же, как в списке weapons.
	var current: WeaponData = _owned[_index]
	_owned.append(weapon)
	_owned.sort_custom(func(a: WeaponData, b: WeaponData) -> bool: return weapons.find(a) < weapons.find(b))
	_index = _owned.find(current)
	select(_owned.find(weapon))
	_update_shop()


func _buy_level(id: String) -> void:
	if levels[id] >= PRICES[id].size() or not _pay(PRICES[id][levels[id]]):
		return
	levels[id] += 1
	match id:
		"speed":
			_hero.set_fire_speed(1.0 + FIRE_SPEED_STEP * levels.speed)
		"armor":
			_hero.health.maximum += ARMOR_STEP
			if _hero.health.is_alive():
				_hero.health.restore()
	_update_shop()


func _repair_core() -> void:
	var health: Health = waves.core.health
	if health.current < health.maximum and _pay(100):
		health.current = mini(health.current + CORE_REPAIR, health.maximum)
		_update_shop()


func _pay(price: int) -> bool:
	var is_paid: bool = waves.pay(price)
	(%BuySound if is_paid else %DenySound).play()
	return is_paid


func _add_row(id: String, action: Callable) -> void:
	var button := Button.new()
	button.custom_minimum_size = Vector2(460, 50)
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(action)
	%Rows.add_child(button)
	_rows[id] = button


func _update_shop() -> void:
	%ShopCredits.text = "Кредиты: %d" % waves.credits
	for i in range(1, weapons.size()):
		var weapon: WeaponData = weapons[i]
		_show_row(weapon.title, "%s — %s" % [weapon.title, weapon.hint], weapon.price, weapon in _owned, "куплено, клавиша %d" % (i + 1))
	_show_level("speed", "Скорострельность +20%")
	_show_level("armor", "Броня: +%d здоровья" % ARMOR_STEP)
	_show_level("regen", "Саморемонт: лечит, когда не ранят")
	var health: Health = waves.core.health
	_show_row("core", "Ремонт базы +%d" % CORE_REPAIR, 100, health.current >= health.maximum, "база цела")


func _show_level(id: String, text: String) -> void:
	var prices: Array = PRICES[id]
	var is_done: bool = levels[id] >= prices.size()
	if prices.size() > 1:
		text += "  (%d из %d)" % [levels[id], prices.size()]
	_show_row(id, text, 0 if is_done else prices[levels[id]], is_done, "куплено")


func _show_row(id: String, text: String, price: int, is_done: bool, done_text: String) -> void:
	_rows[id].text = "  %s:  %s" % [text, done_text if is_done else str(price)]
	_rows[id].disabled = is_done or waves.credits < price


func _update_bar() -> void:
	var parts: PackedStringArray = []
	for weapon: WeaponData in _owned:
		var text: String = "%d %s" % [weapons.find(weapon) + 1, weapon.title]
		parts.append("[b][color=#ffd24d]%s[/color][/b]" % text if weapon == _owned[_index] else "[color=#b8c4d0]%s[/color]" % text)
	var grenade: String = "[color=#7dff9a]G Граната[/color]" if _grenade_time <= 0.0 else "[color=#8a94a0]G Граната %d[/color]" % ceili(_grenade_time)
	%Weapons.text = "[right]%s\n%s     [color=#7de0ff]B Магазин[/color][/right]" % ["   ".join(parts), grenade]


func _on_health_changed(current: int, _maximum: int) -> void:
	if current < _last_health:
		_regen_time = REGEN_DELAY
	_last_health = current
