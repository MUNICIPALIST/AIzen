class_name DefenseWaves
extends WaveManager
## Волны для режима «Оборона»: мобы выходят из ворот по одному и идут к базе.
## За каждого дают кредиты. Поражение — когда разрушена база, а не когда погиб герой.
##
## Здесь же решаются все покупки и постройки. Функции request_* вызывает игрок:
## в одиночной игре они срабатывают сразу, а по сети просьба уходит на сервер.
## Кредиты и башни у команды общие.

signal credits_changed(credits: int)
signal boss_appeared(boss: Boss)
## Наша покупка удалась: предмет и сколько ступеней теперь есть.
signal bought(item: String, count: int)
signal buy_refused
## Наш навык стал выше.
signal skill_learned(id: String)
## Башня, которую заказали мы сами, построена.
signal own_tower_built

const SCENES: Dictionary[String, PackedScene] = {
	"robot": preload("res://scenes/enemies/robot.tscn"),
	"spider": preload("res://scenes/enemies/spider.tscn"),
	"drone": preload("res://scenes/enemies/drone.tscn"),
	"strider": preload("res://scenes/enemies/strider.tscn"),
	"boss": preload("res://scenes/enemies/boss.tscn"),
	"bomber": preload("res://scenes/enemies/bomber.tscn"),
	"sniper": preload("res://scenes/enemies/sniper.tscn"),
	"charger": preload("res://scenes/enemies/charger.tscn"),
	"phantom": preload("res://scenes/enemies/phantom.tscn"),
	"oracle": preload("res://scenes/enemies/oracle.tscn"),
	"trooper": preload("res://scenes/enemies/trooper.tscn"),
	"grenadier": preload("res://scenes/enemies/grenadier.tscn"),
	"shielder": preload("res://scenes/enemies/shielder.tscn"),
	"heavy": preload("res://scenes/enemies/heavy.tscn"),
	"siege": preload("res://scenes/enemies/siege.tscn"),
	"jammer": preload("res://scenes/enemies/jammer.tscn"),
	"arachna": preload("res://scenes/enemies/arachna.tscn"),
	"dread": preload("res://scenes/enemies/dread.tscn"),
	"ravager": preload("res://scenes/enemies/ravager.tscn"),
	"mender": preload("res://scenes/enemies/mender.tscn"),
	"reaper": preload("res://scenes/enemies/reaper.tscn"),
	"wartank": preload("res://scenes/enemies/wartank.tscn"),
	"gunship": preload("res://scenes/enemies/gunship.tscn"),
	"flak": preload("res://scenes/enemies/flak.tscn"),
	"raider": preload("res://scenes/enemies/raider.tscn"),
	"warjet": preload("res://scenes/enemies/warjet.tscn"),
}
const PAD: PackedScene = preload("res://scenes/defense/tower_pad.tscn")
const STRIKE: PackedScene = preload("res://scenes/defense/orbital_strike.tscn")
const STRIKE_COST: int = 150
const STRIKE_COOLDOWN: float = 25.0
const MAX_TOWERS: int = 40
const SUPPLY_REWARD: int = 90
## Задание в здании: через сколько секунд волны и сколько за него дают.
const MISSION_DELAY: float = 7.0
const MISSION_REWARD: int = 110
## Насколько сильнее и на сколько секунд помогают электростанция и склад.
const POWER_FACTOR: float = 1.5
const HELP_TIME: float = 60.0
## Ближе к порталу башню не поставить.
const PORTAL_GAP: float = 9.0
## Место вокруг базы, которое займёт крепость пятого уровня.
const CORE_GAP: float = 9.0
## Сколько места нужно башне: радиус основания.
const TOWER_RADIUS: float = 1.4
## Стены, роботы и герои мешают стройке.
const BLOCKING_LAYERS: int = 1 | 2 | 8 | ExactShapes.COARSE_LAYER
const NAMES: Dictionary[String, String] = {
	"robot": "Робот", "spider": "Паук", "drone": "Дрон", "strider": "Шагатель", "boss": "БОСС", "bomber": "Подрывник",
	"sniper": "Снайпер", "charger": "Таран", "phantom": "Фантом", "oracle": "Оракул",
	"squad": "Отряд", "trooper": "Солдат", "grenadier": "Гранатомётчик", "shielder": "Щитоносец", "heavy": "Пулемётчик",
	"siege": "Осадная пушка", "jammer": "Глушилка", "arachna": "БОСС АРАХНА", "dread": "БОСС ДРЕДНОУТ",
	"ravager": "Берсерк", "mender": "Ремонтник", "reaper": "Жнец",
	"wartank": "Вражеский танк", "gunship": "Боевой вертолёт", "flak": "Зенитка", "raider": "Налётчик", "warjet": "Бомбардировщик",
}
## Боссы всегда поодиночке и выходят первыми.
const BOSSES: Array[String] = ["boss", "arachna", "dread"]
## Отряд солдат: кто за кем вступает. Чем дальше волна, тем отряд больше.
const SQUAD: Array[String] = ["trooper", "shielder", "trooper", "grenadier", "heavy", "trooper", "shielder"]
## Что подсказать, когда такой враг вышел впервые за бой.
const TIPS: Dictionary[String, String] = {
	"sniper": "СНАЙПЕР: увидел красный луч — прячься",
	"charger": "ТАРАН: уйди с красной дорожки, пусть врежется в стену",
	"phantom": "ФАНТОМ: невидим и нападает со спины",
	"oracle": "ОРАКУЛ: сбивай его шары, он прикрывает остальных",
	"trooper": "СОЛДАТЫ: охотятся на тебя и заходят с боков",
	"shielder": "ЩИТОНОСЕЦ: обойди сбоку или разбей щит",
	"grenadier": "ГРАНАТОМЁТЧИК: не сиди на одном месте",
	"siege": "ОСАДНАЯ ПУШКА: бьёт дальше башен, уничтожь её сам",
	"jammer": "ГЛУШИЛКА: сбей её, пока она не отключила башни",
	"ravager": "БЕРСЕРК: отбеги от круга и перепрыгни волну",
	"mender": "РЕМОНТНИК: лечит и собирает погибших. Стреляй в баллоны на спине",
	"reaper": "ЖНЕЦ: схватил лучом — перекат или за стену",
	"wartank": "ТАНК: уйди из красного круга и бей в двигатель сзади",
	"gunship": "ВЕРТОЛЁТ: целься в хвостовой винт",
	"flak": "ЗЕНИТКА: не лети прямо, а на земле она слаба",
	"raider": "НАЛЁТЧИКИ: кружат на багги, стреляй на опережение",
	"warjet": "БОМБАРДИРОВЩИК: беги поперёк его пути",
}

