class_name HeroAbilities
extends Node3D
## Способность героя (клавиша Q). Выбирают одну из семи в окне прокачки.
## Движется герой сразу на своём компьютере, поэтому нет задержки.
## Лечение, взрывы и ослепление считает сервер. Он же следит за перезарядкой.

enum Kind { TELEPORT, INVISIBILITY, GRENADE, HEAL, XRAY, BLIND, DASH }

const TITLES: Dictionary[Kind, String] = {
	Kind.TELEPORT: "Телепорт", Kind.INVISIBILITY: "Невидимость", Kind.GRENADE: "Суперграната",
	Kind.HEAL: "Суперлечение", Kind.XRAY: "Рентген", Kind.BLIND: "Ослепление", Kind.DASH: "Рывок",
}
const HINTS: Dictionary[Kind, String] = {
	Kind.TELEPORT: "Держи Q, выбери место до 22 м и отпусти",
	Kind.INVISIBILITY: "Мобы не видят тебя 7 секунд",
	Kind.GRENADE: "Держи Q, выбери место и отпусти: 8 взрывов подряд",
	Kind.HEAL: "Всё здоровье сразу, потом по 20% каждые 3 с, всего 12 с",
	Kind.XRAY: "3 секунды видно всех врагов сквозь стены",
	Kind.BLIND: "Враги до 25 м не двигаются и не стреляют 5 секунд",
	Kind.DASH: "Три рывка туда, куда смотришь, даже вверх",
}
const COLORS: Dictionary[Kind, Color] = {
	Kind.TELEPORT: Color(0.6, 0.35, 1.0), Kind.INVISIBILITY: Color(0.5, 0.8, 1.0), Kind.GRENADE: Color(1.0, 0.5, 0.15),
	Kind.HEAL: Color(0.3, 1.0, 0.45), Kind.XRAY: Color(1.0, 0.25, 0.2), Kind.BLIND: Color(1.0, 0.95, 0.6), Kind.DASH: Color(0.3, 0.9, 1.0),
}
const SOUNDS: Dictionary[Kind, AudioStream] = {
	Kind.TELEPORT: preload("res://assets/audio/ability_teleport.wav"), Kind.INVISIBILITY: preload("res://assets/audio/ability_teleport.wav"),
	Kind.GRENADE: preload("res://assets/audio/grenade_throw.wav"), Kind.HEAL: preload("res://assets/audio/ability_heal.wav"),
	Kind.XRAY: preload("res://assets/audio/ability_heal.wav"), Kind.BLIND: preload("res://assets/audio/ability_blind.wav"),
	Kind.DASH: preload("res://assets/audio/ability_dash.wav"),
}
const RANGES: Dictionary[Kind, float] = {Kind.TELEPORT: 22.0, Kind.GRENADE: 30.0}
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
const BOMBS: int = 8
const BOMB_INTERVAL: float = 0.2
const BOMB_RADIUS: float = 5.5
const BOMB_DAMAGE: int = 5
const BOMB_FLIGHT: float = 0.8
const SHELL: PackedScene = preload("res://scenes/defense/mortar_shell.tscn")
const BLAST: PackedScene = preload("res://scenes/defense/blast.tscn")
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
		else:
			_use(_hero.global_position, _hero.global_position)
	elif event.is_action_released("ability") and _is_choosing:
		_stop_choosing()
		if _is_point_good and _can_use():
			_use(_hero.global_position, _point)


func _can_use() -> bool:
	return cooldown <= 0.0 and _hero.is_controlled() and _hero.health.is_alive()


func _physics_process(delta: float) -> void:
	_heal(delta)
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
	selected = kind


## Герой погиб или начался новый бой.
func cancel() -> void:
	_stop_choosing()
	_heal_ticks = 0
	_hide_time = 0.0
	_hero.dash_time = 0.0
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


func _start_cooldown() -> void:
	dashes_left = DASHES
	cooldown = HeroSkills.get_cooldown(_hero.skills)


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
			_hide_time = HIDE_TIME
			_hero.set_hidden(true)
		Kind.XRAY:
			_xray_time = XRAY_TIME
			_reveal(true)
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
		_lock_time = HeroSkills.get_cooldown(_hero.skills) - 1.0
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
		Kind.HEAL:
			if Network.is_host():
				_hero.health.restore()
				_heal_ticks = HEAL_TICKS
				_heal_time = HEAL_INTERVAL
		Kind.BLIND:
			for robot: Robot in get_tree().get_nodes_in_group("enemies"):
				if robot.team != _hero.team and robot.health.is_alive() and robot.global_position.distance_to(from) < BLIND_RANGE:
					robot.blind(BLIND_TIME)
			var local: Player = Player.find_local(get_tree())
			if Network.is_bases and local and local.team != _hero.team and local.global_position.distance_to(from) < BLIND_RANGE:
				get_tree().call_group("player_ui", "dazzle")
			_play_wave(from, COLORS[kind], BLIND_RANGE)
			return
	_play_wave(from, COLORS[kind], 2.0)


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
	var shell: MortarShell = SHELL.instantiate()
	shell.is_real = false
	shell.flight_time = BOMB_FLIGHT
	shell.arc_height = 3.0
	_hero.get_parent().add_child(shell)
	shell.launch(from, to, 0)
	await get_tree().create_timer(BOMB_FLIGHT, false).timeout
	for i in BOMBS:
		var point: Vector3 = to + (Vector3.FORWARD * 2.2).rotated(Vector3.UP, i * 2.4) * minf(i, 1.0)
		if i > 0:
			var blast: Blast = BLAST.instantiate()
			_hero.get_parent().add_child(blast)
			blast.play(point, 1.0)
		if Network.is_host():
			for robot: Robot in get_tree().get_nodes_in_group("enemies"):
				if robot.team != _hero.team and robot.health.is_alive() and robot.get_aim_point().distance_to(point) < BOMB_RADIUS:
					robot.take_damage(BOMB_DAMAGE)
			Team.hurt_others(get_tree(), point, BOMB_RADIUS, _hero.team, 1, BOMB_DAMAGE, BOMB_DAMAGE)
		await get_tree().create_timer(BOMB_INTERVAL, false).timeout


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
	$Marker.scale = Vector3.ONE * (1.2 if selected == Kind.TELEPORT else 5.0)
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
