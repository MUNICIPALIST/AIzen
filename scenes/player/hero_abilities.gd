class_name HeroAbilities
extends Node3D
## Способность героя (клавиша Q). Выбирают одну в окне прокачки.
## Движется герой сразу на своём компьютере, поэтому нет задержки.
## Лечение, взрывы и ослепление считает сервер. Он же следит за перезарядкой.

enum Kind { TELEPORT, INVISIBILITY, GRENADE, HEAL, XRAY, BLIND, DASH, DOME, CHRONO, HOLE, ZAP, RAGE, HOOK }

const TITLES: Dictionary[Kind, String] = {
	Kind.TELEPORT: "Телепорт", Kind.INVISIBILITY: "Невидимость", Kind.GRENADE: "Суперграната",
	Kind.HEAL: "Суперлечение", Kind.XRAY: "Рентген", Kind.BLIND: "Ослепление", Kind.DASH: "Рывок",
	Kind.DOME: "Энергокупол", Kind.CHRONO: "Хронополе", Kind.HOLE: "Чёрная дыра",
	Kind.ZAP: "Цепная молния", Kind.RAGE: "Форсаж", Kind.HOOK: "Крюк-кошка",
}
const HINTS: Dictionary[Kind, String] = {
	Kind.TELEPORT: "Держи Q, выбери место до 22 м и отпусти",
	Kind.INVISIBILITY: "Мобы не видят тебя 7 секунд",
	Kind.GRENADE: "Держи Q и отпусти: огромный взрыв и ещё 8",
	Kind.HEAL: "Всё здоровье сразу, потом по 20% каждые 3 с, всего 12 с",
	Kind.XRAY: "3 секунды видно всех врагов сквозь стены",
	Kind.BLIND: "Враги до 25 м не двигаются и не стреляют 5 секунд",
	Kind.DASH: "Три рывка туда, куда смотришь, даже вверх",
	Kind.DOME: "Купол 10 секунд: вражеские заряды внутрь не проходят",
	Kind.CHRONO: "Держи Q и выбери место: там враги 8 с почти стоят",
	Kind.HOLE: "Держи Q и выбери место: стягивает врагов и взрывается",
	Kind.ZAP: "Молния прыгает по 12 врагам рядом",
	Kind.RAGE: "8 секунд: стреляешь вдвое быстрее, отдачи почти нет",
	Kind.HOOK: "Подтянет туда, куда смотришь, до 45 м. Готов через 6 с",
}
const COLORS: Dictionary[Kind, Color] = {
	Kind.TELEPORT: Color(0.6, 0.35, 1.0), Kind.INVISIBILITY: Color(0.5, 0.8, 1.0), Kind.GRENADE: Color(1.0, 0.5, 0.15),
	Kind.HEAL: Color(0.3, 1.0, 0.45), Kind.XRAY: Color(1.0, 0.25, 0.2), Kind.BLIND: Color(1.0, 0.95, 0.6), Kind.DASH: Color(0.3, 0.9, 1.0),
	Kind.DOME: Color(0.3, 0.75, 1.0), Kind.CHRONO: Color(1.0, 0.8, 0.25), Kind.HOLE: Color(0.7, 0.35, 1.0),
	Kind.ZAP: Color(0.5, 0.75, 1.0), Kind.RAGE: Color(1.0, 0.35, 0.2), Kind.HOOK: Color(0.4, 1.0, 0.7),
}
const SOUNDS: Dictionary[Kind, AudioStream] = {
	Kind.TELEPORT: preload("res://assets/audio/ability_teleport.wav"), Kind.INVISIBILITY: preload("res://assets/audio/ability_teleport.wav"),
	Kind.GRENADE: preload("res://assets/audio/grenade_throw.wav"), Kind.HEAL: preload("res://assets/audio/ability_heal.wav"),
	Kind.XRAY: preload("res://assets/audio/ability_heal.wav"), Kind.BLIND: preload("res://assets/audio/ability_blind.wav"),
	Kind.DASH: preload("res://assets/audio/ability_dash.wav"),
	Kind.DOME: preload("res://assets/audio/ability_heal.wav"), Kind.CHRONO: preload("res://assets/audio/ability_teleport.wav"),
	Kind.HOLE: preload("res://assets/audio/ability_hole.wav"), Kind.ZAP: preload("res://assets/audio/ability_zap.wav"),
	Kind.RAGE: preload("res://assets/audio/ability_rage.wav"), Kind.HOOK: preload("res://assets/audio/ability_hook.wav"),
}
const RANGES: Dictionary[Kind, float] = {Kind.TELEPORT: 22.0, Kind.GRENADE: 34.0, Kind.CHRONO: 32.0, Kind.HOLE: 32.0}
## Во сколько раз перезарядка короче или длиннее обычной.
const COOLDOWNS: Dictionary[Kind, float] = {Kind.HOOK: 0.2}
## Размер круга на земле, пока выбираем место.
const MARKERS: Dictionary[Kind, float] = {Kind.TELEPORT: 1.2, Kind.GRENADE: 10.0, Kind.CHRONO: 9.0, Kind.HOLE: 10.0}
const HIDE_TIME: float = 7.0
const XRAY_TIME: float = 3.0
const BLIND_TIME: float = 5.0
const BLIND_RANGE: float = 25.0
const DASHES: int = 3
const DASH_SPEED: float = 45.0
const DASH_TIME: float = 0.2
## Не потратил все рывки за это время — остаток сгорает.
const DASH_WINDOW: float = 8.0
const HEAL_TICKS: int = 4
const HEAL_INTERVAL: float = 3.0
const HEAL_PART: float = 0.2
const DOME_TIME: float = 10.0
const DOME_RADIUS: float = 5.5
const CHRONO_TIME: float = 8.0
const CHRONO_RADIUS: float = 9.0
const CHRONO_SPEED: float = 0.12
const ZAP_TARGETS: int = 12
const ZAP_RANGE: float = 32.0
const ZAP_JUMP: float = 11.0
const ZAP_DAMAGE: int = 16
const RAGE_TIME: float = 8.0
const RAGE_SPEED: float = 1.9
const HOOK_RANGE: float = 45.0
const HOOK_SPEED: float = 27.0
const HOOK_TIME: float = 1.9
## Суперграната: один огромный взрыв, потом серия поменьше.
const BIG_BOMB_RADIUS: float = 12.0
const BIG_BOMB_DAMAGE: int = 100
const BOMBS: int = 8
const BOMB_INTERVAL: float = 0.2
const BOMB_RADIUS: float = 5.5
const BOMB_DAMAGE: int = 16
const BOMB_FLIGHT: float = 0.8
const WAVE: PackedScene = preload("res://scenes/player/ability_wave.tscn")
## Стены и невидимая граница карты.
const SOLID_LAYERS: int = 1 | 16