@export var core: Structure
## Узел, в который складываем башни.
@export var towers: Node3D
## Земля карты: левый верхний угол и размер (x и z).
@export var area := Rect2(-36, -50, 72, 100)
## Состав волн: «кто сколько» через запятую. Можно добавить свою строку.
@export var waves: Array[String] = [
	"spider 4, robot 2",
	"robot 4, spider 6, raider 2, squad 1",
	"drone 5, robot 5, bomber 2, sniper 1, raider 2, squad 1",
	"arachna 1, spider 8, robot 4, bomber 2, charger 1",
	"drone 8, robot 8, strider 2, bomber 3, sniper 2, oracle 1, mender 1, gunship 1, squad 1, siege 1",
	"spider 14, robot 8, strider 3, drone 6, bomber 4, charger 2, phantom 2, jammer 1, ravager 1, wartank 1, raider 3, squad 1",
	"dread 1, robot 8, drone 6, bomber 4, sniper 2, phantom 2, reaper 1, gunship 1, flak 1, squad 1",
	"spider 12, robot 10, strider 3, charger 3, oracle 2, jammer 2, siege 1, wartank 2, warjet 1, flak 1, ravager 1, mender 1, reaper 1, squad 2",
	"drone 12, robot 10, strider 4, phantom 3, sniper 3, bomber 6, jammer 2, siege 2, wartank 2, gunship 2, warjet 1, raider 4, ravager 2, mender 1, reaper 2, squad 2",
	"boss 1, strider 3, robot 10, spider 10, drone 8, bomber 5, sniper 2, charger 3, phantom 3, oracle 2, jammer 1, siege 1, wartank 3, gunship 2, warjet 2, flak 2, ravager 1, mender 2, reaper 1, squad 2",
]
@export var start_credits: int = 250
@export var credits_per_wave: int = 140
## Пауза между мобами, выходящими из ворот.
@export var spawn_interval: float = 0.8
## На какую долю мобы крепче с каждой новой волной.
@export var health_growth: float = 0.15
## Сколько порталов открыто в каждой волне. Сначала шесть на дорогах, потом шесть за зданиями. Последнее число — для всех дальше.
@export var portals_per_wave: Array[int] = [1, 2, 3, 4, 5, 6, 8, 10, 12]
## На какую долю больше мобов за каждого товарища и сколько кредитов он приносит.
@export var mobs_per_teammate: float = 0.5
@export var credits_per_teammate: int = 150
## Через сколько секунд погибший герой возвращается.
@export var hero_respawn_delay: float = 12.0
## Перед первой волной времени больше: нужно успеть построиться.
@export var first_delay: float = 25.0

var credits: int = 0:
	set(value):
		credits = value
		credits_changed.emit(credits)

## Сколько мобов уничтожил герой за этим компьютером: выстрелами, без башен.
var hero_kills: int = 0

# Эти числа сервер рассылает игрокам, список в scenes/net/net_defense.tres.
var kills: int = 0
var earned: int = 0
var fight_time: float = 0.0
var next_wave_time: float = 0.0
## Особые условия ближайшей волны, см. WaveTwist.
var twist: int = WaveTwist.Kind.NONE:
	set(value):
		twist = value
		Turret.range_factor = WaveTwist.get_value(twist, "tower_range", 1.0)
## Какие порталы открыты: по одному биту на портал.
var open_portals: int = 0:
	set(value):
		_announce_portals(value & ~open_portals)
		open_portals = value
		var portals: Array[Marker3D] = get_portals()
		for i in portals.size():
			if portals[i] is EnemyPortal:
				portals[i].is_open = value >> i & 1

## Сколько секунд ещё действует помощь из зданий.
var power_time: float = 0.0
var ammo_time: float = 0.0

## Через сколько секунд каждая команда снова может ударить с орбиты.
var strike_times: Array[float] = [0.0, 0.0]

var _first_waves: Array[String] = []
## Сколько мобов волны ещё не вышло из порталов.
var _unsent: int = 0
## Те же мобы по порядку: [вид, доля здоровья]. Нужны сохранению.
var _queue: Array = []
## Кто остался от волны, прерванной сохранением: придут только они.
var _rest: Array = []
var _check_time: float = 0.0
var _wrong_time: float = 0.0
## Дробная часть починки базы, по команде.
var _repair: Array[float] = [0.0, 0.0]
var _towers: Dictionary[int, TowerPad] = {}
var _last_tower_id: int = 0
var _supplies_sent: int = 0
var _missions_sent: int = 0
## Здания, где задания ещё не было: повторяемся, когда обойдём все.
var _sites: Array[String] = []
## Где мы сами попросили построить башни: ждём ответа сервера.
var _wished_towers: Array[Vector3] = []
var _portal_order: Array = []
## Налёты между волнами. В «Двух базах» их нет.
var _raids: Raids
## Сохранение боя: только в одиночной обороне.
var saver: BattleSave
## Кого уже встретили в этом бою: подсказку показываем один раз.
var _met: PackedStringArray = []
## Что купил каждый игрок: номер игрока -> предмет -> сколько ступеней.
var _purchases: Dictionary[int, Dictionary] = {}


## Кого сервер умеет показывать игрокам. Список собираем сами: забытый в сцене
## моб у вошедших по сети не появлялся бы вовсе.
func _allow_mobs() -> void:
	var spawner: MultiplayerSpawner = get_parent().get_node_or_null("RobotSpawner")
	if spawner == null:
		return
	var known: Array[String] = []
	for i in spawner.get_spawnable_scene_count():
		known.append(spawner.get_spawnable_scene(i))
	for scene: PackedScene in SCENES.values():
		if scene.resource_path not in known:
			spawner.add_spawnable_scene(scene.resource_path)


func _ready() -> void:
	_allow_mobs()
	credits = start_credits
	_first_waves = waves.duplicate()
	_count_waves()
	for home: Structure in get_cores():
		home.add_guard()
		home.add_town(self)
	enemies.child_entered_tree.connect(_on_robot_entered)
	if not Network.is_bases:
		_raids = Raids.new(self)
		add_child(_raids)
		if not Network.is_online():
			saver = BattleSave.new(self)
			add_child(saver)
	core.health.died.connect(_blow_up_core.bind(core))
	if Network.is_host():
		core.health.died.connect(func() -> void: _finish(Outcome.DEFEAT))
		core.health.changed.connect(_send_health.bind(0))
	var hero: Player = Player.find_local(get_tree())
	if hero:
		watch(hero)
		hero_joined(hero)
	super()


## Помощь зданий общая для всех пушек: в следующий бой она не переходит.
func _exit_tree() -> void:
	Turret.speed_factor = 1.0
	Blaster.team_bonus = 1.0


## Герой за этим компьютером.
func watch(hero: Player) -> void:
	hero.hit_confirmed.connect(func(is_kill: bool, _is_head: bool) -> void: hero_kills += int(is_kill))


## Любой герой вошёл в бой. Вызывается там, где решается игра.
func hero_joined(hero: Player) -> void:
	hero.health.died.connect(_return_hero.bind(hero))
	hero.health.changed.connect(func(_current: int, _maximum: int) -> void: hero.regen_wait = Player.REGEN_DELAY)
	if Network.is_online():
		_receive_state.rpc_id(hero.peer_id, _describe_cores(), _describe_towers(), _describe_extra())
		for cover: Node in get_tree().get_nodes_in_group("navigation_source"):
			if cover is Cover and cover.stage > 0:
				cover.set_stage.rpc_id(hero.peer_id, cover.stage)
		get_tree().call_group("rovers", "tell", hero.peer_id)
		if get_tree().get_nodes_in_group("player").size() > 1:
			credits += credits_per_teammate


## Товарищ вышел: башня, за которой он сидел, снова стреляет сама.
func hero_left(peer: int) -> void:
	for home: Structure in get_cores():
		home.town.bridge.release(peer)
	_purchases.erase(peer)
	for id: int in _towers:
		if _towers[id].turret.driver == peer:
			_set_driver.rpc(id, 0)


func _physics_process(delta: float) -> void:
	for team in strike_times.size():
		strike_times[team] = maxf(strike_times[team] - delta, 0.0)
	power_time = maxf(power_time - delta, 0.0)
	ammo_time = maxf(ammo_time - delta, 0.0)
	Turret.speed_factor = POWER_FACTOR if power_time > 0.0 else 1.0
	Blaster.team_bonus = POWER_FACTOR if ammo_time > 0.0 else 1.0
	if not Network.is_host() or not _is_running:
		return
	next_wave_time = maxf(next_wave_time - delta, 0.0)
	if outcome == Outcome.NONE:
		fight_time += delta
		_repair_cores(delta)
		if not Network.is_bases:
			_check_wave(delta)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("start_wave") and is_preparing():
		request_start()


