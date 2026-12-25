class_name Difficulty
extends RefCounted
## Сложность мобов: выбирают в главном меню, по сети её задаёт первый вошедший.
## Всё, чем уровни отличаются, лежит в таблице LEVELS: числа — множители.

## health, damage, speed — здоровье, урон и скорость моба; rate — как часто бьёт;
## count — сколько мобов в волне; bounty — награда; elite — как часто встречаются
## элитные; smart — целится с упреждением и стреляет очередью;
## bot — доход компьютера в «Двух базах».
const LEVELS: Array[Dictionary] = [
	{"title": "Лёгкая", "hint": "Мобов меньше, бьют слабо", "health": 0.75, "damage": 0.5, "speed": 0.9, "rate": 0.8, "count": 0.8, "bounty": 1.0, "elite": 0.0, "smart": false, "bot": 0.8},
	{"title": "Обычная", "hint": "Есть элитные мобы и подрывники", "health": 1.0, "damage": 1.0, "speed": 1.0, "rate": 1.0, "count": 1.0, "bounty": 1.0, "elite": 1.0, "smart": false, "bot": 1.0},
	{"title": "Опасная", "hint": "Мобы целятся на опережение и стреляют очередями", "health": 1.35, "damage": 1.5, "speed": 1.1, "rate": 1.2, "count": 1.2, "bounty": 1.15, "elite": 2.0, "smart": true, "bot": 1.25},
	{"title": "Кошмар", "hint": "Два-три попадания — и конец. Элитные повсюду", "health": 1.8, "damage": 2.0, "speed": 1.2, "rate": 1.4, "count": 1.45, "bounty": 1.35, "elite": 3.5, "smart": true, "bot": 1.5},
]
const NORMAL: int = 1

static var level: int = NORMAL


static func get_value(id: String) -> Variant:
	return LEVELS[level][id]


## Усиливает моба, который только что появился. Решает сервер.
static func apply(robot: Robot) -> void:
	robot.damage = maxi(roundi(robot.damage * get_value("damage")), 1)
	robot.walk_speed *= get_value("speed")
	robot.attack_interval /= get_value("rate")
	robot.health.maximum = maxi(roundi(robot.health.maximum * get_value("health")), 1)