## Способности есть только в обороне.
var is_enabled: bool = false
var selected: Kind = Kind.TELEPORT
var cooldown: float = 0.0
var dashes_left: int = DASHES

## Держим Q и выбираем место.
var _is_choosing: bool = false
var _point: Vector3
var _is_point_good: bool = false
var _dash_window: float = 0.0
var _hide_time: float = 0.0
var _xray_time: float = 0.0
var _rage_time: float = 0.0
## Хронополя, которые сейчас работают: [место, сколько осталось].
var _fields: Array[Array] = []
var _heal_ticks: int = 0
var _heal_time: float = 0.0
## Через сколько секунд сервер разрешит следующую способность.
var _lock_time: float = 0.0

@onready var _hero: Player = get_parent()


func _ready() -> void:
	$Marker.hide()
	# Герой ещё не готов, поэтому берём узел напрямую.
	(_hero.get_node("Health") as Health).died.connect(cancel)


func _unhandled_input(event: InputEvent) -> void:
	if not _hero.is_local or not is_enabled:
		return
	if event.is_action_pressed("ability") and _can_use():
		if selected in RANGES:
			_is_choosing = true
		elif selected == Kind.HOOK:
			_throw_hook()
		elif selected == Kind.ZAP:
			_use(_hero.get_aim_point(), _hero.get_look_point())
		else:
			_use(_hero.global_position, _hero.global_position)
	elif event.is_action_released("ability") and _is_choosing:
		_stop_choosing()
		if _is_point_good and _can_use():
			_use(_hero.global_position, _point)


## Крюк цепляется за стену или землю. Мимо — перезарядка не тратится.
func _throw_hook() -> void:
	var from: Vector3 = _hero.get_aim_point()
	var direction: Vector3 = from.direction_to(_hero.get_look_point())
	var wall: Dictionary = get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + direction * HOOK_RANGE, SOLID_LAYERS))
	if wall and wall.collider.collision_layer & 1 and from.distance_to(wall.position) > 3.0:
		_use(from, wall.position)


## Форсаж: стреляем быстрее и бежим быстрее.
func is_raging() -> bool:
	return _rage_time > 0.0


## Во сколько раз прокачка усиливает способность.
func _get_power() -> float:
	return 1.0 + HeroSkills.get_bonus(_hero.skills, "ability_power")