## Бой идёт: база приносит доход и стреляет.
func is_fighting() -> bool:
	return _is_running and outcome == Outcome.NONE


## Сейчас передышка: можно строить и начать волну раньше.
func is_preparing() -> bool:
	return outcome == Outcome.NONE and next_wave_time > 0.0


func get_seconds_to_wave() -> int:
	return ceili(next_wave_time)


func get_portals() -> Array[Marker3D]:
	var portals: Array[Marker3D] = []
	for node: Node in get_children():
		if node is Marker3D:
			portals.append(node)
	return portals


## Крупно пишет, откуда теперь тоже пойдут враги. На первой волне и так всё ясно.
func _announce_portals(bits: int) -> void:
	if bits == 0 or wave == 0 or not is_inside_tree() or Network.mode == Network.Mode.SERVER:
		return
	var names: PackedStringArray = []
	var portals: Array[Marker3D] = get_portals()
	for i in portals.size():
		if bits >> i & 1 and portals[i] is EnemyPortal:
			names.append(tr(portals[i].title))
	if names:
		get_tree().call_group("player_ui", "show_big", tr("ОТКРЫЛСЯ ПОРТАЛ: %s") % ", ".join(names))


func get_open_portals() -> Array[Marker3D]:
	var portals: Array[Marker3D] = get_portals()
	var result: Array[Marker3D] = []
	for i in portals.size():
		if open_portals >> i & 1:
			result.append(portals[i])
	return result if result else portals


## Откуда ждать врагов, например «север, юг».
func get_portals_text() -> String:
	var names: PackedStringArray = []
	for portal: Marker3D in get_open_portals():
		if portal is EnemyPortal:
			names.append(portal.title)
	return "со всех сторон" if names.size() > 4 else ", ".join(names)


## Кто придёт в следующей волне, например «Паук ×4, Робот ×2».
func get_next_wave_text() -> String:
	var parts: PackedStringArray = []
	# Бесконечные волны сервер придумывает по ходу, у нас они получаются такими же.
	while waves.size() <= wave:
		_add_endless_wave()
	for part: String in waves[wave].split(", "):
		var kind: String = part.get_slice(" ", 0)
		parts.append("%s ×%d" % [NAMES[kind], _scale_count(kind, part.get_slice(" ", 1).to_int())])
	return ", ".join(parts)


## База этой команды. В обороне она одна.
func get_core(_team: int) -> Structure:
	return core


func get_cores() -> Array[Structure]:
	return [core]


## Навык «База чинится сама».
func _repair_cores(delta: float) -> void:
	for home: Structure in get_cores():
		_repair[home.team] += _get_team_bonus("repair", home.team) * 0.1 * delta
		if _repair[home.team] >= 1.0:
			_repair[home.team] -= 1.0
			if home.health.is_alive():
				home.health.current = mini(home.health.current + 1, home.health.maximum)


## Наша команда, наша база и наш удар с орбиты: для экрана.
func get_team() -> int:
	return Team.get_local(get_tree())


func get_own_core() -> Structure:
	return get_core(get_team())


func get_strike_time() -> float:
	return strike_times[get_team()]


## Возвращает кредиты команде: например, за проданную башню.
func refund(amount: int, _team: int) -> void:
	credits += amount


## Тратит кредиты, если их хватает.
func pay(cost: int, _team: int = Team.BLUE) -> bool:
	if credits < cost:
		return false
	credits -= cost
	return true


## Итоги боя: звёзды за целую базу и немного чисел.
func get_summary() -> String:
	var part: float = float(core.health.current) / core.health.maximum
	var stars: int = 0
	if outcome == Outcome.VICTORY:
		stars = 3 if part >= 0.9 else (2 if part >= 0.5 else 1)
	var text: String = "%s%s\n" % ["★".repeat(stars), "☆".repeat(3 - stars)] if outcome != Outcome.NONE and not is_endless else ""
	return text + "Уничтожено: %d, из них тобой: %d\nЗаработано кредитов: %d\nВремя: %d:%02d" % [kills, hero_kills, earned, int(fight_time) / 60, int(fight_time) % 60]


## После победы волны продолжаются, пока база не падёт.
func continue_endless() -> void:
	if outcome != Outcome.VICTORY:
		return
	_timer.kill()
	is_endless = true
	_add_endless_wave()
	outcome = Outcome.NONE
	_schedule_next_wave()


## Чем дальше, тем больше мобов. Каждая третья волна — с боссом, а потом и с двумя.
func _add_endless_wave() -> void:
	var extra: int = waves.size() - 8
	var text: String = "spider %d, robot %d, drone %d, strider %d, bomber %d" % [mini(8 + extra * 2, 24), mini(6 + extra, 16), mini(4 + extra, 14), mini(1 + extra / 2, 6), mini(4 + extra, 12)]
	text += ", sniper %d, charger %d, phantom %d, oracle %d" % [mini(1 + extra / 2, 5), mini(1 + extra / 2, 5), mini(1 + extra / 2, 6), mini(1 + extra / 3, 3)]
	text += ", squad %d, siege %d, jammer %d" % [mini(2 + extra / 3, 4), mini(1 + extra / 2, 5), mini(1 + extra / 3, 3)]
	text += ", ravager %d, mender %d, reaper %d" % [mini(1 + extra / 2, 5), mini(1 + extra / 3, 3), mini(1 + extra / 2, 5)]
	text += ", wartank %d, gunship %d, flak %d, raider %d, warjet %d" % [mini(2 + extra / 3, 5), mini(1 + extra / 3, 4), mini(1 + extra / 4, 3), mini(3 + extra / 2, 8), mini(1 + extra / 4, 3)]
	if waves.size() % 3 == 0:
		var first: int = waves.size() / 3
		text = "%s 1, " % BOSSES[first % 3] + text
		if waves.size() >= 14:
			text = "%s 1, " % BOSSES[(first + 1) % 3] + text
	waves.append(text)
	robots_per_wave.append(_count_robots(_read_wave(text), waves.size()))


## База взрывается несколько раз подряд.
func _blow_up_core(core: Structure) -> void:
	for i in 5:
		Blast.burst(core, core.global_position + Vector3(randf_range(-2, 2), 0.5 + i * 0.7, randf_range(-2, 2)), 1.2 + i * 0.35)
		await get_tree().create_timer(0.22, false).timeout


## Чем больше героев, тем больше мобов. Босс всегда один.
func _scale_count(kind: String, count: int) -> int:
	if kind in BOSSES:
		return count
	# Отрядов за каждого товарища на один больше, зато они не раздуваются.
	if kind == "squad":
		return count + maxi(get_tree().get_nodes_in_group("player").size() - 1, 0)
	var teammates: int = maxi(get_tree().get_nodes_in_group("player").size() - 1, 0)
	count = roundi(count * WaveTwist.get_value(twist, "count", 1.0))
	return maxi(roundi(count * Difficulty.get_value("count") * (1.0 + mobs_per_teammate * teammates)), 1)


func _count_waves() -> void:
	robots_per_wave.clear()
	for i in waves.size():
		robots_per_wave.append(_count_robots(_read_wave(waves[i]), i + 1))


## Сколько солдат в отряде волны с этим номером.
func _get_squad_size(number: int) -> int:
	return clampi(2 + number / 2, 3, SQUAD.size())


## Сколько мобов выйдет: отряд — это сразу несколько.
func _count_robots(kinds: Array[String], number: int) -> int:
	return kinds.size() + kinds.count("squad") * (_get_squad_size(number) - 1)


