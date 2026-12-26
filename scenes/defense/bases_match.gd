class_name BasesMatch
extends DefenseWaves
## Режимы «Две базы» и «Четыре базы»: каждый за свою. Побеждает тот,
## чья база устояла последней.
## Построен на обороне: стройка, магазин и прокачка те же, только у каждой команды
## свои кредиты, башни и армия. Если в команде нет людей, за неё играет BotCommander.
##
## outcome здесь общий для всех: VICTORY значит «бой окончен», а кто победил,
## говорит winner. Что показать на экране, решает _report_outcome.

## Бойцы, которых можно купить: кто, сколько за раз и цена.
const UNITS: Dictionary[String, Array] = {
	"spider": ["Пауки", 3, 45],
	"robot": ["Роботы", 2, 70],
	"drone": ["Дроны", 2, 70],
	"strider": ["Шагатель", 1, 150],
	"boss": ["Титан", 1, 450],
}
## С какой секунды боя можно нанять тяжёлых бойцов. Без этого ранний натиск
## сносил базу за полторы минуты, пока у соперника две башни.
const UNLOCK_TIMES: Dictionary[String, float] = {"strider": 150.0, "boss": 240.0}
const LANE_NAMES: Array[String] = ["слева", "справа"]
## На четырёх базах путь — это сосед, на которого идёт отряд.
const FOE_NAMES: Array[String] = ["сосед слева", "сосед справа", "напротив"]
## Середина каждого из двух путей: на сколько метров в сторону от центра карты.
const LANE_OFFSET: float = 20.0
## Больше бойцов одновременно у команды не бывает: сервер небольшой.
const ARMY_LIMIT: int = 22
const TOWER_LIMIT: int = 10
## Ближе к середине карты строить нельзя.
const MIDDLE_GAP: float = 4.0
## Приказы своей армии: в атаку, защищать базу, держать место или идти за героем.
enum Order { ATTACK, DEFEND, GATHER }

## Как часто поправляем места бойцов: герой, за которым они идут, движется.
const ORDER_STEP: float = 0.5
## Между бойцами в строю и от края базы до строя защитников.
## Герой отошёл дальше — бойцы идут следом.
const FOLLOW_STEP: float = 3.0
## Вокруг героя круг шире, иначе бойцы закрывают ему обзор.
const HERO_GAP: float = 4.0
const RANK_GAP: float = 2.6
const GUARD_GAP: float = 9.0
const HERO_BOUNTY: int = 40
## Премия за разрушенную базу.
const CORE_BOUNTY: int = 250

@export var red_core: Structure
## Базы зелёных и жёлтых: только на карте «Четыре базы».
@export var more_cores: Array[Structure] = []
## Точки, за которые идёт бой: каждая приносит хозяину кредиты.
@export var posts: Array[Outpost] = []
## От середины карты до ворот, откуда выходят бойцы, и на сколько они в стороне.
@export var gate := Vector2(24.0, 45.5)
## Кредитов в секунду каждой команде.
@export var income: float = 4.0
## С каждым новым отрядом доход чуть больше, а бойцы крепче: бой разгоняется,
## и одними башнями уже не отсидеться.
@export var income_growth: float = 0.2
@export var unit_growth: float = 0.1
## Компьютер играет без героя, поэтому зарабатывает быстрее.
@export var bot_income_factor: float = 1.25
## Через столько секунд базы начинают разрушаться сами: бой не тянется вечно.
@export var time_limit: float = 600.0
@export var core_drain: int = 2

# Эти числа сервер рассылает игрокам, список в scenes/net/net_bases.tres.
# В каждом списке по числу на команду.
var balances := PackedInt32Array():
	set(value):
		balances = value
		_show_own_numbers()
var sums := PackedInt32Array()
var hits := PackedInt32Array()
## Чьи сейчас точки, см. Outpost.pack.
var post_states := PackedInt32Array():
	set(value):
		post_states = value
		if not Network.is_host():
			for i in mini(value.size(), posts.size()):
				posts[i].unpack(value[i])
## Приказ каждой команды, см. Order.
var orders := PackedInt32Array()
## Кто победил. Минус один — бой ещё идёт.
var winner: int = -1

