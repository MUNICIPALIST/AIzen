class_name Commander
extends Node3D
## Режим командира: вид сверху, стройка и выбор, кем управлять.
## Tab — герой или вид сверху. E — сесть за башню или выйти из неё.

enum Mode {
	HERO, ## Бегаем героем.
	COMMAND, ## Смотрим сверху и строим.
	TURRET, ## Управляем башней.
}

@export var waves: DefenseWaves
@export var move_speed: float = 26.0
## Высота камеры: ближе и дальше колёсиком мыши.
@export var min_height: float = 14.0
@export var max_height: float = 60.0
## Границы, за которые камера не улетает.
@export var limits := Rect2(-34, -48, 68, 88)

## Ближе этого герой может сесть за башню.
const USE_DISTANCE: float = 3.5
## На каком расстоянии от площадки (в пикселях) засчитываем клик.
const CLICK_DISTANCE: float = 55.0

const STRIKE: PackedScene = preload("res://scenes/defense/orbital_strike.tscn")
const STRIKE_COST: int = 150
const STRIKE_COOLDOWN: float = 25.0

var mode: Mode = Mode.HERO

var _height: float = 38.0
var _pad: TowerPad
var _turret: Turret
var _is_controlled: bool = true
## Командир выбирает, куда ударить с орбиты.
var _is_striking: bool = false
var _strike_time: float = 0.0
## Башня, на кнопку которой наведена мышь: показываем её дальность.
var _hovered_kind: int = -1

@onready var _camera: Camera3D = $Camera
@onready var _build_buttons: Dictionary[Turret.Kind, Button] = {
	Turret.Kind.GUN: %GunButton, Turret.Kind.RAIL: %RailButton,
	Turret.Kind.MORTAR: %MortarButton, Turret.Kind.CRYO: %CryoButton,
}
@onready var _hero: Player = Player.find_local(get_tree())


func _ready() -> void:
	add_to_group("commander")
	for kind: Turret.Kind in _build_buttons:
		_build_buttons[kind].pressed.connect(_build.bind(kind))
		_build_buttons[kind].mouse_entered.connect(_hover.bind(kind))
		_build_buttons[kind].mouse_exited.connect(_hover.bind(-1))
	waves.boss_appeared.connect(_watch_boss)
	%UpgradeButton.pressed.connect(_upgrade)
	%UseButton.pressed.connect(func() -> void: _use_turret(_pad.turret))
	%SellButton.pressed.connect(_sell)
	%StrikeButton.pressed.connect(_toggle_strike)
	waves.credits_changed.connect(func(_credits: int) -> void: _update_panel())
	waves.core.health.changed.connect(_on_core_changed)
	_on_core_changed(waves.core.health.current, waves.core.health.maximum)
	_set_mode(Mode.HERO)


func _process(delta: float) -> void:
	if mode == Mode.TURRET and not is_instance_valid(_turret):
		_set_mode(Mode.HERO)
	if mode == Mode.COMMAND and _is_controlled:
		var input: Vector2 = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		position += Vector3(input.x, 0.0, input.y) * move_speed * (_height / 38.0) * delta
		position.x = clampf(position.x, limits.position.x, limits.end.x)
		position.z = clampf(position.z, limits.position.y, limits.end.y)
	_camera.position = _camera.position.lerp(Vector3(0.0, _height, _height * 0.62), 1.0 - exp(-10.0 * delta))
	_strike_time = maxf(_strike_time - delta, 0.0)
	if _is_striking:
		$StrikeRing.global_position = _get_ground_point(get_viewport().get_mouse_position())
	_update_labels()


func _unhandled_input(event: InputEvent) -> void:
	if not _is_controlled:
		return
	if event.is_action_pressed("commander"):
		_set_mode(Mode.HERO if mode == Mode.COMMAND else Mode.COMMAND)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("interact"):
		_interact()
	elif mode != Mode.COMMAND:
		return
	elif event.is_action_pressed("strike"):
		_toggle_strike()
	elif event.is_action_pressed("sell") and _pad and _pad.turret:
		_sell()
	elif event is InputEventMouseMotion and event.button_mask & (MOUSE_BUTTON_MASK_MIDDLE | MOUSE_BUTTON_MASK_RIGHT):
		# Карту можно тащить мышью.
		position -= Vector3(event.relative.x, 0.0, event.relative.y) * _height * 0.0011
	elif event is InputEventMouseButton and event.pressed:
		match event.button_index:
			MOUSE_BUTTON_LEFT:
				if _is_striking:
					_strike(_get_ground_point(event.position))
				else:
					_select(_find_pad(event.position))
			MOUSE_BUTTON_RIGHT:
				_set_striking(false)
			MOUSE_BUTTON_WHEEL_UP:
				_height = maxf(_height * 0.88, min_height)
			MOUSE_BUTTON_WHEEL_DOWN:
				_height = minf(_height / 0.88, max_height)
	else:
		_press_slot(event)


