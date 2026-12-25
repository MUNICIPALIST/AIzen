class_name HeroSkills
extends RefCounted
## Прокачка героя: какие навыки есть, сколько у них ступеней и что они дают.
## Одна ступень стоит одно очко. Числа можно менять здесь.

## Навык: название, сколько ступеней, прибавка за ступень.
const SKILLS: Dictionary[String, Array] = {
	"damage": ["Урон оружия", 5, 0.08],
	"giant": ["Урон по великанам", 4, 0.2],
	"crit_chance": ["Шанс крита", 5, 0.06],
	"crit_power": ["Критический урон", 5, 0.4],
	"vampirism": ["Вампиризм", 5, 0.08],
	"recoil": ["Меньше отдача", 5, 0.1],
	"reload": ["Быстрее перезарядка", 5, 0.08],
	"magazine": ["Больше магазин", 5, 0.15],
	"rate_blaster": ["Темп: бластер", 5, 0.08],
	"rate_shotgun": ["Темп: дробовик", 5, 0.08],
	"rate_storm": ["Темп: скорострел", 5, 0.08],
	"rate_needle": ["Темп: снайперка", 5, 0.08],
	"rate_pulse": ["Темп: импульс", 5, 0.08],
	"rate_cannon": ["Темп: каратель", 5, 0.08],
	"rate_thunder": ["Темп: громобой", 5, 0.08],
	"rate_judge": ["Темп: судья", 5, 0.08],
	"rate_rocket": ["Темп: молот", 5, 0.08],
	"rate_hail": ["Темп: град", 5, 0.08],
	"health": ["Здоровье", 5, 2.0],
	"shot_defense": ["Защита от выстрелов", 5, 0.1],
	"melee_defense": ["Защита от мобов вблизи", 5, 0.1],
	"revive": ["Быстрее возвращение в бой", 4, 1.5],
	"run": ["Скорость бега", 5, 0.05],
	"jump": ["Высота прыжка", 4, 0.25],
	"climb": ["Скорость залезания", 3, 0.3],
	"cooldown": ["Перезарядка способности", 4, 5.0],
	"ability_power": ["Сила и время способности", 4, 0.15],
	"grenade_power": ["Урон и радиус гранаты", 5, 0.2],
	"grenade_cooldown": ["Перезарядка гранаты", 4, 1.0],
	"bounty": ["Награда за врагов", 4, 0.05],
	"repair": ["База чинится сама", 4, 1.0],
}
## Вкладки окна прокачки.
const GROUPS: Dictionary[String, Array] = {
	"Урон": ["damage", "giant", "crit_chance", "crit_power", "vampirism"],
	"Оружие": ["recoil", "reload", "magazine", "rate_blaster", "rate_shotgun", "rate_storm", "rate_needle", "rate_pulse", "rate_cannon", "rate_thunder", "rate_judge", "rate_rocket", "rate_hail"],
	"Защита": ["health", "shot_defense", "melee_defense", "revive"],
	"Движение": ["run", "jump", "climb"],
	"Умения": ["cooldown", "ability_power", "grenade_power", "grenade_cooldown", "bounty", "repair"],
}
## Крит без прокачки бьёт вдвое сильнее.
const BASE_CRIT_POWER: float = 2.0
const BASE_COOLDOWN: float = 30.0
## Столько кредитов должна заработать команда, чтобы каждый получил очко.
const POINT_PRICE: int = 90
const BASE_GRENADE_COOLDOWN: float = 8.0
## Столько секунд герой ждёт возвращения без прокачки.
const BASE_REVIVE: float = 12.0


static func get_max(id: String) -> int:
	return SKILLS[id][1]


## Прибавка от навыка: 0.12 значит плюс 12%.
static func get_bonus(skills: Dictionary[String, int], id: String) -> float:
	return skills.get(id, 0) * SKILLS[id][2]


static func get_cooldown(skills: Dictionary[String, int]) -> float:
	return BASE_COOLDOWN - get_bonus(skills, "cooldown")


## Очков за бой: одно сразу и ещё по одному за заработок команды.
static func get_total_points(earned: int) -> int:
	return 1 + earned / POINT_PRICE


static func get_spent(skills: Dictionary[String, int]) -> int:
	var sum: int = 0
	for id: String in skills:
		sum += skills[id]
	return sum


## На что потратить все очки сразу: сначала самые отстающие навыки, а темп
## отдельных пушек в последнюю очередь. Возвращает новые ступени.
## То же для выбранных навыков, по кругу: сначала всем первую ступень, потом вторую.
static func fill_skills(skills: Dictionary[String, int], ids: Array, points: int) -> Dictionary[String, int]:
	var result: Dictionary[String, int] = {}
	for rank in 5:
		for id: String in SKILLS:
			if points > 0 and id in ids and result.get(id, skills.get(id, 0)) == rank and rank < get_max(id):
				result[id] = rank + 1
				points -= 1
	return result


static func spread_points(skills: Dictionary[String, int], points: int) -> Dictionary[String, int]:
	var result: Dictionary[String, int] = {}
	for is_rate: bool in [false, true]:
		for rank in 5:
			for id: String in SKILLS:
				var now: int = result.get(id, skills.get(id, 0))
				if points > 0 and id.begins_with("rate_") == is_rate and now == rank and rank < get_max(id):
					result[id] = rank + 1
					points -= 1
	return result


## Что даёт навык на этой ступени, словами.
static func describe(id: String, rank: int) -> String:
	var value: float = rank * SKILLS[id][2]
	match id:
		"cooldown":
			return "%d с" % (BASE_COOLDOWN - value)
		"grenade_cooldown":
			return "%d с" % (BASE_GRENADE_COOLDOWN - value)
		"revive":
			return "%.1f с" % (BASE_REVIVE - value)
		"health":
			return "+%d" % value
		"repair":
			return "%d за 10 с" % value
		"recoil", "reload":
			return "−%d%%" % roundi(value * 100.0) if value > 0.0 else "0%"
		"crit_power":
			return "%d%%" % roundi((BASE_CRIT_POWER + value) * 100.0)
		"crit_chance", "vampirism":
			return "%d%%" % roundi(value * 100.0)
		"shot_defense", "melee_defense":
			return "−%d%% урона" % roundi(value * 100.0) if rank > 0 else "0%"
	return "%d%%" % roundi((1.0 + value) * 100.0)
