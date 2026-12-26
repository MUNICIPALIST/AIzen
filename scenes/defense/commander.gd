class_name Commander
extends Node3D
## Режим командира: вид сверху, стройка и выбор, кем управлять.
## Tab — герой или вид сверху. E — сесть за башню или выйти из неё.
## Башню можно поставить на любое ровное место: выбери её кнопкой или
## клавишей 1–4, и за курсором пойдёт прозрачная модель.
## Сам ничего не покупает, а просит DefenseWaves: по сети решает сервер.

enum Mode {
	HERO, ## Бегаем героем.
	COMMAND, ## Смотрим сверху и строим.
	TURRET, ## Управляем башней.
	FIGHTER, ## Вселились в бойца. Только в «Двух базах».
	BRIDGE, ## Командуем базой с мостика.
}

@export var waves: DefenseWaves
@export var move_speed: float = 26.0
## Высота камеры: ближе и дальше колёсиком мыши.
@export var min_height: float = 14.0
@export var max_height: float = 80.0
## Границы, за которые камера не улетает.
@export var limits := Rect2(-34, -48, 68, 98)

## Ближе этого герой может сесть за башню.
const USE_DISTANCE: float = 3.5
## На каком расстоянии от башни (в пикселях) засчитываем клик.
const CLICK_DISTANCE: float = 55.0

const STAGE: PackedScene = preload("res://scenes/defense/model_stage.tscn")
const CAN_BUILD := Color(0.35, 1.0, 0.55, 0.5)
const CANNOT_BUILD := Color(1.0, 0.25, 0.2, 0.5)
const NOWHERE := Vector3(0, -1000, 0)

var mode: Mode = Mode.HERO
var _boss: Boss

var _height: float = 38.0
var _pad: TowerPad
## Наша база.
var _core: Structure
var _turret: Turret
var _fighter := FighterView.new()
var _big_map := BigMap.new()
var _bridge: BaseBridge
var _bridge_view := BridgeView.new()
var _is_leaving: bool = false
var _is_controlled: bool = true
## Командир выбирает, куда ударить с орбиты.
var _is_striking: bool = false
## Какую башню ставим сейчас. Минус один — никакую.
var _placing: int = -1
var _ghost: Node3D
var _ghost_point: Vector3 = NOWHERE
var _place_problem: String = ""
## Сколько осталось до возвращения героя.
var _return_time: float = 0.0

@onready var _camera: Camera3D = $Camera
var _build_buttons: Dictionary[Turret.Kind, Button] = {}
## В сетевой игре герой появляется не сразу.
@onready var _hero: Player = Player.find_local(get_tree())


func _ready() -> void:
	HudLayout.bind("base", [%CoreLabel, %CoreBar])
	HudLayout.bind("money", [%Credits])
	HudLayout.bind("map", [$UI/Minimap])
	HudLayout.bind("tips", [%Hint])
	add_to_group("commander")
	add_child(_fighter)
	var instruments := RoverView.new()
	instruments.add_to_group("rover_view")
	$UI.add_child(instruments)
	$UI.add_child(_bridge_view)
	var map_layer := CanvasLayer.new()
	map_layer.layer = 2
	add_child(map_layer)
	_big_map.commander = self
	map_layer.add_child(_big_map)
	_big_map.visibility_changed.connect(func() -> void: $UI/Minimap.visible = not _big_map.visible)
	add_to_group("player_ui")
	for kind: Turret.Kind in Turret.NAMES:
		_add_build_button(kind)
	waves.boss_appeared.connect(_watch_boss)
	%UpgradeButton.pressed.connect(_upgrade.bind(0))
	%PathButton.pressed.connect(_upgrade.bind(1))
	%UseButton.pressed.connect(func() -> void: _use_turret(_pad.turret))
	%SellButton.pressed.connect(_sell)
	%StrikeButton.pressed.connect(_toggle_strike)
	%CommandButtons.hide()
	%BaseButton.hide()
	waves.credits_changed.connect(func(_credits: int) -> void: _update_panel())
	_watch_core(waves.get_own_core())
	if _hero:
		_take_side()
		_set_mode(Mode.HERO)
	else:
		_select(null)