func _can_use() -> bool:
	return cooldown <= 0.0 and _hero.vehicle == null and _hero.is_controlled() and _hero.health.is_alive()


func _physics_process(delta: float) -> void:
	_heal(delta)
	_slow_down(delta)
	_lock_time -= delta
	if not _hero.is_local:
		return
	cooldown = maxf(cooldown - delta, 0.0)
	if dashes_left < DASHES and cooldown <= 0.0:
		_dash_window -= delta
		if _dash_window <= 0.0:
			_start_cooldown()
	if _hide_time > 0.0:
		_hide_time -= delta
		if _hide_time <= 0.0:
			_hero.set_hidden(false)
	if _rage_time > 0.0:
		_rage_time -= delta
		if _rage_time <= 0.0:
			_hero.apply_skills()
	if _xray_time > 0.0:
		_xray_time -= delta
		_reveal(_xray_time > 0.0)
	if _is_choosing:
		if _hero.is_controlled():
			_choose_point()
		else:
			_stop_choosing()


## Текст для экрана: что выбрано и сколько ждать.
func get_status() -> String:
	if cooldown > 0.0:
		return "%s %d" % [TITLES[selected], ceili(cooldown)]
	if selected == Kind.DASH:
		return "%s ×%d" % [TITLES[selected], dashes_left]
	return TITLES[selected]


## Менять можно в любой момент: перезарядка у всех способностей общая.
func select(kind: Kind) -> void:
	if dashes_left < DASHES:
		_start_cooldown()
	_stop_choosing()
	selected = kind


## Герой погиб или начался новый бой.
func cancel() -> void:
	_stop_choosing()
	_fields.clear()
	_heal_ticks = 0
	_hide_time = 0.0
	_hero.dash_time = 0.0
	if _rage_time > 0.0:
		_rage_time = 0.0
		_hero.apply_skills()
	if _hero.is_hidden:
		_hero.set_hidden(false)
	if _xray_time > 0.0:
		_xray_time = 0.0
		_reveal(false)


func reset() -> void:
	cancel()
	cooldown = 0.0
	dashes_left = DASHES
	_lock_time = 0.0


func get_full_cooldown(kind: Kind) -> float:
	return HeroSkills.get_cooldown(_hero.skills) * COOLDOWNS.get(kind, 1.0)


func _start_cooldown() -> void:
	dashes_left = DASHES
	cooldown = get_full_cooldown(selected)


func _use(from: Vector3, to: Vector3) -> void:
	if selected == Kind.DASH:
		dashes_left -= 1
		_dash_window = DASH_WINDOW
		if dashes_left == 0:
			_start_cooldown()
	else:
		_start_cooldown()
	match selected:
		Kind.TELEPORT:
			_hero.teleport(to)
		Kind.DASH:
			_hero.dash(-_hero.get_camera().global_basis.z * DASH_SPEED, DASH_TIME)
		Kind.INVISIBILITY:
			_hide_time = HIDE_TIME * _get_power()
			_hero.set_hidden(true)
		Kind.XRAY:
			_xray_time = XRAY_TIME * _get_power()
			_reveal(true)
		Kind.RAGE:
			_rage_time = RAGE_TIME * _get_power()
			_hero.apply_skills()
		Kind.HOOK:
			_hero.hook(to)
	_ask.rpc_id(1, selected, from, to)


@rpc("any_peer", "call_local", "reliable")
func _ask(kind: int, from: Vector3, to: Vector3) -> void:
	if not Network.is_host() or not TITLES.has(kind) or not from.is_finite() or not to.is_finite():
		return
	if Network.is_online() and multiplayer.get_remote_sender_id() != _hero.peer_id:
		return
	if not _hero.health.is_alive():
		return
	# Рывок меняет только движение, а за него и так отвечает сам игрок.
	if kind != Kind.DASH:
		if _lock_time > 0.0:
			return
		# Секунда запаса: просьбы по сети приходят неровно.
		_lock_time = get_full_cooldown(kind) - 1.0
	if kind == Kind.ZAP:
		_strike_chain(from, to)
		return
	_show.rpc(kind, from, to)