func is_controlled() -> bool:
	return _is_controlled


## Клавиши 1–4: на пустой площадке строят, у башни 1 — улучшить.
func _press_slot(event: InputEvent) -> void:
	if _pad == null:
		return
	for i in _build_buttons.size():
		if not event.is_action_pressed("slot_%d" % (i + 1)):
			continue
		if _pad.turret == null:
			_build(_build_buttons.keys()[i])
		elif i == 0:
			_upgrade()


## Точка на земле под курсором.
func _get_ground_point(point: Vector2) -> Vector3:
	var from: Vector3 = _camera.project_ray_origin(point)
	var direction: Vector3 = _camera.project_ray_normal(point)
	var hit: Variant = Plane(Vector3.UP, 0.0).intersects_ray(from, direction)
	return hit if hit else Vector3.ZERO


func _toggle_strike() -> void:
	_set_striking(not _is_striking and _strike_time <= 0.0 and waves.credits >= STRIKE_COST)


func _set_striking(value: bool) -> void:
	_is_striking = value
	$StrikeRing.visible = value
	if value:
		_select(null)


func _strike(point: Vector3) -> void:
	_set_striking(false)
	if not waves.pay(STRIKE_COST):
		return
	_strike_time = STRIKE_COOLDOWN
	var strike: OrbitalStrike = STRIKE.instantiate()
	strike.position = point
	get_parent().add_child(strike)


func _hover(kind: int) -> void:
	_hovered_kind = kind
	_update_range()


## Круг дальности: у выбранной башни или у той, которую хотим построить.
func _update_range() -> void:
	var kind: int = _hovered_kind
	if _pad and _pad.turret:
		kind = _pad.turret.kind
	$RangeRing.visible = _pad != null and kind >= 0
	if $RangeRing.visible:
		$RangeRing.global_position = _pad.global_position + Vector3.UP * 0.2
		$RangeRing.scale = Vector3.ONE * Turret.RANGE[kind]


## Меню паузы забирает управление и возвращает его обратно.
func set_controlled(value: bool) -> void:
	_is_controlled = value
	if value:
		_set_mode(mode)
	else:
		_hero.set_controlled(false)


func _set_mode(value: Mode) -> void:
	if is_instance_valid(_turret):
		_turret.set_manual(false)
	mode = value
	_hero.set_controlled(mode == Mode.HERO)
	match mode:
		Mode.HERO:
			_turret = null
			_hero.get_camera().make_current()
		Mode.COMMAND:
			_turret = null
			_camera.make_current()
		Mode.TURRET:
			_turret.set_manual(true)
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_set_striking(false)
	_select(null)
	%StrikeButton.visible = mode == Mode.COMMAND
	get_tree().call_group("crosshair", "set_visible", mode != Mode.COMMAND)


func _interact() -> void:
	if mode == Mode.TURRET:
		_set_mode(Mode.HERO)
	elif mode == Mode.COMMAND:
		if _pad and _pad.turret:
			_use_turret(_pad.turret)
	else:
		_use_turret(_find_near_turret())


func _use_turret(turret: Turret) -> void:
	if turret:
		_set_mode(Mode.HERO)
		_turret = turret
		_set_mode(Mode.TURRET)


## Башня, до которой герой может дотянуться.
func _find_near_turret() -> Turret:
	if not _hero.health.is_alive():
		return null
	for turret: Turret in get_tree().get_nodes_in_group("turrets"):
		if turret.global_position.distance_to(_hero.global_position) < USE_DISTANCE:
			return turret
	return null