var _money: Array[float] = []
var _drain_time: float = 0.0
## Кто ещё не вышел из ворот: по очереди на команду, в каждой [кто, путь].
var _queues: Array[Array] = []
var _queue_time: float = 0.0
## Где собраться команде: герой, за которым идут, или место.
var _leaders: Array[Player] = []
var _gather_points := PackedVector3Array()
var _order_time: float = 0.0
## Для кого и где места уже розданы: пока ничего не изменилось, бойцы не меняются.
var _ranked: Array[Array] = []


func _ready() -> void:
	var count: int = get_cores().size()
	strike_times.resize(count)
	strike_times.fill(0.0)
	_repair.resize(count)
	_repair.fill(0.0)
	Turret.boosts.clear()
	for team in count:
		Turret.boosts.append({})
	_empty_queues()
	for home: Structure in get_cores():
		home.health.maximum = 400
		home.health.restore()
		home.health.died.connect(_show_fall.bind(home.team))
		if home != core:
			home.health.died.connect(_blow_up_core.bind(home))
			if Network.is_host():
				home.health.changed.connect(_send_health.bind(-home.team))
	if Network.is_host():
		for team in count:
			get_core(team).health.died.connect(_lose_core.bind(team))
			var bot := BotCommander.new()
			bot.team = team
			bot.game = self
			add_child(bot)
	super()
	robots_per_wave.clear()
	for i in posts.size():
		posts[i].letter = Outpost.LETTERS[i]
	_reset_numbers()


func watch(hero: Player) -> void:
	super(hero)
	_show_own_numbers()


func hero_joined(hero: Player) -> void:
	hero.health.died.connect(_return_hero.bind(hero))
	hero.health.died.connect(_reward_nearest.bind(hero, HERO_BOUNTY))
	hero.health.changed.connect(func(_current: int, _maximum: int) -> void: hero.regen_wait = Player.REGEN_DELAY)
	if Network.is_online():
		_receive_state.rpc_id(hero.peer_id, _describe_cores(), _describe_towers(), _describe_extra())


func _physics_process(delta: float) -> void:
	super(delta)
	if Network.mode != Network.Mode.SERVER:
		_show_own_numbers()
	if not Network.is_host() or not _is_running or outcome != Outcome.NONE:
		return
	for team in _money.size():
		if not is_standing(team):
			continue
		_money[team] += (income + income_growth * wave) * (bot_income_factor * Difficulty.get_value("bot") if is_bot(team) else 1.0) * delta
		var whole: int = floori(_money[team])
		_money[team] -= whole
		_earn(whole, team)
	_watch_posts(delta)
	_queue_time -= delta
	if _queue_time <= 0.0:
		_queue_time = 0.45
		_release_units()
	_order_time -= delta
	if _order_time <= 0.0:
		_order_time = ORDER_STEP
		for team in orders.size():
			_place_army(team)
	if fight_time > time_limit:
		_drain_time -= delta
		if _drain_time <= 0.0:
			_drain_time = 1.0
			_drain_cores()


## Точки приносят кредиты и меняют хозяев.
func _watch_posts(delta: float) -> void:
	if posts.is_empty():
		return
	var states := PackedInt32Array()
	for post: Outpost in posts:
		if post.holder >= 0 and is_standing(post.holder):
			_money[post.holder] += post.income * delta
		post.advance(delta)
		states.append(post.pack())
	post_states = states


# --- Числа команд ---

func get_core(team: int) -> Structure:
	return get_cores()[team]


func get_cores() -> Array[Structure]:
	return [core, red_core] + more_cores


## База команды ещё цела.
func is_standing(team: int) -> bool:
	return get_core(team).health.is_alive()


## На кого идёт отряд. Если той базы уже нет, берём следующего соперника.
func get_foe(team: int, lane: int) -> int:
	var count: int = get_cores().size()
	if count == 2:
		return 1 - team
	for step: int in [[3, 1, 2], [1, 3, 2], [2, 3, 1]][lane]:
		if is_standing((team + step) % count):
			return (team + step) % count
	return (team + 1) % count


func get_lane_names() -> Array[String]:
	return FOE_NAMES if Network.is_four else LANE_NAMES