## Наш герой вошёл в сетевую игру.
func watch(hero: Player) -> void:
	_hero = hero
	waves.watch(hero)
	_take_side()
	_set_mode(Mode.HERO)


## Каждая команда смотрит на карту со своей стороны: своя база внизу экрана.
func _take_side() -> void:
	_watch_core(waves.get_own_core())
	if Network.is_bases:
		rotation.y = Team.get_turn(_hero.team)
		position = Vector3(0, position.y, position.length()).rotated(Vector3.UP, rotation.y)


func _watch_core(core: Structure) -> void:
	if _core:
		_core.health.changed.disconnect(_on_core_changed)
		_core.guard.changed.disconnect(_update_core)
		_core.town.changed.disconnect(_update_all)
	_core = core
	_core.health.changed.connect(_on_core_changed)
	_core.guard.changed.connect(_update_core)
	_core.town.changed.connect(_update_all)
	_on_core_changed(_core.health.current, _core.health.maximum)


func _process(delta: float) -> void:
	if is_instance_valid(_boss) and %BossBar.visible:
		%BossLabel.text = _boss.get_status()
	if _hero == null:
		return
	if mode == Mode.TURRET and _is_turret_lost():
		_set_mode(Mode.HERO)
	if mode == Mode.FIGHTER and _fighter.is_lost(_hero.peer_id):
		_set_mode(Mode.HERO)
	_watch_bridge()
	if $Selection.visible and (not is_instance_valid(_pad) or _pad.turret == null):
		# Выбранную башню сломали или продали.
		_select(null)
	if mode == Mode.COMMAND and _is_controlled:
		var input: Vector2 = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		position += basis * Vector3(input.x, 0.0, input.y) * move_speed * (_height / 38.0) * delta
		position.x = clampf(position.x, limits.position.x, limits.end.x)
		position.z = clampf(position.z, limits.position.y, limits.end.y)
	_camera.position = _camera.position.lerp(Vector3(0.0, _height, _height * 0.62), 1.0 - exp(-10.0 * delta))
	if _is_striking:
		$StrikeRing.global_position = _get_ground_point(get_viewport().get_mouse_position())
	if _placing >= 0:
		_update_ghost()
	_return_time = maxf(_return_time - delta, 0.0) if not _hero.health.is_alive() else waves.get_respawn_time(_hero)
	_update_labels()


func _unhandled_input(event: InputEvent) -> void:
	if _hero == null or not _is_controlled:
		return
	if event.is_action_pressed("commander"):
		_set_mode((Mode.BRIDGE if _bridge else Mode.HERO) if mode == Mode.COMMAND else Mode.COMMAND)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("interact"):
		_interact()
	elif mode != Mode.COMMAND:
		return
	elif event.is_action_pressed("strike"):
		_toggle_strike()
	elif event.is_action_pressed("sell") and _pad:
		_sell()
	elif event is InputEventMouseMotion and event.button_mask & (MOUSE_BUTTON_MASK_MIDDLE | MOUSE_BUTTON_MASK_RIGHT):
		# Карту можно тащить мышью.
		position -= basis * Vector3(event.relative.x, 0.0, event.relative.y) * _height * 0.0011
	elif event is InputEventMouseButton and event.pressed:
		match event.button_index:
			MOUSE_BUTTON_LEFT:
				if _is_striking:
					_strike(_get_ground_point(event.position))
				elif _placing >= 0:
					_place()
				else:
					_select(_find_pad(event.position))
			MOUSE_BUTTON_RIGHT:
				_set_striking(false)
				_stop_placing()
			MOUSE_BUTTON_WHEEL_UP:
				_height = maxf(_height * 0.88, min_height)
			MOUSE_BUTTON_WHEEL_DOWN:
				_height = minf(_height / 0.88, max_height)
	else:
		_press_slot(event)


## Место под курсором: туда командир зовёт свою армию.
func get_pointed_place() -> Vector3:
	return _get_ground_point(get_viewport().get_mouse_position())


func is_controlled() -> bool:
	return _is_controlled