## Превращает строку в список видов: босс первым, остальные вперемешку.
func _read_wave(text: String) -> Array[String]:
	var kinds: Array[String] = []
	for part: String in text.split(", "):
		var kind: String = part.get_slice(" ", 0)
		for i in _scale_count(kind, part.get_slice(" ", 1).to_int()):
			kinds.append(kind)
	kinds.shuffle()
	for boss: String in BOSSES:
		if boss in kinds:
			kinds.erase(boss)
			kinds.push_front(boss)
	return kinds


func _schedule_next_wave() -> void:
	_wait_for_wave(first_delay if wave == 0 else wave_delay)
	twist = _pick_twist()
	_open_next_portals()
	_raids.plan(wave)
	if saver and wave > 0:
		saver.save_checkpoint()


func _wait_for_wave(time: float) -> void:
	next_wave_time = time
	_timer = create_tween()
	_timer.tween_interval(time)
	_timer.tween_callback(_start_next_wave)


## В «Двух базах» волн нет, поэтому и условий нет.
func _pick_twist() -> int:
	return WaveTwist.pick(wave + 1, _has_boss(waves[wave]), twist)


func _has_boss(text: String) -> bool:
	return BOSSES.any(func(kind: String) -> bool: return kind + " " in text)


## Порталы открываются по одному, и открытые уже не закрываются:
## можно строить оборону там, где она нужна.
func _open_next_portals() -> void:
	var portals: Array[Marker3D] = get_portals()
	if _portal_order.is_empty():
		_portal_order = range(portals.size())
		_portal_order.shuffle()
		# Порталы за зданиями просыпаются последними.
		var rear: Array = _portal_order.filter(func(i: int) -> bool: return portals[i] is EnemyPortal and portals[i].is_rear)
		_portal_order = _portal_order.filter(func(i: int) -> bool: return i not in rear) + rear
	var count: int = mini(portals_per_wave[mini(wave, portals_per_wave.size() - 1)], portals.size())
	var bits: int = 0
	for i in count:
		bits |= 1 << _portal_order[i]
	open_portals = bits


func _start_next_wave() -> void:
	next_wave_time = 0.0
	if outcome != Outcome.NONE:
		return
	var is_resumed: bool = not _rest.is_empty()
	var groups: Array = _group_rest() if is_resumed else _group_wave(_read_wave(waves[wave]), wave + 1)
	wave += 1
	_queue.clear()
	for group: Array in groups:
		_queue.append_array(group)
	_robots_left = _queue.size()
	for hero: Player in get_tree().get_nodes_in_group("player"):
		if hero.health.is_alive():
			hero.health.restore()
	# За передышку башни чинятся сами.
	for turret: Turret in get_tree().get_nodes_in_group("turrets"):
		turret.health.restore()
	MapRuin.heal(get_tree())
	var gates: Array[Marker3D] = get_open_portals()
	if wave > 1 and not is_resumed:
		for i in WaveTwist.get_value(twist, "supplies", 1):
			_send_supply(8.0 + i * 14.0, wave)
	# Груз и задание этой волны уже были до сохранения.
	if not is_resumed:
		_send_mission(wave)
	_unsent = _robots_left
	_timer = create_tween()
	for group: Array in groups:
		var gate: Marker3D = gates.pick_random()
		_timer.tween_callback(_send_group.bind(group, gate.global_position))
		_timer.tween_interval(spawn_interval)


## Кто с кем выходит: солдаты отрядом, остальные по одному.
func _group_wave(kinds: Array[String], number: int) -> Array:
	var groups: Array = []
	for kind: String in kinds:
		if kind == "squad":
			groups.append(_make_squad(_get_squad_size(number)))
		else:
			groups.append([[kind, 1.0]])
	return groups


func _make_squad(size: int) -> Array:
	return SQUAD.slice(0, size).map(func(kind: String) -> Array: return [kind, 1.0])


## То же для врагов, которые остались от прерванной волны.
func _group_rest() -> Array:
	var groups: Array = []
	var soldiers: Array = _rest.filter(func(row: Array) -> bool: return row[0] in SQUAD)
	for row: Array in _rest:
		if row[0] not in SQUAD:
			groups.append([row])
	for i in range(0, soldiers.size(), SQUAD.size()):
		groups.append(soldiers.slice(i, i + SQUAD.size()))
	_rest = []
	return groups


func _send_group(group: Array, point: Vector3) -> void:
	if group[0][0] in SQUAD:
		_send_squad(point, group)
	else:
		_wound(_send_robot(group[0][0], point), group[0][1])
	# Десант Дредноута выходит сверх волны, поэтому вычитаем здесь, а не в _send_squad.
	_unsent -= group.size()
	_queue = _queue.slice(group.size())


func _wound(robot: Robot, share: float) -> void:
	if share < 1.0:
		robot.health.current = maxi(roundi(robot.health.maximum * share), 1)


## Сверяет счёт с теми, кто на самом деле жив. Если моб пропал без следа или
## провалился под карту, бой всё равно пойдёт дальше.
func _check_wave(delta: float) -> void:
	_check_time -= delta
	if _check_time > 0.0 or _robots_left <= 0 or is_preparing():
		return
	_check_time = 1.0
	var alive: int = 0
	for robot: Robot in get_tree().get_nodes_in_group("enemies"):
		if not robot.health.is_alive() or not robot.health.died.is_connected(_on_robot_died):
			continue
		alive += 1
		if robot.global_position.y < -8.0:
			robot.global_position = get_open_portals()[0].global_position + Vector3.UP
			robot.velocity = Vector3.ZERO
	_wrong_time = _wrong_time + 1.0 if alive + _unsent != _robots_left else 0.0
	if _wrong_time < 4.0:
		return
	_wrong_time = 0.0
	push_warning("Счёт волны разошёлся: ждём %d, живы %d" % [_robots_left, alive + _unsent])
	_unsent = maxi(_unsent, 0)
	_robots_left = alive + _unsent
	if _robots_left <= 0:
		_robots_left = 1
		_on_robot_died()


## Отряд выходит весь сразу, тесной группой, и дальше действует сообща.
func _send_squad(point: Vector3, group: Array) -> void:
	var squad := Squad.new()
	for i in group.size():
		var place: Vector3 = point + Vector3(1.3 * (i % 3 - 1), 0.0, 1.3 * (i / 3 - 0.5))
		var trooper: Robot = _send_robot(group[i][0], place)
		_wound(trooper, group[i][1])
		if trooper is Trooper:
			squad.add(trooper)


## Дредноут высадил десант: солдаты сверх волны, но дождаться их надо.
func _drop_squad(point: Vector3) -> void:
	if outcome != Outcome.NONE or get_tree().get_nodes_in_group("enemies").size() > 60:
		return
	_robots_left += 3
	_send_squad(NavigationServer3D.map_get_closest_point(get_viewport().find_world_3d().navigation_map, point * Vector3(1, 0, 1)), _make_squad(3))


func _send_robot(kind: String, point: Vector3) -> Robot:
	var robot: Robot = _spawn_robot(point, SCENES[kind])
	robot.goal = core
	robot.health.maximum = maxi(roundi(robot.health.maximum * (1.0 + health_growth * (wave - 1)) * WaveTwist.get_value(twist, "health", 1.0)), 1)
	robot.walk_speed *= WaveTwist.get_value(twist, "speed", 1.0)
	Difficulty.apply(robot)
	# Элитные появляются со второй волны, и чем дальше, тем чаще.
	var chance: float = minf(0.025 * (wave - 1) * Difficulty.get_value("elite"), 0.4) + WaveTwist.get_value(twist, "elite", 0.0)
	if kind not in BOSSES and kind != "bomber" and randf() < chance:
		robot.make_elite(randi_range(1, 3) as Robot.Elite)
	robot.health.restore()
	robot.health.died.connect(_pay_bounty.bind(robot))
	if kind in BOSSES:
		robot.called_help.connect(_send_help)
	if robot is Dreadnought:
		robot.dropped_squad.connect(_drop_squad)
	return robot


