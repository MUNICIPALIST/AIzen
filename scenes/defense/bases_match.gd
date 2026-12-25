class_name BasesMatch
extends DefenseWaves
## Режим «Две базы»: синие против красных. Побеждает тот, кто разрушит чужую базу.
## Построен на обороне: стройка, магазин и прокачка те же, только у каждой команды
## свои кредиты, башни и армия. Если в команде нет людей, за неё играет BotCommander.
##
## outcome здесь общий для всех: VICTORY — победили синие, DEFEAT — красные.
## Что показать на экране, победу или поражение, решает _report_outcome.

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
## Середина каждого из двух путей: на сколько метров в сторону от центра карты.
const LANE_OFFSET: float = 20.0
## Больше бойцов одновременно у команды не бывает: сервер небольшой.
const ARMY_LIMIT: int = 22
const TOWER_LIMIT: int = 10
## Ближе к середине карты строить нельзя.
const MIDDLE_GAP: float = 4.0
const HERO_BOUNTY: int = 40

@export var red_core: Structure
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
var blue_credits: int = 0:
	set(value):
		blue_credits = value
		_show_own_numbers()
var red_credits: int = 0:
	set(value):
		red_credits = value
		_show_own_numbers()
var blue_earned: int = 0
var red_earned: int = 0
var blue_kills: int = 0
var red_kills: int = 0

var _money: Array[float] = [0.0, 0.0]
var _drain_time: float = 0.0
## Кто ещё не вышел из ворот: по очереди на команду, в каждой [кто, путь].
var _queues: Array[Array] = [[], []]
var _queue_time: float = 0.0


func _ready() -> void:
	for team: int in [Team.BLUE, Team.RED]:
		get_core(team).health.maximum = 400
		get_core(team).health.restore()
	red_core.health.died.connect(_blow_up_core.bind(red_core))
	if Network.is_host():
		red_core.health.died.connect(func() -> void: _finish(Outcome.VICTORY))
		red_core.health.changed.connect(_send_health.bind(-Team.RED))
		for team: int in [Team.BLUE, Team.RED]:
			var bot := BotCommander.new()
			bot.team = team
			bot.game = self
			add_child(bot)
	super()
	robots_per_wave.clear()
	_reset_numbers()


func watch(hero: Player) -> void:
	super(hero)
	_show_own_numbers()


func hero_joined(hero: Player) -> void:
	hero.health.died.connect(_return_hero.bind(hero))
	hero.health.died.connect(_reward.bind(HERO_BOUNTY, Team.other(hero.team)))
	hero.health.changed.connect(func(_current: int, _maximum: int) -> void: hero.regen_wait = Player.REGEN_DELAY)
	if Network.is_online():
		_receive_state.rpc_id(hero.peer_id, _describe_cores(), _describe_towers(), _describe_extra())


func _physics_process(delta: float) -> void:
	super(delta)
	if Network.mode != Network.Mode.SERVER:
		_show_own_numbers()
	if not Network.is_host() or not _is_running or outcome != Outcome.NONE:
		return
	for team: int in [Team.BLUE, Team.RED]:
		_money[team] += (income + income_growth * wave) * (bot_income_factor * Difficulty.get_value("bot") if is_bot(team) else 1.0) * delta
		var whole: int = floori(_money[team])
		_money[team] -= whole
		_earn(whole, team)
	_queue_time -= delta
	if _queue_time <= 0.0:
		_queue_time = 0.45
		_release_units()
	if fight_time > time_limit:
		_drain_time -= delta
		if _drain_time <= 0.0:
			_drain_time = 1.0
			_drain_cores()


# --- Числа команд ---

func get_core(team: int) -> Structure:
	return red_core if team == Team.RED else core


func get_cores() -> Array[Structure]:
	return [core, red_core]


## В команде нет людей, играет компьютер.
func is_bot(team: int) -> bool:
	return get_tree().get_nodes_in_group("player").all(func(hero: Player) -> bool: return hero.team != team)


func get_credits(team: int) -> int:
	return red_credits if team == Team.RED else blue_credits


func refund(amount: int, team: int) -> void:
	if team == Team.RED:
		red_credits += amount
	else:
		blue_credits += amount


func pay(cost: int, team: int = Team.BLUE) -> bool:
	if get_credits(team) < cost:
		return false
	refund(-cost, team)
	return true


## Заработок: кредиты и заодно очки прокачки.
func _earn(amount: int, team: int) -> void:
	refund(amount, team)
	if team == Team.RED:
		red_earned += amount
	else:
		blue_earned += amount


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
	if team == Team.RED:
		red_kills += 1
	else:
		blue_kills += 1


func get_free_points(hero: Player) -> int:
	var sum: int = red_earned if hero.team == Team.RED else blue_earned
	return HeroSkills.get_total_points(sum) - HeroSkills.get_spent(hero.skills)


## Экран показывает числа своей команды: он не знает, что их две.
func _show_own_numbers() -> void:
	if not is_inside_tree() or Network.mode == Network.Mode.SERVER:
		return
	var team: int = get_team()
	if credits != get_credits(team):
		credits = get_credits(team)
	earned = red_earned if team == Team.RED else blue_earned
	kills = red_kills if team == Team.RED else blue_kills