## Клавиши 1–7 выбирают, что строить (в «Двух базах» 5–9 заняты бойцами). Если выбрана башня, 1 её улучшает.
func _press_slot(event: InputEvent) -> void:
	for i in 4 if Network.is_bases else _build_buttons.size():
		if not event.is_action_pressed("slot_%d" % (i + 1)):
			continue
		if _pad == null:
			_start_placing(i)
		elif i <= 1:
			_upgrade(i)


# --- Стройка ---

func _start_placing(kind: int) -> void:
	if waves.credits < Turret.COSTS[kind] or not _is_open(kind):
		%DenySound.play()
		return
	_set_striking(false)
	_stop_placing()
	_select(null)
	_placing = kind
	_ghost = Node3D.new()
	_ghost.top_level = true
	var model: Node3D = TurretModel.MODELS[kind].instantiate()
	model.position.y = TowerPad.HEIGHT
	_ghost.add_child(model)
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		mesh.material_override = $GhostBase.get_surface_override_material(0)
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_hide_upgrades(model)
	add_child(_ghost)
	$GhostBase.show()
	_update_ghost()
	_update_panel()


## Открыта ли эта башня уровнем базы.
func _is_open(kind: int) -> bool:
	return waves.is_tower_open(kind, waves.get_team())


func _add_build_button(kind: Turret.Kind) -> void:
	var button := Button.new()
	button.custom_minimum_size = Vector2(264, 48)
	button.toggle_mode = true
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.focus_mode = Control.FOCUS_NONE
	button.theme_type_variation = &"Slot"
	button.add_theme_constant_override("icon_max_width", 40)
	button.add_theme_font_size_override("font_size", 14)
	button.pressed.connect(_start_placing.bind(kind))
	%Builds.add_child(button)
	_build_buttons[kind] = button
	_add_icon(kind)


func _stop_placing() -> void:
	if _placing < 0:
		return
	_placing = -1
	_ghost.queue_free()
	$GhostBase.hide()
	_update_panel()


## Ведёт прозрачную башню за курсором и проверяет, можно ли здесь строить.
func _update_ghost() -> void:
	var mouse: Vector2 = get_viewport().get_mouse_position()
	var from: Vector3 = _camera.project_ray_origin(mouse)
	var query := PhysicsRayQueryParameters3D.create(from, from + _camera.project_ray_normal(mouse) * 300.0, 1)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	_ghost_point = hit.position if hit else NOWHERE
	# Гнёзда на стенах базы ловим по экрану: башня сама встаёт в ближнее.
	var nearest: float = CLICK_DISTANCE
	for place: Vector3 in _core.town.get_mounts():
		var distance: float = _camera.unproject_position(place).distance_to(mouse)
		if distance < nearest and not _camera.is_position_behind(place):
			nearest = distance
			_ghost_point = place
	_place_problem = waves.get_place_problem(_ghost_point, _hero.team) if _ghost_point != NOWHERE else "За краем карты"
	if _place_problem.is_empty() and waves.credits < Turret.COSTS[_placing]:
		_place_problem = "Не хватает кредитов"
	_ghost.global_position = _ghost_point
	$GhostBase.global_position = _ghost_point + Vector3.UP * TowerPad.HEIGHT * 0.5
	var material: StandardMaterial3D = $GhostBase.get_surface_override_material(0)
	material.albedo_color = CAN_BUILD if _place_problem.is_empty() else CANNOT_BUILD
	_update_range()


func _place() -> void:
	_update_ghost()
	if _place_problem:
		%DenySound.play()
		return
	waves.request_tower(_placing, _ghost_point)
	# Остаёмся в стройке, пока хватает на ещё одну такую же.
	if waves.credits < Turret.COSTS[_placing] * (2 if Network.is_online() else 1):
		_stop_placing()


## Маленькая картинка башни на кнопке.
func _add_icon(kind: Turret.Kind) -> void:
	var stage: ModelStage = STAGE.instantiate()
	add_child(stage)
	var model: Node3D = TurretModel.MODELS[kind].instantiate()
	_hide_upgrades(model)
	_build_buttons[kind].icon = stage.take_picture(model, 96)