## Моб появился: у всех игроков вешаем полоску здоровья и готовим надпись с наградой.
func _on_robot_entered(node: Node) -> void:
	if not node is Robot or Network.mode == Network.Mode.SERVER:
		return
	if not node.is_node_ready():
		await node.ready
	var robot: Robot = node
	robot.health.died.connect(_show_bounty.bind(robot))
	var kind: String = robot.scene_file_path.get_file().get_basename()
	if TIPS.has(kind) and not _met.has(kind):
		_met.append(kind)
		get_tree().call_group("player_ui", "show_big", TIPS[kind])
	# У босса своя большая полоска наверху экрана.
	if robot is Boss:
		boss_appeared.emit(robot)
	else:
		HealthBar.attach(robot, robot.health, robot.aim_height * 1.35 + 0.9, 1.1 if robot.aim_height < 1.6 else 2.2, Color(1.0, 0.32, 0.22))


## Игрок сбил шар оракула: пусть он исчезнет и у остальных.
func tell_orb_popped(orb: String) -> void:
	_pop_orb.rpc(orb)


@rpc("any_peer", "call_remote", "reliable")
func _pop_orb(orb: String) -> void:
	# Символы из чужого имени в путь не пускаем.
	var node: Node = enemies.get_node_or_null(NodePath(orb.validate_node_name()))
	if node and node.has_method("pop"):
		node.call("pop")


## Босс вызвал пауков: выпускаем их из ворот сверх волны.
func _send_help(count: int) -> void:
	if outcome != Outcome.NONE:
		return
	var gates: Array[Marker3D] = get_open_portals()
	_robots_left += count
	for i in count:
		_send_robot("spider", gates[i % gates.size()].global_position + Vector3(i, 0.0, 0.0))


func _pay_bounty(robot: Robot) -> void:
	var reward: int = _get_reward(robot, _get_team_bonus("bounty", Team.BLUE))
	credits += reward
	kills += 1
	earned += reward


func _get_reward(robot: Robot, bonus: float = 0.0) -> int:
	return maxi(roundi(robot.bounty * Difficulty.get_value("bounty") * (1.0 + bonus) * (1.0 + WaveTwist.get_value(twist, "reward", 0.0))), 1)


## Через несколько секунд после начала волны с неба падает груз.
## Он далеко от базы: сходить за ним или остаться — решать игроку.
func _send_supply(delay: float, number: int) -> void:
	await get_tree().create_timer(delay, false).timeout
	if not is_inside_tree() or outcome != Outcome.NONE or wave != number:
		return
	for i in 40:
		var point := Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * (randf_range(17.0, 33.0) if randf() < 0.4 else randf_range(58.0, 78.0))
		if not Canyon.is_open(point, 3.0):
			continue
		if get_place_problem(point).is_empty() or _towers.size() >= MAX_TOWERS:
			_supplies_sent += 1
			_drop_supply.rpc(_supplies_sent, point, SUPPLY_REWARD + 15 * number)
			return


@rpc("authority", "call_local", "reliable")
func _drop_supply(id: int, point: Vector3, reward: int) -> void:
	SupplyDrop.launch(self, id, point, reward)


## Груз открыт: кредиты команде. Зовёт сам груз, и только на сервере.
func take_supply(reward: int) -> void:
	credits += reward
	earned += reward


## Волна началась, и в одном из зданий появляется задание.
func _send_mission(number: int) -> void:
	await get_tree().create_timer(MISSION_DELAY, false).timeout
	if not is_inside_tree() or outcome != Outcome.NONE or wave != number or get_mission():
		return
	if _sites.is_empty():
		_sites.assign(Mission.SITES.keys())
		_sites.shuffle()
	var site: String = _sites.pop_back()
	var house: Building = get_node_or_null("../Buildings/" + site)
	if house == null:
		return
	var point: Vector3 = house.global_position
	# Пульт и груз ставим там, куда можно дойти, и не вплотную к тайнику.
	if Mission.SITES[site].kind != Mission.Kind.CLEAR:
		for i in 10:
			point = Mission.find_floor(house)
			if point.is_finite() and point.distance_to(house.get_node("Cache").global_position) > 3.5:
				break
		if not point.is_finite():
			return
	_missions_sent += 1
	_start_mission.rpc(_missions_sent, site, point, MISSION_REWARD + 20 * number)


## Задание, которое сейчас идёт, или null.
func get_mission() -> Mission:
	for mission: Mission in get_tree().get_nodes_in_group("missions"):
		if mission.is_active() and not mission.is_queued_for_deletion():
			return mission
	return null


@rpc("authority", "call_local", "reliable")
func _start_mission(id: int, site: String, point: Vector3, reward: int) -> void:
	Mission.launch(self, id, site, point, reward)


## Кто сидит в засаде. Чем дальше бой, тем больше и опаснее.
func pick_ambush(squad: int) -> Array[String]:
	var pool: Array[String] = ["spider", "spider", "robot"]
	if wave >= 3:
		pool.append_array(["robot", "bomber", "trooper", "trooper"])
	if wave >= 4:
		pool.append_array(["phantom", "phantom", "trooper", "grenadier", "shielder"])
	var kinds: Array[String] = []
	for i in mini(_scale_count("spider", mini(1 + squad + wave / 3, 6)), 10):
		kinds.append(pool.pick_random())
	return kinds


## Враг из засады: охотится на героев.
func send_ambusher(kind: String, point: Vector3) -> Robot:
	var robot: Robot = send_extra(kind, point)
	robot.goal = null
	return robot


## Враг сверх волны: чтобы она закончилась, добивать его не обязательно.
func send_extra(kind: String, point: Vector3) -> Robot:
	var robot: Robot = _send_robot(kind, point)
	robot.health.died.disconnect(_on_robot_died)
	robot.health.died.connect(func() -> void: score += points_per_robot)
	return robot


## Задание выполнено: награда и помощь, которую даёт здание. Только на сервере.
func take_mission(bonus: String, reward: int) -> void:
	take_supply(reward * (2 if bonus == "credits" else 1))
	match bonus:
		"power":
			power_time = HELP_TIME
		"ammo":
			ammo_time = HELP_TIME
		"skill":
			# Очки прокачки считаются от заработанного.
			earned += HeroSkills.POINT_PRICE
		"repair":
			for structure: Structure in get_cores() + get_tree().get_nodes_in_group("turrets"):
				if structure.health.is_alive():
					structure.health.current = mini(structure.health.current + ceili(structure.health.maximum * 0.3), structure.health.maximum)
		"strikes":
			var tween: Tween = create_tween()
			for i in 4:
				tween.tween_callback(_strike_crowd)
				tween.tween_interval(1.2)


## Бьёт с орбиты туда, где врагов больше всего.
func _strike_crowd() -> void:
	var mobs: Array[Node] = get_tree().get_nodes_in_group("enemies").filter(func(robot: Robot) -> bool: return robot.health.is_alive())
	var best: Robot = null
	var most: int = 0
	for robot: Robot in mobs:
		var count: int = mobs.filter(func(other: Robot) -> bool: return other.global_position.distance_to(robot.global_position) < 6.0).size()
		if count > most:
			most = count
			best = robot
	if best and outcome == Outcome.NONE:
		_launch_strike.rpc(best.global_position * Vector3(1, 0, 1), Team.BLUE, true)


## Навыки, которые помогают всей команде: берём лучший у товарищей.
func _get_team_bonus(id: String, team: int) -> float:
	var best: float = 0.0
	for hero: Player in get_tree().get_nodes_in_group("player"):
		if hero.team == team:
			best = maxf(best, HeroSkills.get_bonus(hero.skills, id))
	return best


