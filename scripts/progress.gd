class_name Progress
extends RefCounted
## Всё, что остаётся у игрока между боями: опыт, задания, рекорды и раскраска.
## Лежит в user://progress.cfg, поэтому обновление игры его не стирает.
## Опыт начисляет ProgressTracker, а показывает ProgressPanel.

const PATH: String = "user://progress.cfg"
const MAX_LEVEL: int = 50
const QUESTS_PER_DAY: int = 3
## С какого уровня оружие появляется в магазине. Чего здесь нет — открыто сразу.
const WEAPON_LEVELS: Dictionary[String, int] = {"needle": 2, "pulse": 3, "cannon": 4, "thunder": 6, "judge": 8, "hail": 5, "rocket": 7}
## Звания: с какого уровня и как называется.
const TITLES: Dictionary[int, String] = {
	1: "Новобранец", 3: "Боец", 6: "Стрелок", 10: "Штурмовик", 15: "Ветеран", 20: "Командир", 30: "Легенда",
}
## Задания на день: что сделать, сколько раз и сколько за это опыта.
const QUESTS: Dictionary[String, Array] = {
	"kills": ["Уничтожь мобов из своей пушки", 60, 150],
	"heads": ["Добей выстрелом в голову", 20, 180],
	"towers": ["Построй башни", 10, 120],
	"waves": ["Отбей волны", 8, 150],
	"wins": ["Победи в любом бою", 1, 220],
	"bosses": ["Уничтожь титана", 1, 220],
	"missions": ["Выполни задания в зданиях", 3, 200],
	"supplies": ["Открой грузы с неба", 3, 180],
	"skills": ["Выучи навыки", 8, 120],
	"purchases": ["Купи вещи в магазине", 5, 120],
	"drones": ["Сбейте дронов всей командой", 20, 130],
	"striders": ["Свалите шагателей всей командой", 5, 160],
	"snipers": ["Уберите снайперов всей командой", 4, 170],
	"chargers": ["Свалите таранов всей командой", 4, 170],
	"clean_wins": ["Победи и сохрани 90% базы", 1, 260],
}
## Что считаем за всё время. Ключи те же, что у заданий.
const RECORDS: Dictionary[String, String] = {
	"matches": "Боёв", "wins": "Побед", "kills": "Сбито тобой", "heads": "В голову", "bosses": "Титанов", "best_wave": "Лучшая волна",
}

static var xp: int = 0
static var stats: Dictionary = {}
## Лучшие звёзды на каждой сложности.
static var stars: Array = [0, 0, 0, 0, 0]
static var paint: int = 0
## День, на который выданы задания, и сколько в каждом сделано.
static var quest_day: String = ""
static var quests: Dictionary = {}

static var _is_loaded: bool = false


# --- Уровни ---

## Сколько опыта нужно, чтобы пройти этот уровень.
static func get_need(level: int) -> int:
	return mini(150 + 100 * level, 1500)


static func get_level(value: int = xp) -> int:
	var level: int = 1
	while level < MAX_LEVEL and value >= get_need(level):
		value -= get_need(level)
		level += 1
	return level


## Сколько опыта набрано внутри текущего уровня.
static func get_level_xp() -> int:
	var value: int = xp
	for level in range(1, get_level()):
		value -= get_need(level)
	return value


static func get_title(level: int = get_level()) -> String:
	var title: String = ""
	for first: int in TITLES:
		if level >= first:
			title = TITLES[first]
	return title


## Прибавляет опыт. Возвращает, что открылось, готовыми строками.
static func add_xp(amount: int) -> PackedStringArray:
	var before: int = get_level()
	xp += maxi(amount, 0)
	var news: PackedStringArray = []
	for level in range(before + 1, get_level() + 1):
		news.append("Уровень %d!" % level)
		news.append_array(get_rewards(level))
	return news


## Готовая подпись к полоске уровня.
static func get_level_text() -> String:
	if get_level() >= MAX_LEVEL:
		return "высший уровень"
	return "%d из %d опыта" % [get_level_xp(), get_need(get_level())]


## Что даёт этот уровень.
static func get_rewards(level: int) -> PackedStringArray:
	var rewards: PackedStringArray = []
	for id: String in WEAPON_LEVELS:
		if WEAPON_LEVELS[id] == level:
			rewards.append("Оружие «%s»" % HeroGear.WEAPONS[HeroGear.WEAPON_IDS.find(id)].title)
	for look: Dictionary in Paints.LIST:
		if look.get("level", 0) == level:
			rewards.append("Раскраска «%s»" % look.title)
	if TITLES.has(level):
		rewards.append("Звание «%s»" % TITLES[level])
	return rewards


