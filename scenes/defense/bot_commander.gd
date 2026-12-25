class_name BotCommander
extends Node
## Компьютерный командир. Играет за команду, в которой нет людей: строит башни,
## улучшает их и посылает бойцов. Кредиты у него настоящие, подсматривать он не умеет.
## Работает только там, где решается игра.

## Как часто принимает решения, в секундах.
const THINK_TIME: float = 1.5
## Места для башен: x и расстояние от середины карты. Для красных зеркально.
const SPOTS: Array[Vector2] = [
	Vector2(-9, 31), Vector2(9, 31), Vector2(-19, 29), Vector2(19, 29), Vector2(-6, 42), Vector2(6, 42),
	Vector2(-14, 25), Vector2(14, 25), Vector2(-25, 31), Vector2(25, 31), Vector2(-9, 26), Vector2(9, 26),
]
const TOWER_ORDER: Array[Turret.Kind] = [Turret.Kind.GUN, Turret.Kind.GUN, Turret.Kind.CRYO, Turret.Kind.RAIL, Turret.Kind.MORTAR, Turret.Kind.GUN]
## Ближе этого чужие бойцы считаются угрозой базе.
const ALARM_RANGE: float = 24.0

var team: int = Team.RED
var game: BasesMatch

var _time: float = 0.0
## На что копим: «tower», «upgrade» или вид бойца.
var _plan: String = ""
var _lane: int = 1 if Network.is_four else 0
var _purchases_on_lane: int = 0


func _physics_process(delta: float) -> void:
	_time -= delta
	if _time > 0.0 or game.outcome != WaveManager.Outcome.NONE or game.fight_time <= 0.0 or not game.is_bot(team) or not game.is_standing(team):
		return
	_time = THINK_TIME
	if _is_base_in_danger() and game.buy_units(["spider", "robot"].pick_random(), team, _pick_lane()):
		return
	if _plan.is_empty():
		_plan = _choose_plan()
	if _carry_out():
		_plan = ""


func _choose_plan() -> String:
	var towers: int = game.get_own_towers(team).size()
	# Сначала две башни, потом ещё по одной примерно каждую минуту.
	if towers < mini(2 + int(game.fight_time / (90.0 if Network.is_four else 60.0)), 5 if Network.is_four else 7):
		return "tower"
	if randf() < 0.2:
		return "upgrade"
	if game.fight_time > 60.0 and randf() < 0.12:
		return CoreGuard.PRICES.keys().pick_random()
	# Базу компьютер прокачивает раз в пару минут.
	var town: CoreTown = game.get_core(team).town
	if game.fight_time > (170.0 if Network.is_four else 100.0) * town.level and town.level < CoreTown.MAX_LEVEL:
		return "level"
	if game.fight_time > 90.0 and randf() < 0.12:
		return CoreTown.RESEARCH.keys().pick_random()
	var choices: Array[String] = ["spider", "robot", "robot", "drone"]
	if game.get_unlock_left("strider") == 0:
		choices.append_array(["strider", "strider"])
	if game.fight_time > 300.0:
		choices.append("boss")
	return choices.pick_random()


## Возвращает true, если план выполнен или невыполним. Иначе копим дальше.
func _carry_out() -> bool:
	match _plan:
		"tower":
			return _build()
		"upgrade":
			return _upgrade()
		"shield", "guards", "wave":
			return game.buy_guard(_plan, team)
		"level", "damage", "fire", "reach", "armor", "income", "walls":
			return game.get_core(team).town.get_problem(_plan) != "" or game.buy_base(_plan, team)
	if game.get_army_size(team) + BasesMatch.UNITS[_plan][1] > BasesMatch.get_army_limit():
		return true
	if not game.buy_units(_plan, team, _lane):
		return false
	# Несколько покупок подряд идут одним путём: так получается настоящая атака.
	_purchases_on_lane += 1
	if _purchases_on_lane >= (6 if Network.is_four else 4):
		_purchases_on_lane = 0
		_lane = _pick_lane()
	return true


## На четырёх базах чаще всего бьём самого слабого соседа и держимся одной цели:
## размазанная по трём сторонам армия не пробьёт никого.
func _pick_lane() -> int:
	var count: int = game.get_lane_names().size()
	# Первые минуты каждый давит соседа справа: так втроём на одного не нападут.
	if Network.is_four and game.fight_time < 240.0:
		return 1
	if not Network.is_four or randf() < 0.5:
		return randi() % count
	var best: int = 0
	var best_power: float = INF
	for lane in count:
		var foe: int = game.get_foe(team, lane)
		if foe == team or not game.is_standing(foe):
			continue
		var power: float = game.get_core(foe).health.current + 60.0 * game.get_own_towers(foe).size() + randf() * 150.0
		if power < best_power:
			best_power = power
			best = lane
	return best


func _build() -> bool:
	var kind: Turret.Kind = TOWER_ORDER[game.get_own_towers(team).size() % TOWER_ORDER.size()]
	if kind == Turret.Kind.GUN and game.get_own_towers(team).size() > 4:
		kind = [Turret.Kind.TESLA, Turret.Kind.ROCKET, Turret.Kind.LASER].pick_random()
	if not game.is_tower_open(kind, team):
		kind = Turret.Kind.GUN
	if game.get_credits(team) < Turret.COSTS[kind]:
		return false
	for spot: Vector2 in SPOTS:
		if game._build_tower(kind, BasesMatch.to_side(Vector3(spot.x, 0.0, spot.y + (game.get_core(0).global_position.z - 38.0)), team), team):
			return true
	return true


func _upgrade() -> bool:
	var ids: Array[int] = game.get_own_towers(team).filter(func(id: int) -> bool: return game.get_turret(id).can_upgrade())
	if ids.is_empty():
		return true
	var id: int = ids.pick_random()
	if game.get_credits(team) < game.get_turret(id).get_upgrade_cost():
		return false
	game._improve_tower(id)
	return true


func _is_base_in_danger() -> bool:
	var core: Structure = game.get_core(team)
	var count: int = 0
	for robot: Robot in get_tree().get_nodes_in_group("enemies"):
		if robot.team != team and robot.health.is_alive() and robot.global_position.distance_to(core.global_position) < ALARM_RANGE:
			count += 1
	return count >= 3