func _show_bounty(robot: Robot) -> void:
	var label := Label3D.new()
	label.text = "+%d" % _get_reward(robot)
	label.modulate = Color(1.0, 0.85, 0.3)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.fixed_size = true
	label.pixel_size = 0.0011
	label.font_size = 40
	label.outline_size = 12
	label.no_depth_test = true
	add_child(label)
	label.global_position = robot.get_aim_point() + Vector3.UP
	label.reset_physics_interpolation()
	var tween: Tween = label.create_tween()
	tween.tween_property(label, "position:y", label.position.y + 1.8, 0.9)
	tween.parallel().tween_property(label, "modulate:a", 0.0, 0.4).set_delay(0.5)
	tween.tween_callback(label.queue_free)


func _on_robot_died() -> void:
	# Волна уже закончена: лишняя смерть не должна запускать следующую ещё раз.
	if _robots_left <= 0:
		return
	if _robots_left == 1:
		credits += credits_per_wave
		earned += credits_per_wave
		while is_endless and waves.size() <= wave:
			_add_endless_wave()
	super()
	if _raids and outcome == Outcome.NONE:
		_raids.on_wave_thinned(_robots_left)


## Сколько секунд этот герой ждёт возвращения.
func get_respawn_time(hero: Player) -> float:
	return maxf(hero_respawn_delay - HeroSkills.get_bonus(hero.skills, "revive"), 1.0)


func _return_hero(hero: Player) -> void:
	await get_tree().create_timer(get_respawn_time(hero), false).timeout
	if is_instance_valid(hero):
		_revive(hero)


func _revive(hero: Player) -> void:
	if outcome != Outcome.NONE or hero.health.is_alive():
		return
	hero.health.restore()
	if hero.is_local:
		hero.respawn()
	else:
		hero.respawn.rpc_id(hero.peer_id)


## Новый сетевой бой: всё с начала, башни и покупки тоже.
func stop_match() -> void:
	_clear_towers.rpc()
	_purchases.clear()
	_portal_order.clear()
	is_endless = false
	waves = _first_waves.duplicate()
	_count_waves()
	var heroes: Array[Node] = get_tree().get_nodes_in_group("player")
	credits = start_credits + credits_per_teammate * maxi(heroes.size() - 1, 0)
	for hero: Player in heroes:
		hero.health.maximum = Player.BASE_HEALTH
		hero.has_regen = false
		hero.skills.clear()
		hero.abilities.reset()
	kills = 0
	earned = 0
	fight_time = 0.0
	next_wave_time = 0.0
	twist = WaveTwist.Kind.NONE
	power_time = 0.0
	ammo_time = 0.0
	_sites.clear()
	if _raids:
		_raids.reset()
	get_tree().call_group("rovers", "reset")
	get_tree().call_group("supplies", "queue_free")
	get_tree().call_group("missions", "queue_free")
	for home: Structure in get_cores():
		home.guard.reset()
		home.town.reset()
		home.health.restore()
	super()


# --- Сохранение боя ---

## Всё, что нужно, чтобы продолжить бой с этого места.
func describe_battle() -> Dictionary:
	var hero: Player = Player.find_local(get_tree())
	var rest: Array = _rest if is_preparing() else _find_rest()
	# Волну, которую не добили, играем ещё раз, но только с оставшимися.
	var passed: int = wave if is_preparing() else wave - 1
	return {
		"kind": Network.get_kind(), "difficulty": Difficulty.level, "wave": passed, "rest": rest, "is_endless": is_endless,
		"score": score, "credits": credits, "kills": kills, "hero_kills": hero_kills, "earned": earned, "fight_time": fight_time,
		"twist": twist, "portals": open_portals, "portal_order": _portal_order, "sites": _sites, "met": _met,
		"strike_time": strike_times[0], "power_time": power_time, "ammo_time": ammo_time,
		"core": [core.health.current, core.health.maximum], "guard": core.guard.describe(), "town": core.town.describe(),
		"towers": _describe_towers(), "purchases": _purchases.get(hero.peer_id, {}),
		"rovers": get_tree().get_nodes_in_group("rovers").filter(func(rover: Node) -> bool: return rover.is_owned).map(func(rover: Node) -> String: return rover.name),
		"skills": hero.skills, "health": hero.health.maximum, "has_regen": hero.has_regen, "ability": hero.abilities.selected,
	}


func get_towers() -> Dictionary[int, TowerPad]:
	return _towers


## Живые враги волны и те, кто ещё не вышел. Засады и налёты не считаем.
func _find_rest() -> Array:
	var rest: Array = _queue.duplicate()
	for robot: Robot in get_tree().get_nodes_in_group("enemies"):
		if robot.health.is_alive() and robot.health.died.is_connected(_on_robot_died):
			rest.append([robot.scene_file_path.get_file().get_basename(), float(robot.health.current) / robot.health.maximum])
	# Боссы, как всегда, первыми.
	return rest.filter(func(row: Array) -> bool: return row[0] in BOSSES) + rest.filter(func(row: Array) -> bool: return row[0] not in BOSSES)


## Продолжает сохранённый бой. Перед волной есть время осмотреться.
func resume_battle(state: Dictionary) -> void:
	_timer.kill()
	is_endless = state.is_endless
	_count_waves()
	while waves.size() <= state.wave:
		_add_endless_wave()
	twist = state.twist
	_portal_order = state.portal_order
	open_portals = state.portals
	_rest = state.rest.filter(func(row: Array) -> bool: return SCENES.has(row[0]))
	_sites.assign(state.sites)
	_met = state.met
	core.guard.restore(state.guard)
	# За мостиком пока никого нет.
	core.town.restore([state.town[0], state.town[1], 0])
	core.health.current = clampi(state.core[0], 1, core.health.maximum)
	for row: Array in state.towers:
		row[6] = 0
		_last_tower_id = maxi(_last_tower_id, row[0])
		if Turret.COSTS.has(row[1]):
			_add_tower.callv(row)
	for rover: Node in get_tree().get_nodes_in_group("rovers"):
		rover.is_owned = rover.is_owned or str(rover.name) in state.rovers
	var hero: Player = Player.find_local(get_tree())
	_purchases[hero.peer_id] = state.purchases
	for id: String in state.skills:
		if HeroSkills.SKILLS.has(id):
			hero.skills[id] = state.skills[id]
	hero.apply_skills()
	hero.abilities.selected = state.ability
	hero.has_regen = state.has_regen
	hero.health.maximum = state.health
	hero.health.restore()
	strike_times[0] = state.strike_time
	power_time = state.power_time
	ammo_time = state.ammo_time
	kills = state.kills
	hero_kills = state.hero_kills
	earned = state.earned
	fight_time = state.fight_time
	score = state.score
	credits = state.credits
	# Сначала опыт: иначе за прошлую волну заплатили бы ещё раз.
	get_tree().call_group("progress", "skip_to", state.wave)
	_wait_for_wave(first_delay)
	# Молча: эта волна уже была, объявлять её не нужно.
	set_block_signals(true)
	wave = state.wave
	set_block_signals(false)
	get_tree().call_group("hud", "show_resumed", wave + 1)


# --- Просьбы игроков ---

func request_start() -> void:
	_ask_start.rpc_id(1)


func request_endless() -> void:
	_ask_endless.rpc_id(1)


func request_tower(kind: Turret.Kind, point: Vector3) -> void:
	_wished_towers.append(point)
	_ask_tower.rpc_id(1, kind, point)


## path — какой из двух путей выбран на третьем уровне, см. TurretPaths.
func request_upgrade(id: int, path: int = -1) -> void:
	_ask_upgrade.rpc_id(1, id, path)


func request_sell(id: int) -> void:
	_ask_sell.rpc_id(1, id)