func _hide_upgrades(model: Node3D) -> void:
	for part: String in ["L2", "L3"]:
		if model.find_child(part):
			model.find_child(part).hide()


# --- Удар с орбиты ---

## Точка на земле под курсором.
func _get_ground_point(point: Vector2) -> Vector3:
	var from: Vector3 = _camera.project_ray_origin(point)
	var direction: Vector3 = _camera.project_ray_normal(point)
	var hit: Variant = Plane(Vector3.UP, 0.0).intersects_ray(from, direction)
	return hit if hit else Vector3.ZERO


func _toggle_strike() -> void:
	_set_striking(not _is_striking and waves.get_strike_time() <= 0.0 and waves.credits >= DefenseWaves.STRIKE_COST)


func _set_striking(value: bool) -> void:
	_is_striking = value
	$StrikeRing.visible = value
	if value:
		_stop_placing()
		_select(null)


func _strike(point: Vector3) -> void:
	_set_striking(false)
	waves.request_strike(point)


## Круг дальности: у выбранной башни или у той, которую хотим построить.
func _update_range() -> void:
	var kind: int = -1
	var point: Vector3 = _ghost_point
	if _placing >= 0:
		kind = _placing
	elif _pad and _pad.turret:
		kind = _pad.turret.kind
		point = _pad.global_position
	$RangeRing.visible = kind >= 0
	if kind >= 0:
		$RangeRing.global_position = point + Vector3.UP * 0.2
		$RangeRing.scale = Vector3.ONE * (_pad.turret.get_reach() if _placing < 0 else Turret.RANGE[kind] * Turret.range_factor * float(Turret.boosts[waves.get_team()].get("reach", 1.0)))


## Меню паузы забирает управление и возвращает его обратно.
func set_controlled(value: bool) -> void:
	_is_controlled = value
	_fighter.is_controlled = value
	if _bridge:
		_bridge.is_controlled = value
	if _hero == null:
		return
	if value:
		_set_mode(mode)
	else:
		_hero.set_controlled(false)


func _set_mode(value: Mode) -> void:
	if is_instance_valid(_turret) and value != Mode.TURRET:
		_turret.set_manual(false)
		if mode == Mode.TURRET:
			waves.request_drive(0)
	if mode == Mode.FIGHTER and value != Mode.FIGHTER:
		_fighter.stop()
	# С мостика можно взглянуть на карту сверху и вернуться, а остальное — уже выход.
	if _bridge and value not in [Mode.BRIDGE, Mode.COMMAND]:
		_bridge.stop()
		_bridge.request_board(false)
		_bridge = null
		_is_leaving = true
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
		Mode.FIGHTER:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		Mode.BRIDGE:
			_bridge.start(_bridge_view)
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_set_striking(false)
	_stop_placing()
	_select(null)
	%CommandButtons.visible = mode == Mode.COMMAND
	%StrikeButton.visible = mode == Mode.COMMAND
	%BaseButton.visible = mode == Mode.COMMAND
	get_tree().call_group("crosshair", "set_visible", mode not in [Mode.COMMAND, Mode.BRIDGE])


func _interact() -> void:
	if mode >= Mode.TURRET:
		_set_mode(Mode.HERO)
	elif mode == Mode.COMMAND:
		if _pad and _pad.turret:
			_use_turret(_pad.turret)
		else:
			_use_fighter(_find_fighter(get_viewport().get_mouse_position()))
	elif _hero.vehicle:
		_hero.vehicle.request_exit()
	elif _find_rover():
		_find_rover().request_enter()
	elif _find_near_turret():
		var turret: Turret = _find_near_turret()
		if turret.lift > 0.0 and not turret.is_on_deck(_hero.global_position):
			_hero.teleport(turret.get_deck_point(_hero.global_position))
		else:
			_use_turret(turret)
	elif _is_near_bridge():
		_core.town.bridge.request_board(true)
	elif _find_flood():
		_find_flood().request()
	else:
		_use_fighter(_find_near_fighter())


## Машина рядом. С площадки башни до неё не дотянуться.
func _find_rover() -> Rover:
	return null if _hero.is_on_deck() else Rover.find_near(_hero)


