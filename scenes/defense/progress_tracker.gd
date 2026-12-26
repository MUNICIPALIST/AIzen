class_name ProgressTracker
extends Node
## Следит за боем и записывает опыт, задания и рекорды игрока за этим
## компьютером. Правила боя не меняет. Есть в «Обороне» и «Двух базах».
## Сколько за что дают, видно в константах.

@export var waves: DefenseWaves

const XP_MOB: int = 1 ## Моба сбила команда: башня, товарищ или ты.
const XP_KILL: int = 2 ## Добавка, если добил ты сам.
const XP_HEAD: int = 1 ## Ещё добавка за голову.
const XP_WAVE: int = 20
const XP_BOSS: int = 100
const XP_MISSION: int = 40
const XP_WIN: int = 150
const XP_LOSS: int = 30
## Во сколько раз больше опыта на каждой сложности.
const LEVEL_FACTORS: Array[float] = [0.8, 1.0, 1.4, 2.0, 2.8]

## Сколько опыта получено в этом бою и на каком уровне бой начался.
var gained: int = 0
var first_level: int = 1
var _rest: float = 0.0
var _opened: PackedStringArray = []
var _is_counted: bool = false
## Последняя отбитая волна: дважды за одну не платим.
var _passed: int = 0


func _ready() -> void:
	add_to_group("progress")
	add_to_group(BattleSave.GROUP)
	add_to_group("player_ui")
	Progress.load_file()
	first_level = Progress.get_level()
	waves.wave_started.connect(_on_wave_started)
	waves.all_waves_cleared.connect(_on_finished.bind(true))
	waves.team_defeated.connect(_on_finished.bind(false))
	waves.match_restarted.connect(_on_restarted)
	waves.bought.connect(func(_item: String, _count: int) -> void: count("purchases"))
	waves.skill_learned.connect(func(_id: String) -> void: count("skills"))
	waves.own_tower_built.connect(func() -> void: count("towers"))
	waves.enemies.child_entered_tree.connect(_on_mob_entered)
	var hero: Player = Player.find_local(get_tree())
	if hero:
		watch(hero)


## Наш герой вошёл в бой.
func watch(hero: Player) -> void:
	hero.hit_confirmed.connect(_on_hit)


func _exit_tree() -> void:
	Progress.save_file()


## Окно закрывают крестиком: успеваем записать.
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		Progress.save_file()


## Засчитывает событие. Зовут и другие узлы через группу progress.
func count(id: String, amount: int = 1) -> void:
	for quest: String in Progress.count(id, amount):
		_tell("Задание выполнено: +%d опыта" % Progress.QUESTS[quest][2])
		_give(Progress.QUESTS[quest][2], 1.0)
		Progress.save_file()


func _on_hit(is_kill: bool, is_head: bool) -> void:
	if not is_kill:
		return
	count("kills")
	if is_head:
		count("heads")
	_give(XP_KILL + (XP_HEAD if is_head else 0))


func _on_mob_entered(node: Node) -> void:
	if not node is Robot:
		return
	if not node.is_node_ready():
		await node.ready
	node.health.died.connect(_on_mob_died.bind(node))


func _on_mob_died(mob: Robot) -> void:
	if mob.team == waves.get_team() or _is_counted:
		return
	_give(XP_MOB)
	if mob is Boss:
		_give(XP_BOSS)
		count("bosses")
		if Difficulty.level >= 2:
			count("hard_bosses")
	else:
		var kind: String = mob.scene_file_path.get_file().get_basename()
		if Progress.QUESTS.has(kind + "s"):
			count(kind + "s")


## Началась волна — значит прошлую отбили.
func _on_wave_started(number: int, _total: int) -> void:
	if Network.is_bases or number < 2:
		return
	_pass_wave(number - 1)


func _pass_wave(number: int) -> void:
	if number <= _passed:
		return
	_passed = number
	count("waves")
	Progress.stats.best_wave = maxi(Progress.get_stat("best_wave"), number)
	_give(XP_WAVE)
	Progress.save_file()


## Бой продолжен из сохранения: за прошлые волны уже заплачено.
func skip_to(number: int) -> void:
	_passed = maxi(_passed, number)


func get_save() -> Dictionary:
	return {"passed": _passed, "gained": gained}


func load_save(state: Dictionary) -> void:
	_passed = state.passed
	gained = state.gained


## Задание в здании выполнено: зовёт Mission.
func finish_mission() -> void:
	count("missions")
	_give(XP_MISSION)


func _on_finished(is_won: bool) -> void:
	if _is_counted:
		return
	_is_counted = true
	count("matches")
	if is_won:
		if not Network.is_bases:
			_pass_wave(waves.wave)
		count("wins")
		if Difficulty.level >= 3:
			count("nightmare_wins")
		if not Network.is_bases:
			var part: float = float(waves.core.health.current) / waves.core.health.maximum
			if part >= 0.9:
				count("clean_wins")
			Progress.stars[Difficulty.level] = maxi(Progress.stars[Difficulty.level], 3 if part >= 0.9 else (2 if part >= 0.5 else 1))
		_give(XP_WIN)
	# За бой, который бросили в самом начале, не платим.
	elif waves.fight_time > 60.0 or waves.wave > 1:
		_give(XP_LOSS)
	Progress.save_file()


func _on_restarted() -> void:
	_is_counted = false
	# После победы волны идут дальше: это всё тот же бой.
	if waves.is_endless:
		return
	gained = 0
	_passed = 0
	_opened.clear()
	first_level = Progress.get_level()


func _give(amount: int, factor: float = LEVEL_FACTORS[Difficulty.level]) -> void:
	# Доли копим: на «Лёгкой» за моба даётся меньше единицы.
	_rest += amount * factor
	var whole: int = floori(_rest + 0.001)
	_rest -= whole
	gained += whole
	var news: PackedStringArray = Progress.add_xp(whole)
	if news:
		_opened.append_array(news)
		_tell("   ".join(news))
		Progress.save_file()


func _tell(text: String) -> void:
	get_tree().call_group("hud", "show_reward", text)


## Строки для меню паузы и итогов боя.
func get_report(is_finished: bool) -> String:
	var level: int = Progress.get_level()
	var text: String = "Опыт за бой: +%d     Уровень %d: %s" % [gained, level, Progress.get_level_text()]
	if is_finished:
		if _opened:
			text += "\n" + ", ".join(_opened.slice(0, 4))
		return text
	for id: String in Progress.quests:
		text += "\n%s %s: %d из %d" % ["✓" if Progress.is_quest_done(id) else "•", Progress.QUESTS[id][0], Progress.quests[id], Progress.QUESTS[id][1]]
	return text