## В команде нет людей, играет компьютер.
func is_bot(team: int) -> bool:
	return get_tree().get_nodes_in_group("player").all(func(hero: Player) -> bool: return hero.team != team)


func get_credits(team: int) -> int:
	return balances[team]


func refund(amount: int, team: int) -> void:
	balances[team] += amount


func pay(cost: int, team: int = Team.BLUE) -> bool:
	if get_credits(team) < cost:
		return false
	refund(-cost, team)
	return true


## Заработок: кредиты и заодно очки прокачки.
func _earn(amount: int, team: int) -> void:
	refund(amount, team)
	sums[team] += amount


## Компьютер покупает защиту своей базы.
func buy_guard(item: String, team: int) -> bool:
	var guard: CoreGuard = get_core(team).guard
	var price: int = CoreGuard.get_price(item, guard.levels[item])
	if price < 0 or not pay(price, team):
		return price < 0
	guard.set_level.rpc(item, guard.levels[item] + 1)
	return true


## Премия за сбитого врага.
func _reward(amount: int, team: int) -> void:
	_earn(roundi(amount * (1.0 + _get_team_bonus("bounty", team))), team)
	hits[team] += 1


## Премию получает та команда, чей герой, башня или боец ближе всех к сбитому.
func _reward_nearest(fallen: Node3D, amount: int) -> void:
	var best: int = -1
	var nearest: float = INF
	for group: String in ["player", "turrets", "enemies", "core"]:
		for node: Node3D in get_tree().get_nodes_in_group(group):
			var away: float = node.global_position.distance_squared_to(fallen.global_position)
			if away < nearest and node.team != fallen.team and node.health.is_alive():
				nearest = away
				best = node.team
	if best >= 0:
		_reward(amount, best)


func get_free_points(hero: Player) -> int:
	return HeroSkills.get_total_points(sums[hero.team]) - HeroSkills.get_spent(hero.skills)


## Экран показывает числа своей команды: он не знает, что их несколько.
func _show_own_numbers() -> void:
	if not is_inside_tree() or Network.mode == Network.Mode.SERVER or balances.is_empty() or sums.is_empty() or hits.is_empty():
		return
	var team: int = get_team()
	if credits != get_credits(team):
		credits = get_credits(team)
	earned = sums[team]
	kills = hits[team]


func _reset_numbers() -> void:
	var count: int = get_cores().size()
	sums.resize(count)
	sums.fill(0)
	hits.resize(count)
	hits.fill(0)
	var start := PackedInt32Array()
	start.resize(count)
	start.fill(start_credits)
	balances = start
	orders.resize(count)
	orders.fill(Order.ATTACK)
	_leaders.resize(count)
	_leaders.fill(null)
	_gather_points.resize(count)
	_gather_points.fill(Vector3.ZERO)
	_ranked.resize(count)
	_ranked.fill([])


func _empty_queues() -> void:
	_money.resize(get_cores().size())
	_money.fill(0.0)
	_queues.clear()
	for home: Structure in get_cores():
		_queues.append([])


func _describe_cores() -> Array:
	return get_cores().map(func(home: Structure) -> int: return home.health.current)


# --- Ход боя ---

## Передышек здесь нет: бой идёт всё время.
func is_preparing() -> bool:
	return false


func continue_endless() -> void:
	pass


func _report_outcome() -> void:
	if outcome == Outcome.NONE:
		match_restarted.emit()
	elif winner == get_team():
		all_waves_cleared.emit()
	else:
		team_defeated.emit()


## Базовый класс считает потерю синей базы поражением. Здесь это решает _lose_core.
func _finish(_result: Outcome) -> void:
	pass


## База разрушена: её башни и бойцы пропадают. Бой кончается, когда целой
## осталась одна база или когда выбыли все живые игроки.
func _lose_core(team: int) -> void:
	if outcome != Outcome.NONE:
		return
	_reward_nearest(get_core(team), CORE_BOUNTY)
	_queues[team].clear()
	for id: int in get_own_towers(team):
		_remove_tower.rpc(id, true)
	for robot: Robot in get_tree().get_nodes_in_group("enemies"):
		if robot.team == team:
			robot.health.take_damage(robot.health.maximum)
	var left: Array = range(get_cores().size()).filter(is_standing)
	var with_heroes: Array = left.filter(func(other: int) -> bool: return not is_bot(other))
	if left.size() < 2 or with_heroes.is_empty():
		left.sort_custom(func(a: int, b: int) -> bool: return get_core(a).health.current > get_core(b).health.current)
		winner = left[0] if left else team
		super._finish(Outcome.VICTORY)
		return
	# Отряды, которые шли к этой базе, выбирают новую цель.
	for robot: Robot in get_tree().get_nodes_in_group("enemies"):
		if robot.team != team and robot.goal == get_core(team):
			robot.goal = get_core(get_foe(robot.team, 0))
			robot.route = [] as Array[Vector3]