## Кто на мостике, решает сервер: ждём его ответа и только потом меняем вид.
func _watch_bridge() -> void:
	var is_mine: bool = _core.town != null and _core.town.bridge.driver == _hero.peer_id
	if not is_mine:
		_is_leaving = false
		if _bridge:
			_bridge.stop()
			_bridge = null
			_set_mode(Mode.HERO)
	elif _bridge == null and not _is_leaving:
		_bridge = _core.town.bridge
		_bridge.is_controlled = _is_controlled
		_set_mode(Mode.BRIDGE)


## Герой у стены базы, а мостик построен и свободен.
## Пульт шлюза рядом. Он есть только на карте «Плотина».
func _find_flood() -> Flood:
	var flood: Flood = Flood.find(get_tree())
	return flood if flood and flood.is_near(_hero) else null


func _is_near_bridge() -> bool:
	if not _hero.health.is_alive() or _hero.vehicle or not _core.town or not _core.town.bridge.is_open() or _core.town.bridge.driver != 0:
		return false
	var offset: Vector3 = _hero.global_position - _core.global_position
	return Vector2(offset.x, offset.z).length() < _core.radius + 2.5


func _use_turret(turret: Turret) -> void:
	if turret and turret.driver == 0:
		_set_mode(Mode.HERO)
		_turret = turret
		_set_mode(Mode.TURRET)
		waves.request_drive((turret.get_parent() as TowerPad).id)


# --- Вселение в бойца ---

func _use_fighter(robot: Robot) -> void:
	if robot == null:
		return
	_set_mode(Mode.FIGHTER)
	_fighter.start(robot)


## Можно ли вселиться: свой, живой и свободный.
func _is_free(robot: Robot) -> bool:
	return robot.pilot != null and robot.pilot.driver == 0 and robot.team == _hero.team and robot.health.is_alive()


## Боец рядом с героем.
func _find_near_fighter() -> Robot:
	if not Network.is_bases or not _hero.health.is_alive():
		return null
	var best: Robot = null
	var best_distance: float = 5.0
	for robot: Robot in get_tree().get_nodes_in_group("enemies"):
		var distance: float = (robot.global_position - _hero.global_position).slide(Vector3.UP).length()
		if _is_free(robot) and distance < best_distance:
			best = robot
			best_distance = distance
	return best


## Боец под курсором на виде сверху.
func _find_fighter(point: Vector2) -> Robot:
	if not Network.is_bases:
		return null
	var best: Robot = null
	var best_distance: float = CLICK_DISTANCE
	for robot: Robot in get_tree().get_nodes_in_group("enemies"):
		if not _is_free(robot) or _camera.is_position_behind(robot.global_position):
			continue
		var distance: float = _camera.unproject_position(robot.get_aim_point()).distance_to(point)
		if distance < best_distance:
			best = robot
			best_distance = distance
	return best


## Башню разрушили, продали, или товарищ успел сесть в неё первым.
func _is_turret_lost() -> bool:
	return not is_instance_valid(_turret) or _turret.is_queued_for_deletion() or _turret.driver not in [0, _hero.peer_id]


## Башня, до которой герой может дотянуться.
func _find_near_turret() -> Turret:
	if not _hero.health.is_alive() or _hero.vehicle:
		return null
	for turret: Turret in get_tree().get_nodes_in_group("turrets"):
		if turret.team != _hero.team or turret.is_mounted:
			continue
		if turret.is_on_deck(_hero.global_position) or turret.get_foot().distance_to(_hero.global_position) < USE_DISTANCE:
			return turret
	return null


## Башня под курсором.
func _find_pad(point: Vector2) -> TowerPad:
	var best: TowerPad = null
	var best_distance: float = CLICK_DISTANCE
	for pad: TowerPad in get_tree().get_nodes_in_group("tower_pads"):
		if pad.turret.team != _hero.team or _camera.is_position_behind(pad.global_position):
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


## На третьем уровне два пути: клавиши 1 и 2. На остальных работает только 1.
func _upgrade(path: int) -> void:
	if _pad.turret.needs_path():
		waves.request_upgrade(_pad.id, path)
	elif path == 0:
		waves.request_upgrade(_pad.id)