## Сесть за башню или, если id = 0, выйти из неё.
func request_drive(id: int) -> void:
	_ask_drive.rpc_id(1, id)


func request_strike(point: Vector3) -> void:
	_ask_strike.rpc_id(1, point)


func request_buy(item: String) -> void:
	_ask_buy.rpc_id(1, item)


## Уровень базы («level») или исследование, см. CoreTown.
func request_base(item: String) -> void:
	_ask_base.rpc_id(1, item)


func request_skill(id: String) -> void:
	_ask_skill.rpc_id(1, id)


## Потратить все очки сразу.
## Поднять до максимума эти навыки: один или целую вкладку.
func request_skills_max(ids: Array) -> void:
	_ask_skills_max.rpc_id(1, ids)


func request_all_skills() -> void:
	_ask_all_skills.rpc_id(1)


## Сколько очков прокачки у героя ещё не потрачено.
func get_free_points(hero: Player) -> int:
	return HeroSkills.get_total_points(earned) - HeroSkills.get_spent(hero.skills)


# --- Решает сервер (или сама игра, если игрок один) ---

## Кто просит. Ноль — тот, кто не участвует в бою: его не слушаем.
func _get_asker() -> int:
	if not Network.is_host():
		return 0
	var id: int = multiplayer.get_remote_sender_id() if Network.is_online() else 1
	return id if _find_hero(id) else 0


## За кого играет тот, кто просит.
func _get_team_of(peer: int) -> int:
	return _find_hero(peer).team


## Есть ли такая башня и своя ли она для этого игрока.
func _is_own_tower(id: int, peer: int) -> bool:
	return _towers.has(id) and _towers[id].turret.team == _get_team_of(peer)


func _find_hero(peer: int) -> Player:
	for hero: Player in get_tree().get_nodes_in_group("player"):
		if hero.peer_id == peer:
			return hero
	return null


@rpc("any_peer", "call_local", "reliable")
func _ask_start() -> void:
	if _get_asker() and is_preparing():
		_timer.kill()
		_start_next_wave()


@rpc("any_peer", "call_local", "reliable")
func _ask_endless() -> void:
	if _get_asker():
		continue_endless()


@rpc("any_peer", "call_local", "reliable")
func _ask_tower(kind: int, point: Vector3) -> void:
	var peer: int = _get_asker()
	if peer and Turret.COSTS.has(kind) and point.is_finite():
		_build_tower(kind, point, _get_team_of(peer))


## Строит, если место хорошее и хватает кредитов.
func _build_tower(kind: int, point: Vector3, team: int) -> bool:
	if not is_tower_open(kind, team):
		return false
	if outcome != Outcome.NONE or get_place_problem(point, team) or not pay(Turret.COSTS[kind], team):
		return false
	_last_tower_id += 1
	_add_tower.rpc(_last_tower_id, kind, point, 1, Turret.COSTS[kind], -1, 0, team, -1)
	return true


## Новые башни открывает уровень базы.
func is_tower_open(kind: int, team: int) -> bool:
	return get_core(team).town.level >= Turret.BASE_LEVELS.get(kind, 1)


@rpc("any_peer", "call_local", "reliable")
func _ask_upgrade(id: int, path: int) -> void:
	var peer: int = _get_asker()
	if peer and _is_own_tower(id, peer):
		_improve_tower(id, path)


func _improve_tower(id: int, path: int = -1) -> void:
	var turret: Turret = _towers[id].turret
	if not turret.needs_path():
		path = -1
	elif path not in [0, 1]:
		# Компьютеру всё равно, какой путь.
		path = randi() % 2
	if turret.can_upgrade() and pay(turret.get_upgrade_cost(), turret.team):
		_upgrade_tower.rpc(id, path)


@rpc("any_peer", "call_local", "reliable")
func _ask_sell(id: int) -> void:
	var peer: int = _get_asker()
	if peer and _is_own_tower(id, peer):
		refund(_towers[id].turret.get_refund(), _towers[id].turret.team)
		_remove_tower.rpc(id, false)


@rpc("any_peer", "call_local", "reliable")
func _ask_drive(id: int) -> void:
	var peer: int = _get_asker()
	if peer == 0:
		return
	for other: int in _towers:
		if _towers[other].turret.driver == peer:
			_set_driver.rpc(other, 0)
	if _is_own_tower(id, peer) and _towers[id].turret.driver == 0:
		_set_driver.rpc(id, peer)


@rpc("any_peer", "call_local", "reliable")
func _ask_strike(point: Vector3) -> void:
	var peer: int = _get_asker()
	if peer == 0 or not point.is_finite() or outcome != Outcome.NONE:
		return
	var team: int = _get_team_of(peer)
	if strike_times[team] <= 0.0 and pay(STRIKE_COST, team):
		_launch_strike.rpc(point, team)


@rpc("any_peer", "call_local", "reliable")
func _ask_buy(item: String) -> void:
	var peer: int = _get_asker()
	if peer == 0:
		return
	var owned: Dictionary = _purchases.get_or_add(peer, {})
	var count: int = owned.get(item, 0)
	var team: int = _get_team_of(peer)
	var home: Structure = get_core(team)
	# Защита базы общая на команду, остальное у каждого своё.
	var is_guard: bool = CoreGuard.PRICES.has(item)
	if is_guard:
		count = home.guard.levels[item]
	var price: int = HeroGear.get_price(item, count)
	var is_useless: bool = item == "core" and home.health.current >= home.health.maximum
	if price < 0 or is_useless or outcome != Outcome.NONE or not pay(price, team):
		_answer_buy.rpc_id(peer, item, -1)
		return
	if is_guard:
		home.guard.set_level.rpc(item, count + 1)
		_answer_buy.rpc_id(peer, item, count + 1)
		return
	owned[item] = count + 1
	var hero: Player = _find_hero(peer)
	match item:
		"core":
			home.health.current = mini(home.health.current + HeroGear.CORE_REPAIR, home.health.maximum)
		"armor":
			hero.health.maximum += HeroGear.ARMOR_STEP
			if hero.health.is_alive():
				hero.health.restore()
		"regen":
			hero.has_regen = true
	_answer_buy.rpc_id(peer, item, count + 1)


@rpc("any_peer", "call_local", "reliable")
func _ask_base(item: String) -> void:
	var peer: int = _get_asker()
	if peer == 0 or not (item == "level" or CoreTown.RESEARCH.has(item)):
		return
	if not buy_base(item, _get_team_of(peer)):
		_answer_buy.rpc_id(peer, item, -1)


## Прокачка базы за кредиты команды.
func buy_base(item: String, team: int) -> bool:
	var town: CoreTown = get_core(team).town
	if outcome != Outcome.NONE or town.get_problem(item) or not pay(town.get_price(item), team):
		return false
	town.set_rank.rpc(item, (town.level if item == "level" else town.ranks[item]) + 1)
	return true


@rpc("any_peer", "call_local", "reliable")
func _ask_skill(id: String) -> void:
	var hero: Player = _find_hero(_get_asker())
	if hero == null or not HeroSkills.SKILLS.has(id) or get_free_points(hero) <= 0:
		return
	var rank: int = hero.skills.get(id, 0)
	if rank < HeroSkills.get_max(id):
		_give_skills(hero, {id: rank + 1})


@rpc("any_peer", "call_local", "reliable")
func _ask_all_skills() -> void:
	var hero: Player = _find_hero(_get_asker())
	if hero:
		_give_skills(hero, HeroSkills.spread_points(hero.skills, get_free_points(hero)))


@rpc("any_peer", "call_local", "reliable")
func _ask_skills_max(ids: Array) -> void:
	var hero: Player = _find_hero(_get_asker())
	if hero:
		_give_skills(hero, HeroSkills.fill_skills(hero.skills, ids, get_free_points(hero)))