## У всех: сообщение о разрушенной базе.
func _show_fall(team: int) -> void:
	if Network.mode == Network.Mode.SERVER or outcome != Outcome.NONE or get_cores().size() == 2:
		return
	var text: String = "Наша база разрушена! Возрождений больше нет" if team == get_team() else tr("%s выбыли!") % tr(Team.NAMES[team])
	get_tree().call_group("player_ui", "show_big", text)


## Без базы герой возродиться не может.
func _return_hero(hero: Player) -> void:
	await get_tree().create_timer(get_respawn_time(hero), false).timeout
	if is_instance_valid(hero) and is_standing(hero.team):
		_revive(hero)


func _schedule_next_wave() -> void:
	_timer = create_tween()
	_timer.tween_interval(wave_delay)
	_timer.tween_callback(_start_next_wave)
	next_wave_time = wave_delay


## Каждые полминуты обе базы бесплатно выпускают одинаковый отряд.
## Поэтому бой идёт, даже если никто ничего не покупает.
func _start_next_wave() -> void:
	if outcome != Outcome.NONE:
		return
	wave += 1
	var lane: int = wave % get_lane_names().size()
	for team in _queues.size():
		for i in mini(2 + wave / 3, 5):
			_queue_unit("spider", team, lane)
		for i in mini(1 + wave / 4, 3):
			_queue_unit("robot", team, lane)
	# Башни понемногу чинятся сами.
	for turret: Turret in get_tree().get_nodes_in_group("turrets"):
		turret.health.current = mini(turret.health.current + ceili(turret.health.maximum * 0.25), turret.health.maximum)
	_schedule_next_wave()


## Слабая база разрушается первой, поэтому ничьих не бывает.
func _drain_cores() -> void:
	var cores: Array = get_cores().filter(func(home: Structure) -> bool: return home.health.is_alive())
	cores.shuffle()
	cores.sort_custom(func(a: Structure, b: Structure) -> bool: return a.health.current < b.health.current)
	for item: Structure in cores:
		if outcome == Outcome.NONE:
			# Чем дольше тянется бой, тем быстрее рушатся базы.
			item.health.take_damage(core_drain + int((fight_time - time_limit) / 10.0))


func stop_match() -> void:
	super()
	robots_per_wave.clear()
	winner = -1
	for post: Outpost in posts:
		post.reset()
	_empty_queues()
	_reset_numbers()


func _on_robot_died() -> void:
	pass


# --- Армия ---

## Сколько бойцов у команды: на поле и в очереди у ворот.
func get_army_size(team: int) -> int:
	var count: int = _queues[team].size()
	for robot: Robot in get_tree().get_nodes_in_group("enemies"):
		if robot.team == team and robot.health.is_alive():
			count += 1
	return count


## На четырёх базах отряды меньше: всего на карте их вдвое больше.
static func get_army_limit() -> int:
	return 14 if Network.is_four else ARMY_LIMIT


func request_units(kind: String, lane: int) -> void:
	_ask_units.rpc_id(1, kind, lane)


@rpc("any_peer", "call_local", "reliable")
func _ask_units(kind: String, lane: int) -> void:
	var peer: int = _get_asker()
	if peer == 0:
		return
	if not UNITS.has(kind) or lane < 0 or lane >= get_lane_names().size() or not is_standing(_get_team_of(peer)) or not buy_units(kind, _get_team_of(peer), lane):
		_answer_buy.rpc_id(peer, kind, -1)


## Приказ всей своей армии. С героем (is_following) бойцы идут за ним,
## из вида сверху собираются в точке point.
func request_order(order: Order, point: Vector3, is_following: bool) -> void:
	_ask_order.rpc_id(1, order, point, is_following)