# --- Что открыто ---

static func is_weapon_open(id: String) -> bool:
	return get_level() >= WEAPON_LEVELS.get(id, 1)


static func is_paint_open(index: int) -> bool:
	var look: Dictionary = Paints.LIST[index]
	return get_level() >= look.get("level", 1) and get_stat(look.get("stat", "")) >= look.get("count", 0)


## Выбранная раскраска. Закрытую не отдаём, даже если она записана в файле.
static func get_paint() -> int:
	return paint if paint >= 0 and paint < Paints.LIST.size() and is_paint_open(paint) else 0


# --- Счёт и задания ---

static func get_stat(id: String) -> int:
	return stats.get(id, 0)


## Засчитывает событие в рекорды и в задания дня.
## Возвращает номера заданий, которые только что выполнены.
static func count(id: String, amount: int = 1) -> PackedStringArray:
	stats[id] = get_stat(id) + amount
	var done: PackedStringArray = []
	if quests.has(id) and quests[id] < QUESTS[id][1]:
		quests[id] = mini(quests[id] + amount, QUESTS[id][1])
		if quests[id] >= QUESTS[id][1]:
			done.append(id)
	return done


static func is_quest_done(id: String) -> bool:
	return quests.get(id, 0) >= QUESTS[id][1]


static func get_done_quests() -> int:
	return quests.keys().filter(is_quest_done).size()


## Каждый день три новых задания. В один день они у всех одинаковые,
## поэтому друзья могут делать их вместе.
static func refresh_quests(day: String = Time.get_date_string_from_system()) -> void:
	if quest_day == day and quests.size() == QUESTS_PER_DAY:
		return
	quest_day = day
	quests = {}
	var rng := RandomNumberGenerator.new()
	rng.seed = day.hash()
	var ids: Array = QUESTS.keys()
	while quests.size() < QUESTS_PER_DAY:
		quests[ids.pop_at(rng.randi_range(0, ids.size() - 1))] = 0


# --- Файл ---

static func load_file() -> void:
	if _is_loaded:
		refresh_quests()
		return
	_is_loaded = true
	var file := ConfigFile.new()
	# Если запись оборвалась на середине, берём прошлую копию.
	if file.load(PATH) != OK or not file.has_section_key("progress", "xp"):
		file = ConfigFile.new()
		if file.load(PATH + ".old") != OK:
			refresh_quests()
			return
	xp = maxi(int(file.get_value("progress", "xp", 0)), 0)
	paint = int(file.get_value("progress", "paint", 0))
	quest_day = str(file.get_value("progress", "quest_day", ""))
	for id: String in _read_numbers(file, "stats"):
		stats[id] = _read_numbers(file, "stats")[id]
	var saved: Dictionary = _read_numbers(file, "quests")
	for id: String in saved:
		if QUESTS.has(id):
			quests[id] = clampi(saved[id], 0, QUESTS[id][1])
	for i in stars.size():
		stars[i] = clampi(int(file.get_value("stars", str(i), 0)), 0, 3)
	refresh_quests()


static func _read_numbers(file: ConfigFile, section: String) -> Dictionary:
	var result: Dictionary = {}
	if file.has_section(section):
		for key: String in file.get_section_keys(section):
			result[key] = maxi(int(file.get_value(section, key, 0)), 0)
	return result


static func save_file() -> void:
	# Не прочитали — не пишем: иначе затёрли бы прогресс пустым.
	if not _is_loaded:
		return
	var file := ConfigFile.new()
	file.set_value("progress", "xp", xp)
	file.set_value("progress", "paint", paint)
	file.set_value("progress", "quest_day", quest_day)
	for id: String in stats:
		file.set_value("stats", id, stats[id])
	for id: String in quests:
		file.set_value("quests", id, quests[id])
	for i in stars.size():
		file.set_value("stars", str(i), stars[i])
	# Сначала пишем рядом, потом меняем местами: сбой не испортит файл.
	if file.save(PATH + ".new") != OK:
		return
	if FileAccess.file_exists(PATH):
		DirAccess.copy_absolute(PATH, PATH + ".old")
	DirAccess.rename_absolute(PATH + ".new", PATH)