## Площадка под курсором.
func _find_pad(point: Vector2) -> TowerPad:
	var best: TowerPad = null
	var best_distance: float = CLICK_DISTANCE
	for pad: TowerPad in get_tree().get_nodes_in_group("tower_pads"):
		if _camera.is_position_behind(pad.global_position):
			continue
		var distance: float = _camera.unproject_position(pad.global_position + Vector3.UP * 0.6).distance_to(point)
		if distance < best_distance:
			best = pad
			best_distance = distance
	return best


func _select(pad: TowerPad) -> void:
	_pad = pad
	$Selection.visible = pad != null
	if pad:
		$Selection.global_position = pad.global_position
	_update_panel()


func _build(kind: Turret.Kind) -> void:
	if _pad and _pad.turret == null and waves.pay(Turret.COSTS[kind]):
		_pad.build(kind)
		_update_panel()


func _upgrade() -> void:
	if _pad.turret.can_upgrade() and waves.pay(_pad.turret.get_upgrade_cost()):
		_pad.turret.upgrade()
		_update_panel()


func _sell() -> void:
	var refund: int = _pad.turret.get_refund()
	_pad.sell()
	waves.credits += refund
	_update_panel()


func _update_panel() -> void:
	_update_range()
	%Panel.visible = _pad != null
	if _pad == null:
		return
	var turret: Turret = _pad.turret
	%PanelTitle.text = turret.get_title() if turret else "Построить башню"
	for button: Button in _build_buttons.values():
		button.visible = turret == null
	for button: Button in [%UpgradeButton, %UseButton, %SellButton]:
		button.visible = turret != null
	if turret:
		%UpgradeButton.text = "1  Улучшить: %d" % turret.get_upgrade_cost() if turret.can_upgrade() else "Лучший уровень"
		%UpgradeButton.disabled = not turret.can_upgrade() or waves.credits < turret.get_upgrade_cost()
		%SellButton.text = "X  Продать: +%d" % turret.get_refund()
	else:
		for kind: Turret.Kind in _build_buttons:
			_build_buttons[kind].text = "%d  %s: %d\n%s" % [kind + 1, Turret.NAMES[kind], Turret.COSTS[kind], Turret.HINTS[kind]]
			_build_buttons[kind].disabled = waves.credits < Turret.COSTS[kind]


func _update_labels() -> void:
	%Credits.text = "Кредиты: %d" % waves.credits
	var text: String = ""
	match mode:
		Mode.HERO:
			text = "Tab — командир     V — вид от первого лица"
			if _find_near_turret():
				text = "E — сесть за башню     " + text
			if not _hero.health.is_alive():
				text = "Герой вернётся через несколько секунд     Tab — командир"
		Mode.COMMAND:
			text = "Клик по кругу — башня     WASD и мышь — камера     Tab — герой"
			if _is_striking:
				text = "Клик — ударить сюда     Правая кнопка — отмена"
			%StrikeButton.text = "R  Удар с орбиты: %d" % STRIKE_COST if _strike_time <= 0.0 else "Удар с орбиты через %d с" % ceili(_strike_time)
			%StrikeButton.disabled = _strike_time > 0.0 or waves.credits < STRIKE_COST
		Mode.TURRET:
			text = "ЛКМ — огонь     E — выйти     Tab — командир"
	if waves.is_preparing():
		text = "Через %d с: %s     Enter — начать сейчас\n%s" % [waves.get_seconds_to_wave(), waves.get_next_wave_text(), text]
	%Hint.text = text


## Показывает здоровье босса, пока он жив.
func _watch_boss(boss: Monster) -> void:
	%BossBar.max_value = boss.health.maximum
	%BossBar.value = boss.health.current
	%BossBar.show()
	boss.health.changed.connect(func(current: int, _maximum: int) -> void: %BossBar.value = current)
	boss.health.died.connect(%BossBar.hide)
	boss.health.died.connect(_slow_down)
	$AlarmSound.play()
	get_tree().call_group("player_ui", "show_big", "БОСС!")


## Гибель босса видна в замедлении.
func _slow_down() -> void:
	Engine.time_scale = 0.3
	await get_tree().create_timer(1.1, true, false, true).timeout
	Engine.time_scale = 1.0


func _exit_tree() -> void:
	Engine.time_scale = 1.0


func _on_core_changed(current: int, maximum: int) -> void:
	%CoreBar.max_value = maximum
	%CoreBar.value = current
	%CoreLabel.text = "База: %d" % current