func _reset_numbers() -> void:
	blue_credits = start_credits
	red_credits = start_credits
	blue_earned = 0
	red_earned = 0
	blue_kills = 0
	red_kills = 0


func _describe_cores() -> Array:
	return [core.health.current, red_core.health.current]


# --- Ход боя ---

## Передышек здесь нет: бой идёт всё время.
func is_preparing() -> bool:
	return false


func continue_endless() -> void:
	pass


func _report_outcome() -> void:
	if outcome == Outcome.NONE:
		match_restarted.emit()
	elif (outcome == Outcome.VICTORY) == (get_team() == Team.BLUE):
		all_waves_cleared.emit()
	else:
		team_defeated.emit()


func _finish(result: Outcome) -> void:
	# Засчитываем только первую разрушенную базу.
	if outcome == Outcome.NONE:
		super(result)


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
	for team: int in [Team.BLUE, Team.RED]:
		for i in mini(2 + wave / 3, 5):
			_queue_unit("spider", team, wave % 2)
		for i in mini(1 + wave / 4, 3):
			_queue_unit("robot", team, wave % 2)
	# Башни понемногу чинятся сами.
	for turret: Turret in get_tree().get_nodes_in_group("turrets"):
		turret.health.current = mini(turret.health.current + ceili(turret.health.maximum * 0.25), turret.health.maximum)
	_schedule_next_wave()


## Слабая база разрушается первой, поэтому ничьих не бывает.
func _drain_cores() -> void:
	var cores: Array[Structure] = [core, red_core]
	cores.shuffle()
	cores.sort_custom(func(a: Structure, b: Structure) -> bool: return a.health.current < b.health.current)
	for item: Structure in cores:
		if outcome == Outcome.NONE:
			# Чем дольше тянется бой, тем быстрее рушатся базы.
			item.health.take_damage(core_drain + int((fight_time - time_limit) / 10.0))


func stop_match() -> void:
	super()
	robots_per_wave.clear()
	_queues = [[], []]
	_money = [0.0, 0.0]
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


func request_units(kind: String, lane: int) -> void:
	_ask_units.rpc_id(1, kind, lane)


@rpc("any_peer", "call_local", "reliable")
func _ask_units(kind: String, lane: int) -> void:
	var peer: int = _get_asker()
	if peer == 0:
		return
	if not UNITS.has(kind) or lane not in [0, 1] or not buy_units(kind, _get_team_of(peer), lane):
		_answer_buy.rpc_id(peer, kind, -1)


## Сколько секунд ещё ждать, пока бойца можно будет нанять.
func get_unlock_left(kind: String) -> int:
	return maxi(ceili(UNLOCK_TIMES.get(kind, 0.0) - fight_time), 0)


func buy_units(kind: String, team: int, lane: int) -> bool:
	var count: int = UNITS[kind][1]
	if outcome != Outcome.NONE or get_unlock_left(kind) > 0 or get_army_size(team) + count > ARMY_LIMIT or not pay(UNITS[kind][2], team):
		return false
	for i in count:
		_queue_unit(kind, team, lane)
	return true


func _queue_unit(kind: String, team: int, lane: int) -> void:
	if get_army_size(team) < ARMY_LIMIT:
		_queues[team].append([kind, lane])


## Бойцы выходят по одному, чтобы не толкаться в воротах.
func _release_units() -> void:
	for team: int in [Team.BLUE, Team.RED]:
		if _queues[team].is_empty():
			continue
		var next: Array = _queues[team].pop_front()
		_send_unit(next[0], team, next[1])


## Где середина пути. У красных «слева» — это восток: они смотрят на юг.
func get_lane_point(team: int, lane: int) -> Vector3:
	return Vector3(LANE_OFFSET * (-1.0 if lane == 0 else 1.0) * _get_side(team), 0.0, 0.0)


## Синие на юге (плюс), красные на севере (минус).
func _get_side(team: int) -> float:
	return -1.0 if team == Team.RED else 1.0


func _send_unit(kind: String, team: int, lane: int) -> void:
	var gate := Vector3(get_lane_point(team, lane).x * 1.2, 0.0, 45.5 * _get_side(team))
	var robot: Robot = _spawn_robot(gate, SCENES[kind], team)
	robot.goal = get_core(Team.other(team))
	robot.health.maximum = roundi(robot.health.maximum * (1.0 + unit_growth * maxi(wave - 1, 0)))
	robot.health.restore()
	robot.route = [get_lane_point(team, lane)] as Array[Vector3]
	robot.health.died.connect(_reward.bind(robot.bounty, Team.other(team)))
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
	if point.z * _get_side(team) < MIDDLE_GAP:
		return "Строить можно только на своей половине"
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
	return "Наша база: %d\nБаза врага: %d" % [get_own_core().health.current, get_core(Team.other(get_team())).health.current]


func get_summary() -> String:
	return "Сбито врагов: %d, из них тобой: %d\nЗаработано кредитов: %d\nВремя: %d:%02d" % [kills, hero_kills, earned, int(fight_time) / 60, int(fight_time) % 60]