@rpc("any_peer", "call_local", "reliable")
func _ask_order(order: int, point: Vector3, is_following: bool) -> void:
	var peer: int = _get_asker()
	if peer == 0 or order < 0 or order > Order.GATHER or not point.is_finite():
		return
	var leader: Player = null
	for hero: Player in get_tree().get_nodes_in_group("player"):
		if hero.peer_id == peer and is_following:
			leader = hero
	give_order(_get_team_of(peer), order, point.limit_length(Network.get_map_radius()), leader)


func give_order(team: int, order: int, point: Vector3 = Vector3.ZERO, leader: Player = null) -> void:
	# Копия нужна, чтобы сеть заметила перемену.
	var next: PackedInt32Array = orders.duplicate()
	next[team] = order
	orders = next
	_leaders[team] = leader
	_gather_points[team] = leader.global_position if leader else point
	_ranked[team] = []
	_place_army(team)


## Раздаёт бойцам места по текущему приказу.
func _place_army(team: int) -> void:
	if orders[team] != Order.ATTACK and is_bot(team):
		give_order(team, Order.ATTACK)
		return
	var army: Array[Robot] = []
	for robot: Robot in get_tree().get_nodes_in_group("enemies"):
		if robot.team == team and robot.health.is_alive():
			army.append(robot)
	if orders[team] == Order.ATTACK:
		for robot: Robot in army:
			if robot.has_post():
				robot.take_post(Vector3.INF)
		return
	var leader: Player = _leaders[team] if is_instance_valid(_leaders[team]) else null
	if leader and leader.health.is_alive() and leader.global_position.distance_to(_gather_points[team]) > FOLLOW_STEP:
		_gather_points[team] = leader.global_position
		_ranked[team] = []
	if _ranked[team] == army:
		return
	_ranked[team] = army.duplicate()
	var map: RID = get_viewport().find_world_3d().navigation_map
	var free: Array[Robot] = army.duplicate()
	for i in army.size():
		var place: Vector3 = _get_guard_place(team, i) if orders[team] == Order.DEFEND else _gather_points[team] + _get_rank_place(i, leader != null)
		# Место внутри стены или камня сдвигаем туда, где можно стоять.
		var land: Vector3 = NavigationServer3D.map_get_closest_point(map, place * Vector3(1, 0, 1))
		# Первым занимаем ближнее к центру место и отдаём его тому, кто ближе:
		# так никто не проталкивается сквозь уже стоящих.
		var nearest: Robot = null
		for robot: Robot in free:
			if nearest == null or robot.global_position.distance_squared_to(place) < nearest.global_position.distance_squared_to(place):
				nearest = robot
		free.erase(nearest)
		nearest.take_post(place if nearest.is_flying else land)


## Защитники стоят дугой перед базой, лицом к середине карты.
func _get_guard_place(team: int, index: int) -> Vector3:
	var home: Structure = get_core(team)
	var row: int = index / 8
	var angle: float = (index % 8 - 3.5) * 0.3
	var way: Vector3 = to_side(Vector3.FORWARD, team).rotated(Vector3.UP, angle)
	return home.global_position + way * (home.radius + GUARD_GAP + row * RANK_GAP)


## Места кругами вокруг точки. У героя середину оставляем свободной.
func _get_rank_place(index: int, is_around_hero: bool) -> Vector3:
	var ring: int = 1
	var first: int = 0
	while index >= first + ring * 6:
		first += ring * 6
		ring += 1
	var angle: float = TAU * (index - first) / (ring * 6)
	return Vector3.FORWARD.rotated(Vector3.UP, angle) * (ring * RANK_GAP + (HERO_GAP if is_around_hero else 0.0))


## Сколько секунд ещё ждать, пока бойца можно будет нанять.
func get_unlock_left(kind: String) -> int:
	return maxi(ceili(UNLOCK_TIMES.get(kind, 0.0) - fight_time), 0)


func buy_units(kind: String, team: int, lane: int) -> bool:
	var count: int = UNITS[kind][1]
	if outcome != Outcome.NONE or get_unlock_left(kind) > 0 or get_army_size(team) + count > get_army_limit() or not pay(UNITS[kind][2], team):
		return false
	for i in count:
		_queue_unit(kind, team, lane)
	return true