## Происходит у всех: вид у каждого, а последствия — там, где решается игра.
@rpc("authority", "call_local", "reliable")
func _show(kind: int, from: Vector3, to: Vector3) -> void:
	$Sound.stream = SOUNDS[kind]
	$Sound.play()
	match kind:
		Kind.GRENADE:
			_launch_bombs(from + Vector3.UP * 1.5, to)
			return
		Kind.TELEPORT:
			_play_wave(to, COLORS[kind], 2.0)
		Kind.DOME:
			_add_dome(from, COLORS[kind], DOME_RADIUS, DOME_TIME * _get_power())
			return
		Kind.CHRONO:
			_add_dome(to, COLORS[kind], CHRONO_RADIUS, CHRONO_TIME * _get_power(), false)
			_fields.append([to, CHRONO_TIME * _get_power()])
			return
		Kind.HOLE:
			var hole := BlackHole.new()
			hole.team = _hero.team
			_hero.get_parent().add_child(hole)
			hole.global_position = to + Vector3.UP * 2.4
			hole.reset_physics_interpolation()
			return
		Kind.HOOK:
			Lightning.strike(_hero.get_parent(), from, to, COLORS[kind])
			return
		Kind.HEAL:
			if Network.is_host():
				_hero.health.restore()
				_heal_ticks = HEAL_TICKS
				_heal_time = HEAL_INTERVAL
		Kind.BLIND:
			for robot: Robot in get_tree().get_nodes_in_group("enemies"):
				if robot.team != _hero.team and robot.health.is_alive() and robot.global_position.distance_to(from) < BLIND_RANGE:
					robot.blind(BLIND_TIME * _get_power())
			var local: Player = Player.find_local(get_tree())
			if Network.is_bases and local and local.team != _hero.team and local.global_position.distance_to(from) < BLIND_RANGE:
				get_tree().call_group("player_ui", "dazzle")
			_play_wave(from, COLORS[kind], BLIND_RANGE)
			return
	_play_wave(from, COLORS[kind], 2.0)


## Купол вокруг точки. Хронополе выглядит так же, но выстрелов не держит.
func _add_dome(point: Vector3, color: Color, radius: float, time: float, stops_shots: bool = true) -> void:
	var dome := EnergyDome.new()
	dome.team = _hero.team
	dome.color = color
	dome.radius = radius
	dome.life_time = time
	_hero.get_parent().add_child(dome)
	dome.global_position = point
	dome.reset_physics_interpolation()
	if not stops_shots:
		dome.remove_from_group("domes")


## Хронополе: пока моб внутри, он почти стоит.
func _slow_down(delta: float) -> void:
	for field: Array in _fields:
		field[1] -= delta
		for robot: Robot in get_tree().get_nodes_in_group("enemies"):
			if robot.team != _hero.team and robot.health.is_alive() and robot.global_position.distance_to(field[0]) < CHRONO_RADIUS:
				robot.chill(CHRONO_SPEED, 0.3)
	_fields = _fields.filter(func(field: Array) -> bool: return field[1] > 0.0)


## Молния: первый враг — тот, что ближе всех к прицелу, потом прыгает к соседям.
func _strike_chain(from: Vector3, to: Vector3) -> void:
	var direction: Vector3 = from.direction_to(to)
	var left: Array = get_tree().get_nodes_in_group("enemies").filter(func(robot: Robot) -> bool:
		return robot.team != _hero.team and robot.health.is_alive() and robot.global_position.distance_to(from) < ZAP_RANGE)
	left.sort_custom(func(a: Robot, b: Robot) -> bool:
		return from.direction_to(a.get_aim_point()).dot(direction) > from.direction_to(b.get_aim_point()).dot(direction))
	var points: PackedVector3Array = [from]
	var last: Vector3 = from
	for i in ZAP_TARGETS:
		if left.is_empty() or (i > 0 and left[0].get_aim_point().distance_to(last) > ZAP_JUMP):
			break
		var victim: Robot = left.pop_front()
		last = victim.get_aim_point()
		points.append(last)
		victim.take_damage(roundi(ZAP_DAMAGE * _get_power()))
		left.sort_custom(func(a: Robot, b: Robot) -> bool:
			return a.get_aim_point().distance_to(last) < b.get_aim_point().distance_to(last))
	_show_chain.rpc(points)


@rpc("authority", "call_local", "reliable")
func _show_chain(points: PackedVector3Array) -> void:
	$Sound.stream = SOUNDS[Kind.ZAP]
	$Sound.play()
	for i in points.size() - 1:
		Lightning.strike(_hero.get_parent(), points[i], points[i + 1], COLORS[Kind.ZAP])
		_play_wave(points[i + 1] + Vector3.DOWN, COLORS[Kind.ZAP], 0.8)
	if points.size() == 1:
		_play_wave(points[0] + Vector3.DOWN, COLORS[Kind.ZAP], 2.0)