func _sell() -> void:
	waves.request_sell(_pad.id)


func _update_panel() -> void:
	_update_range()
	%Panel.visible = mode == Mode.COMMAND
	var turret: Turret = _pad.turret if _pad else null
	%PanelTitle.text = turret.get_title() if turret else "Построить башню"
	for button: Button in [%UpgradeButton, %UseButton, %SellButton]:
		button.visible = turret != null
	%PathButton.visible = turret != null and turret.needs_path()
	for kind: Turret.Kind in _build_buttons:
		var button: Button = _build_buttons[kind]
		button.visible = turret == null
		var number: String = "%d  " % (kind + 1) if kind < 4 or not Network.is_bases else ""
		if _is_open(kind):
			button.text = "%s%s: %d\n%s" % [number, Turret.NAMES[kind], Turret.COSTS[kind], Turret.HINTS[kind]]
		else:
			button.text = "%s%s\n%s" % [number, Turret.NAMES[kind], "нужна база %d уровня" % Turret.BASE_LEVELS[kind]]
		button.disabled = waves.credits < Turret.COSTS[kind] or not _is_open(kind)
		button.set_pressed_no_signal(kind == _placing)
	if turret:
		%UpgradeButton.text = "1  Улучшить: %d" % turret.get_upgrade_cost() if turret.can_upgrade() else ("Лучший уровень" if turret.level >= Turret.MAX_LEVEL else "Дальше — с базой %d уровня" % (turret.level + 1))
		%UpgradeButton.disabled = not turret.can_upgrade() or waves.credits < turret.get_upgrade_cost()
		if turret.needs_path():
			for i in 2:
				var path: Dictionary = TurretPaths.LIST[turret.kind][i]
				var button: Button = [%UpgradeButton, %PathButton][i]
				button.text = "%d  %s: %d\n%s" % [i + 1, path.title, turret.get_upgrade_cost(), path.hint]
				button.add_theme_color_override("font_color", TurretPaths.COLORS[i].lerp(Color.WHITE, 0.35))
			%PathButton.disabled = %UpgradeButton.disabled
		else:
			%UpgradeButton.remove_theme_color_override("font_color")
		%UseButton.disabled = turret.driver != 0
		%SellButton.text = "X  Продать: +%d" % turret.get_refund()


