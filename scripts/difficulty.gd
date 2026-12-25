class_name Difficulty
extends RefCounted
## Сложность мобов: выбирают в главном меню, по сети её задаёт первый вошедший.
## Всё, чем уровни отличаются, лежит в таблице LEVELS: числа — множители.

## health, damage, speed — здоровье, урон и скорость моба; rate — как часто бьёт;
## count — сколько мобов в волне; bounty — награда; elite — как часто встречаются
## элитные; smart — целится с упреждением и стреляет очередью;
## dodge — как часто уворачивается, когда в него целятся; hunt — во сколько раз
## дальше замечает героя; bot — доход компьютера в «Двух базах».
const LEVELS: Array[Dictionary] = [
	{"title": "Лёгкая", "hint": "Мобов меньше, бьют слабо", "health": 0.75, "damage": 0.5, "speed": 0.9, "rate": 0.8, "count": 0.8, "bounty": 1.0, "elite": 0.0, "smart": false, "dodge": 0.0, "hunt": 1.0, "bot": 0.8},
	{"title": "Обычная", "hint": "Есть элитные мобы, иногда уворачиваются", "health": 1.0, "damage": 1.0, "speed": 1.0, "rate": 1.0, "count": 1.1, "bounty": 1.0, "elite": 1.0, "smart": false, "dodge": 0.15, "hunt": 1.0, "bot": 1.0},
	{"title": "Опасная", "hint": "Целятся на опережение, стреляют очередями, уворачиваются", "health": 1.35, "damage": 1.5, "speed": 1.1, "rate": 1.2, "count": 1.2, "bounty": 1.15, "elite": 2.0, "smart": true, "dodge": 0.4, "hunt": 1.15, "bot": 1.25},
	{"title": "Кошмар", "hint": "Два-три попадания — и конец. Элитные повсюду", "health": 1.8, "damage": 2.0, "speed": 1.2, "rate": 1.4, "count": 1.45, "bounty": 1.35, "elite": 3.5, "smart": true, "dodge": 0.7, "hunt": 1.3, "bot": 1.5},
	{"title": "Апокалипсис", "hint": "Враги уворачиваются, охотятся за тобой и не дают передышки", "health": 2.3, "damage": 2.6, "speed": 1.3, "rate": 1.75, "count": 1.75, "bounty": 1.6, "elite": 5.0, "smart": true, "dodge": 1.0, "hunt": 1.7, "bot": 1.9},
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
	robot.hunt_range *= get_value("hunt")
	robot.health.maximum = maxi(roundi(robot.health.maximum * get_value("health")), 1)