func _play_wave(point: Vector3, color: Color, size: float) -> void:
	if Network.mode == Network.Mode.SERVER:
		return
	var wave: AbilityWave = WAVE.instantiate()
	_hero.get_parent().add_child(wave)
	wave.play(point + Vector3.UP, color, size)


func _heal(delta: float) -> void:
	if _heal_ticks <= 0 or not Network.is_host():
		return
	_heal_time -= delta
	if _heal_time <= 0.0:
		_heal_time += HEAL_INTERVAL
		_heal_ticks -= 1
		_hero.health.current = mini(_hero.health.current + ceili(_hero.health.maximum * HEAL_PART), _hero.health.maximum)


## Одна граната, а потом серия взрывов вокруг одной точки.
func _launch_bombs(from: Vector3, to: Vector3) -> void:
	var shell: MortarShell = MortarShell.create()
	shell.is_real = false
	shell.flight_time = BOMB_FLIGHT
	shell.arc_height = 3.0
	_hero.get_parent().add_child(shell)
	shell.launch(from, to, 0)
	await get_tree().create_timer(BOMB_FLIGHT, false).timeout
	var power: float = _get_power()
	_explode(to, 3.4, BIG_BOMB_RADIUS, roundi(BIG_BOMB_DAMAGE * power), 5)
	for i in BOMBS:
		await get_tree().create_timer(BOMB_INTERVAL, false).timeout
		var point: Vector3 = to + (Vector3.FORWARD * randf_range(3.0, 6.5)).rotated(Vector3.UP, i * 2.4)
		_explode(point, 1.5, BOMB_RADIUS, roundi(BOMB_DAMAGE * power), 1)


## Взрыв: картинка у всех, а урон считает сервер. К краю урон слабеет вдвое.
func _explode(point: Vector3, size: float, radius: float, damage: int, hero_damage: int) -> void:
	if Network.mode != Network.Mode.SERVER:
		Blast.burst(_hero.get_parent(), point, size)
	if not Network.is_host():
		return
	for robot: Robot in get_tree().get_nodes_in_group("enemies"):
		var distance: float = robot.get_aim_point().distance_to(point)
		if robot.team != _hero.team and robot.health.is_alive() and distance < radius:
			robot.feel_hit(Robot.Part.BLAST, point.direction_to(robot.get_aim_point()), damage)
			robot.take_damage(roundi(damage * lerpf(1.0, 0.5, distance / radius)))
	Cover.hurt_all(get_tree(), point, radius * 0.8, damage * 4)
	Team.hurt_others(get_tree(), point, radius, _hero.team, hero_damage, damage / 2, damage / 3)


func _reveal(value: bool) -> void:
	for robot: Robot in get_tree().get_nodes_in_group("enemies"):
		if robot.team != _hero.team:
			robot.reveal(value and robot.health.is_alive())
	for hero: Player in get_tree().get_nodes_in_group("player"):
		if hero.team != _hero.team:
			hero.set_revealed(value)


# --- Выбор места ---

func _stop_choosing() -> void:
	_is_choosing = false
	$Marker.hide()


## Ведёт круг по земле туда, куда смотрит прицел.
func _choose_point() -> void:
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var chest: Vector3 = _hero.get_aim_point()
	var target: Vector3 = _hero.get_look_point()
	var distance: float = minf(chest.distance_to(target), RANGES[selected])
	var direction: Vector3 = chest.direction_to(target)
	# Смотрим от груди героя: сквозь стену прыгнуть нельзя.
	var wall: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(chest, chest + direction * distance, SOLID_LAYERS))
	_point = wall.position + wall.normal * 0.6 if wall else chest + direction * distance
	var ground: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(_point + Vector3.UP * 0.3, _point + Vector3.DOWN * 40.0, 1))
	_is_point_good = not ground.is_empty()
	if ground:
		_point = ground.position
	if _is_point_good and selected == Kind.TELEPORT:
		_is_point_good = ground.normal.y > 0.7 and _is_free(_point)
	$Marker.visible = true
	$Marker.global_position = _point + Vector3.UP * 0.15
	$Marker.scale = Vector3.ONE * MARKERS[selected]
	var color: Color = COLORS[selected] if _is_point_good else Color.RED
	($Marker.get_surface_override_material(0) as ShaderMaterial).set_shader_parameter("color", color)


## Поместится ли герой: проверяем место фигурой его размера.
func _is_free(point: Vector3) -> bool:
	var shape := CapsuleShape3D.new()
	shape.radius = 0.4
	shape.height = 1.7
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform.origin = point + Vector3.UP * 1.15
	query.collision_mask = SOLID_LAYERS | 2 | 8
	query.exclude = [_hero.get_rid()]
	return get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()