func _update_labels() -> void:
	%Credits.text = "Кредиты: %d" % waves.credits
	# Подсказки с клавишами видны, только если игрок включил подробный экран.
	var is_full: bool = HudLayout.is_full
	var is_low: bool = is_full or Network.is_bases
	%Credits.offset_top = 52.0 if is_low else 17.0
	%Credits.offset_bottom = 82.0 if is_low else 47.0
	%Credits.offset_left = -320.0
	%Credits.offset_right = -26.0
	if is_low and mode == Mode.COMMAND:
		# Справа панель стройки, она закрыла бы число.
		%Credits.offset_top = 104.0
		%Credits.offset_bottom = 134.0
		%Credits.offset_left = -560.0
		%Credits.offset_right = -372.0
	var text: String = ""
	match mode:
		Mode.HERO:
			text = "Tab — командир    V — вид    Ctrl — сесть    Z — лечь" if is_full else ""
			if _hero.vehicle:
				text = tr(_hero.vehicle.get_help())
			elif _find_rover():
				text = _find_rover().get_offer() + "     " + text
			elif _find_near_turret():
				var near: Turret = _find_near_turret()
				text = ("E — на площадку башни     " if near.lift > 0.0 and not near.is_on_deck(_hero.global_position) else "E — сесть за башню     ") + text
			elif _is_near_bridge():
				text = "E — на командный мостик     " + text
			elif _find_flood():
				var wait: int = _find_flood().get_wait()
				text = ("Озеро набирается: %d с" % wait if wait > 0 else "E — открыть шлюз и смыть врагов") + "     " + text
			elif _find_near_fighter():
				text = tr("E — вселиться: %s" % _find_near_fighter().get_title()) + "     " + text
			if not _hero.health.is_alive():
				text = "Герой вернётся через %d с" % ceili(_return_time) + ("     Tab — командир" if is_full else "")
		Mode.COMMAND:
			text = "1–7 — построить     Клик по башне — улучшить\nWASD и колёсико — камера     Tab — герой" if is_full else ""
			if _is_striking:
				text = "Клик — ударить сюда     Правая кнопка — отмена"
			elif _placing >= 0:
				text = "%s     Правая кнопка — отмена" % (_place_problem if _place_problem else "Клик — построить здесь")
			elif _find_fighter(get_viewport().get_mouse_position()):
				text = tr("E — вселиться: %s" % _find_fighter(get_viewport().get_mouse_position()).get_title())
			var wait: float = waves.get_strike_time()
			%StrikeButton.text = "R  Удар с орбиты: %d" % DefenseWaves.STRIKE_COST if wait <= 0.0 else "Удар с орбиты через %d с" % ceili(wait)
			%StrikeButton.disabled = wait > 0.0 or waves.credits < DefenseWaves.STRIKE_COST
		Mode.TURRET:
			text = "ЛКМ — огонь     E — выйти     Tab — командир" if is_full else "E — выйти"
		Mode.BRIDGE:
			text = tr("E — выйти     V — вид     Shift — ближе     Пробел — автонаведение     Tab — карта")
		Mode.FIGHTER:
			if not _fighter.is_lost(_hero.peer_id):
				var robot: Robot = _fighter.robot
				text = "%s: %d / %d     %s" % [tr(robot.get_title()), robot.health.current, robot.health.maximum, tr("E — выйти")]
	if waves.is_preparing():
		var from: String = waves.get_portals_text()
		var twist: Dictionary = WaveTwist.KINDS[waves.twist]
		var rule: String = "%s: %s\n" % [twist.title.to_upper(), twist.hint] if twist.title else ""
		if rule and mode == Mode.HERO:
			text = "Tab — командир" if is_full else ""
		if not is_full:
			%Hint.text = "%sВолна через %d с: %s%s" % [text + "\n" if text else "", waves.get_seconds_to_wave(), waves.get_next_wave_text(), "  ·  " + from if from else ""]
			return
		text = "%sЧерез %d с: %s     Enter — начать сейчас\n%s%s" % [rule, waves.get_seconds_to_wave(), waves.get_next_wave_text(), "Порталы: %s     " % from if from else "", text]
	%Hint.text = text


## Показывает здоровье босса, пока он жив.
func _watch_boss(boss: Boss) -> void:
	_boss = boss
	if mode == Mode.HERO and _hero.health.is_alive():
		BossIntro.start(boss, _hero)
	%BossBar.max_value = boss.health.maximum
	%BossBar.value = boss.health.current
	%BossBar.show()
	boss.health.changed.connect(func(current: int, _maximum: int) -> void: %BossBar.value = current)
	%PhaseOne.position.x = %BossBar.size.x * Boss.PHASES[0]
	%PhaseTwo.position.x = %BossBar.size.x * Boss.PHASES[1]
	boss.health.died.connect(%BossBar.hide)
	boss.health.died.connect(_slow_down)
	$AlarmSound.play()


## Гибель босса видна в замедлении.
func _slow_down() -> void:
	# По сети замедлять нельзя: у товарищей время идёт как обычно.
	if Network.is_online():
		return
	Engine.time_scale = 0.3
	await get_tree().create_timer(1.1, true, false, true).timeout
	Engine.time_scale = 1.0


func _exit_tree() -> void:
	Engine.time_scale = 1.0


## Новый уровень базы: открылись башни, выросли дальности.
func _update_all() -> void:
	_update_core()
	_update_panel()


func _update_core() -> void:
	_on_core_changed(_core.health.current, _core.health.maximum)


func _on_core_changed(current: int, maximum: int) -> void:
	if _core.town:
		%BaseButton.text = "H  База: уровень %d" % _core.town.level
	%CoreBar.max_value = maximum
	%CoreBar.value = current
	%CoreLabel.text = "База: %d%s" % [current, _core.guard.get_shield_text() if _core.guard else ""]
