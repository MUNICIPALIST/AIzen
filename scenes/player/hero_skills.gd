class_name HeroSkills
extends RefCounted
## Прокачка героя: какие навыки есть, сколько у них ступеней и что они дают.
## Одна ступень стоит одно очко. Числа можно менять здесь.

## Навык: название, сколько ступеней, прибавка за ступень.
const SKILLS: Dictionary[String, Array] = {
	"crit_chance": ["Шанс крита", 5, 0.06],
	"crit_power": ["Критический урон", 5, 0.4],
	"vampirism": ["Вампиризм", 5, 0.08],
	"rate_blaster": ["Темп: бластер", 5, 0.08],
	"rate_shotgun": ["Темп: дробовик", 5, 0.08],
	"rate_storm": ["Темп: скорострел", 5, 0.08],
	"rate_needle": ["Темп: снайперка", 5, 0.08],
	"shot_defense": ["Защита от выстрелов", 5, 0.1],
	"melee_defense": ["Защита от мобов вблизи", 5, 0.1],
	"run": ["Скорость бега", 5, 0.05],
	"jump": ["Высота прыжка", 4, 0.25],
	"cooldown": ["Перезарядка способности", 4, 5.0],
}
const GROUPS: Dictionary[String, Array] = {
	"Атака": ["crit_chance", "crit_power", "vampirism", "rate_blaster", "rate_shotgun", "rate_storm", "rate_needle"],
	"Защита": ["shot_defense", "melee_defense"],
	"Движение и способность": ["run", "jump", "cooldown"],
}
## Крит без прокачки бьёт вдвое сильнее.
const BASE_CRIT_POWER: float = 2.0
const BASE_COOLDOWN: float = 30.0
## Столько кредитов должна заработать команда, чтобы каждый получил очко.
const POINT_PRICE: int = 120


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


## Что даёт навык на этой ступени, словами.
static func describe(id: String, rank: int) -> String:
	var value: float = rank * SKILLS[id][2]
	match id:
		"cooldown":
			return "%d с" % (BASE_COOLDOWN - value)
		"crit_power":
			return "%d%%" % roundi((BASE_CRIT_POWER + value) * 100.0)
		"crit_chance", "vampirism":
			return "%d%%" % roundi(value * 100.0)
		"shot_defense", "melee_defense":
			return "−%d%% урона" % roundi(value * 100.0) if rank > 0 else "0%"
	return "%d%%" % roundi((1.0 + value) * 100.0)
