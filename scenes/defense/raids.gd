class_name Raids
extends Node
## Налёты: маленькая группа врагов нападает между волнами, поэтому
## передышка не бывает пустой. В счёт волны они не входят, за отбитый
## налёт платят. Когда от волны остались последние враги, они спешат к базе
## и видны сквозь стены: искать их по всей карте не нужно.
## Решает сервер, остальным приходит только объявление.

## Кто нападает, как это назвать и с какой волны такое бывает.
const KINDS: Array[Dictionary] = [
	{"title": "Налёт: пауки", "mobs": ["spider", "spider", "spider", "spider", "spider"], "from": 1},
	{"title": "Налёт: дроны", "mobs": ["drone", "drone", "drone", "drone"], "from": 2},
	{"title": "Налёт: подрывники", "mobs": ["bomber", "bomber", "bomber"], "from": 3},
	{"title": "Налёт: диверсанты", "mobs": ["trooper", "trooper", "grenadier"], "from": 3},
	{"title": "Налёт: фантомы", "mobs": ["phantom", "phantom", "spider", "spider"], "from": 4},
]
## Через сколько секунд передышки они появляются и как далеко от базы.
const DELAY: float = 3.0
const NEAR: float = 38.0
const FAR: float = 52.0
## Ближе к герою не высаживаем: враг за спиной — это нечестно.
const HERO_GAP: float = 22.0
## В бою с героем они охотнее, чем враги из волны.
const HUNT_RANGE: float = 30.0
const REWARD: int = 40
const REWARD_GROWTH: int = 8
## Сколько врагов волны считаем последними и во сколько раз они быстрее.
const LAST: int = 4
const LAST_SPEED: float = 1.5

var _waves: DefenseWaves
var _left: int = 0
var _last_kind: int = -1
var _is_last_stand: bool = false
var _check_time: float = 0.0


func _init(waves: DefenseWaves) -> void:
	name = "Raids"
	_waves = waves


func _physics_process(delta: float) -> void:
	if not _is_last_stand:
		return
	# Кого-то могли позвать на помощь уже после объявления.
	_check_time -= delta
	if _check_time <= 0.0:
		_check_time = 0.5
		for robot: Robot in get_tree().get_nodes_in_group("enemies"):
			robot.reveal(robot.health.is_alive())


## Началась передышка.
func plan(number: int) -> void:
	_show_last.rpc(false)
	if number < 1:
		return
	await get_tree().create_timer(DELAY, false).timeout
	if is_inside_tree() and _waves.wave == number and _waves.is_preparing() and _left <= 0:
		_start(number)


func _start(number: int) -> void:
	var options: Array = range(KINDS.size()).filter(func(i: int) -> bool: return KINDS[i].from <= number and (i != _last_kind or number < 2))
	var kind: int = options.pick_random()
	var point: Vector3 = _find_point()
	if not point.is_finite():
		return
	_last_kind = kind
	var mobs: Array = KINDS[kind].mobs.duplicate()
	# Дальше в бою и с товарищами налёты крупнее.
	for i in mini(number / 3 + get_tree().get_nodes_in_group("player").size() - 1, 5):
		mobs.append(mobs[i % mobs.size()])
	_left = mobs.size()
	_announce.rpc(kind, point)
	var squad := Squad.new()
	for i in mobs.size():
		var place: Vector3 = point + Vector3(1.5 * (i % 3 - 1), 0.0, 1.5 * (i / 3))
		var robot: Robot = _waves.send_extra(mobs[i], NavigationServer3D.map_get_closest_point(_get_map(), place))
		robot.hunt_range = maxf(robot.hunt_range, HUNT_RANGE)
		robot.health.died.connect(_on_raider_died.bind(REWARD + REWARD_GROWTH * number))
		if robot is Trooper:
			squad.add(robot)


func _on_raider_died(reward: int) -> void:
	_left -= 1
	if _left == 0 and _waves.outcome == WaveManager.Outcome.NONE:
		_waves.take_supply(reward)
		_praise.rpc(reward)


func reset() -> void:
	_left = 0
	_last_kind = -1
	_show_last.rpc(false)


## Место на земле, до базы откуда можно дойти, но не под носом у героя.
func _find_point() -> Vector3:
	var home: Vector3 = _waves.core.global_position
	for i in 30:
		var wish: Vector3 = home + Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * randf_range(NEAR, FAR)
		var point: Vector3 = NavigationServer3D.map_get_closest_point(_get_map(), wish)
		if point.distance_to(wish) > 3.0 or point.y > 0.8 or Building.covers(get_tree(), point, 1.0):
			continue
		if get_tree().get_nodes_in_group("player").any(func(hero: Player) -> bool: return hero.global_position.distance_to(point) < HERO_GAP):
			continue
		var path: PackedVector3Array = NavigationServer3D.map_get_path(_get_map(), point, home, true)
		if path.size() > 1 and path[-1].distance_to(home) < 14.0:
			return point
	return Vector3.INF


func _get_map() -> RID:
	return get_viewport().find_world_3d().navigation_map


## Сторона света, как у порталов: ближайший по направлению.
func _get_side(point: Vector3) -> String:
	var best: float = -2.0
	var title: String = ""
	for portal: Marker3D in _waves.get_portals():
		var match_part: float = (portal.global_position * Vector3(1, 0, 1)).normalized().dot((point * Vector3(1, 0, 1)).normalized())
		if portal is EnemyPortal and not portal.is_rear and match_part > best:
			best = match_part
			title = portal.title
	return title


## Зовут, когда в волне погиб очередной враг.
func on_wave_thinned(left: int) -> void:
	if left > LAST or left < 1 or _is_last_stand:
		return
	_show_last.rpc(true)
	for robot: Robot in get_tree().get_nodes_in_group("enemies"):
		if robot.health.is_alive() and not robot is Boss:
			robot.walk_speed *= LAST_SPEED


# --- Видят все ---

@rpc("authority", "call_local", "reliable")
func _announce(kind: int, point: Vector3) -> void:
	if Network.mode == Network.Mode.SERVER:
		return
	get_tree().call_group("player_ui", "show_big", tr(KINDS[kind].title).to_upper())
	get_tree().call_group("hud", "show_news", tr("Сторона: %s") % tr(_get_side(point)), Color(1.0, 0.5, 0.3))
	Blast.burst(_waves, point + Vector3.UP * 0.6, 1.6, Blast.Look.VOID)


@rpc("authority", "call_local", "reliable")
func _praise(reward: int) -> void:
	get_tree().call_group("hud", "show_news", tr("Налёт отбит: +%d") % reward, Color(1.0, 0.85, 0.3))


@rpc("authority", "call_local", "reliable")
func _show_last(value: bool) -> void:
	if value == _is_last_stand:
		return
	_is_last_stand = value
	_check_time = 0.0
	if value:
		get_tree().call_group("hud", "show_news", "Последние враги: добей!", Color(1.0, 0.75, 0.25))