func _queue_unit(kind: String, team: int, lane: int) -> void:
	if is_standing(team) and get_army_size(team) < get_army_limit():
		_queues[team].append([kind, lane])


## Бойцы выходят по одному, чтобы не толкаться в воротах.
func _release_units() -> void:
	for team in _queues.size():
		if _queues[team].is_empty():
			continue
		var next: Array = _queues[team].pop_front()
		_send_unit(next[0], team, next[1])


## Переводит место с точки зрения синих на сторону другой команды.
static func to_side(point: Vector3, team: int) -> Vector3:
	return point.rotated(Vector3.UP, Team.get_turn(team))


## Середина пути: на двух базах отряд обходит центр слева или справа.
## У красных «слева» — это восток: они смотрят на юг.
func get_lane_point(team: int, lane: int) -> Vector3:
	return to_side(Vector3(LANE_OFFSET * (-1.0 if lane == 0 else 1.0), 0.0, 0.0), team)


func _send_unit(kind: String, team: int, lane: int) -> void:
	var side: float = [-1.0, 1.0, [-1.0, 1.0].pick_random()][lane]
	var robot: Robot = _spawn_robot(to_side(Vector3(gate.x * side, 0.0, gate.y), team), SCENES[kind], team)
	robot.goal = get_core(get_foe(team, lane))
	if not Network.is_four:
		robot.route = [get_lane_point(team, lane)] as Array[Vector3]
	robot.health.maximum = roundi(robot.health.maximum * (1.0 + unit_growth * maxi(wave - 1, 0)))
	robot.health.restore()
	robot.health.died.connect(_reward_nearest.bind(robot, robot.bounty))
	if robot is Monster:
		robot.called_help.connect(_send_unit_help.bind(team, lane))


## Титан зовёт пауков своей команды.
func _send_unit_help(count: int, team: int, lane: int) -> void:
	for i in count:
		_queue_unit("spider", team, lane)


## У бойца появилась полоска цвета команды, а за чужого показываем награду.
func _on_robot_entered(node: Node) -> void:
	if not node is Robot or Network.mode == Network.Mode.SERVER:
		return
	if not node.is_node_ready():
		await node.ready
	var robot: Robot = node
	if robot.team != get_team():
		robot.health.died.connect(_show_bounty.bind(robot))
		if robot is Monster and robot.help_count > 0:
			get_tree().call_group("player_ui", "show_big", "Титан врага!")
	HealthBar.attach(robot, robot.health, robot.aim_height * 1.35 + 0.9, 1.1 if robot.aim_height < 1.6 else 2.2, Team.COLORS[robot.team])


# --- Стройка ---

func get_place_problem(point: Vector3, team: int = Team.BLUE) -> String:
	var own: Vector3 = to_side(point, -team)
	if own.z < MIDDLE_GAP or (Network.is_four and absf(own.x) > own.z):
		return "Строить можно только на своей земле"
	if not is_standing(team):
		return "База разрушена"
	var count: int = 0
	for id: int in _towers:
		count += int(_towers[id].turret.team == team)
	return "Больше башен не поставить" if count >= TOWER_LIMIT else super(point, team)


func get_own_towers(team: int) -> Array[int]:
	var ids: Array[int] = []
	for id: int in _towers:
		if _towers[id].turret.team == team:
			ids.append(id)
	return ids


func get_turret(id: int) -> Turret:
	return _towers[id].turret


# --- Для экрана ---

func get_time_left() -> int:
	return maxi(ceili(time_limit - fight_time), 0)


func get_progress_text() -> String:
	if Network.is_four:
		return "Наша база: %d\nБаз осталось: %d" % [get_own_core().health.current, range(get_cores().size()).filter(is_standing).size()]
	return "Наша база: %d\nБаза врага: %d" % [get_own_core().health.current, get_core(1 - get_team()).health.current]


func get_summary() -> String:
	return "Сбито врагов: %d, из них тобой: %d\nЗаработано кредитов: %d\nВремя: %d:%02d" % [kills, hero_kills, earned, int(fight_time) / 60, int(fight_time) % 60]