func _give_skills(hero: Player, ranks: Dictionary[String, int]) -> void:
	if ranks.is_empty():
		return
	var health: int = roundi((ranks.get("health", hero.skills.get("health", 0)) - hero.skills.get("health", 0)) * HeroSkills.SKILLS.health[2])
	_answer_skills.rpc_id(hero.peer_id, ranks)
	hero.skills.merge(ranks, true)
	hero.health.maximum += health
	if hero.health.is_alive():
		hero.health.current += health


## Почему здесь нельзя строить. Пустая строка — можно.
func get_place_problem(point: Vector3, team: int = Team.BLUE) -> String:
	if _towers.size() >= MAX_TOWERS:
		return "Больше башен не поставить"
	if get_core(team).town.find_mount(point).is_finite():
		for id: int in _towers:
			if _towers[id].global_position.distance_to(point) < 1.0:
				return "Место занято"
		return ""
	if not area.has_point(Vector2(point.x, point.z)) or point.y > 9.0 or not Canyon.is_open(point, 0.5):
		return "За краем карты"
	for portal: Marker3D in get_portals():
		if portal.global_position.distance_to(point) < PORTAL_GAP:
			return "Слишком близко к порталу"
	for home: Structure in get_cores():
		if home.global_position.distance_to(point) < CORE_GAP * home.town.get_scale_factor():
			return "Здесь вырастет база"
	for gadget: Node3D in get_tree().get_nodes_in_group("gadgets"):
		if gadget.global_position.distance_to(point) < TOWER_RADIUS + 1.2:
			return "Место занято"
	# Внутри здания башня перекрыла бы проход.
	if Building.covers(get_tree(), point, 1.2):
		return "В здании башню не поставить"
	# Под основанием должно быть ровно: проверяем середину и четыре края.
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	for side: Vector3 in [Vector3.ZERO, Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
		var top: Vector3 = point + side * TOWER_RADIUS * 0.85 + Vector3.UP * 0.3
		var ground: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(top, top + Vector3.DOWN * 0.5, 1))
		if ground.is_empty() or ground.normal.y < 0.97:
			return "Здесь неровно"
	var shape := CylinderShape3D.new()
	shape.radius = TOWER_RADIUS
	shape.height = 1.7
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform.origin = point + Vector3.UP * 1.05
	query.collision_mask = BLOCKING_LAYERS
	return "Место занято" if space.intersect_shape(query, 1) else ""


# --- Происходит у всех ---

@rpc("authority", "call_local", "reliable")
func _add_tower(id: int, kind: int, point: Vector3, level: int, spent: int, health: int, driver: int, team: int, path: int) -> void:
	var pad: TowerPad = PAD.instantiate()
	pad.id = id
	pad.name = "Tower%d" % id
	pad.position = towers.to_local(point)
	towers.add_child(pad)
	_towers[id] = pad
	var wish: int = _wished_towers.find_custom(func(place: Vector3) -> bool: return place.distance_to(point) < 0.1)
	if wish >= 0:
		_wished_towers.clear()
		own_tower_built.emit()
	var home: CoreTown = get_core(team).town
	if home.find_mount(point).is_finite():
		pad.scale = Vector3.ONE * home.get_scale_factor()
	var turret: Turret = pad.build(kind, team)
	turret.is_mounted = home.find_mount(point).is_finite()
	turret.driver = driver
	for i in level - 1:
		turret.upgrade(path if turret.needs_path() else -1)
	turret.spent = spent
	if health > 0:
		turret.health.current = health
	if Network.is_host():
		turret.health.changed.connect(_send_health.bind(id))
		turret.health.died.connect(func() -> void: _remove_tower.rpc(id, true))
		_rebuild_paths()


@rpc("authority", "call_local", "reliable")
func _upgrade_tower(id: int, path: int) -> void:
	if _towers.has(id):
		_towers[id].turret.upgrade(path)


@rpc("authority", "call_local", "reliable")
func _remove_tower(id: int, is_destroyed: bool) -> void:
	if not _towers.has(id):
		return
	_towers[id].remove(is_destroyed)
	_towers.erase(id)
	_rebuild_paths()


@rpc("authority", "call_local", "reliable")
func _clear_towers() -> void:
	for id: int in _towers.keys():
		_remove_tower(id, false)


@rpc("authority", "call_local", "reliable")
func _set_driver(id: int, peer: int) -> void:
	if _towers.has(id):
		_towers[id].turret.driver = peer


@rpc("authority", "call_local", "reliable")
func _launch_strike(point: Vector3, team: int, is_free: bool = false) -> void:
	if not is_free:
		strike_times[team] = STRIKE_COOLDOWN
	var strike: OrbitalStrike = STRIKE.instantiate()
	strike.position = point
	strike.team = team
	get_parent().add_child(strike)


## Ответ на покупку приходит только тому, кто покупал.
@rpc("authority", "call_local", "reliable")
func _answer_buy(item: String, count: int) -> void:
	if count < 0:
		buy_refused.emit()
	else:
		bought.emit(item, count)


@rpc("authority", "call_local", "reliable")
func _answer_skills(ranks: Dictionary) -> void:
	var hero: Player = Player.find_local(get_tree())
	for id: String in ranks:
		for i in ranks[id] - hero.skills.get(id, 0):
			skill_learned.emit(id)
		hero.skills[id] = ranks[id]
	hero.apply_skills()


## Новичку рассказываем, что уже построено.
@rpc("authority", "call_remote", "reliable")
func _receive_state(cores: Array, list: Array, extra: Dictionary) -> void:
	Difficulty.level = clampi(extra.difficulty, 0, Difficulty.LEVELS.size() - 1)
	_count_waves()
	for home: Structure in get_cores():
		home.guard.restore(extra.guards[home.team])
		home.town.restore(extra.towns[home.team])
	for team in cores.size():
		get_core(team).health.current = cores[team]
	for tower: Array in list:
		_add_tower.callv(tower)
	MapRuin.restore(get_tree(), extra.ruin)
	# Вошли посреди задания: ставим его сразу, остальное пришлёт сервер.
	if extra.mission:
		_start_mission.callv(extra.mission)


func _describe_cores() -> Array:
	return [core.health.current]


## Сложность и защита баз.
func _describe_extra() -> Dictionary:
	var guards: Dictionary = {}
	var towns: Dictionary = {}
	for home: Structure in get_cores():
		guards[home.team] = home.guard.describe()
		towns[home.team] = home.town.describe()
	var mission: Mission = get_mission()
	return {"difficulty": Difficulty.level, "guards": guards, "towns": towns, "ruin": MapRuin.describe(get_tree()), "mission": mission.describe() if mission else []}


func get_progress_text() -> String:
	return super() + "\nСложность: " + str(Difficulty.get_value("title"))


func _describe_towers() -> Array:
	var list: Array = []
	for id: int in _towers:
		var turret: Turret = _towers[id].turret
		list.append([id, turret.kind, _towers[id].global_position, turret.level, turret.spent, turret.health.current, turret.driver, turret.team, turret.path])
	return list


## Номер 0 — база синих, −1 — база красных, остальные — башни.
func _send_health(current: int, _maximum: int, id: int) -> void:
	if Network.is_online():
		_set_health.rpc(id, current)


@rpc("authority", "call_remote", "reliable")
func _set_health(id: int, current: int) -> void:
	if id <= 0:
		get_core(-id).health.current = current
	elif _towers.has(id):
		_towers[id].turret.health.current = current


func _rebuild_paths() -> void:
	# Старая башня исчезает только в конце кадра.
	await get_tree().physics_frame
	await get_tree().physics_frame
	get_tree().call_group("navigation_area", "rebuild")
