class_name WaveTwist
extends RefCounted
## Особые условия волны. Каждая волна просит играть немного иначе:
## в метель не видно врагов издалека, рой требует взрывов, броня — точности.
## Условие выбирает сервер, номер приходит всем в DefenseWaves.twist.

enum Kind { NONE, BLIZZARD, SWARM, ARMOR, RUSH, NIGHT, TREASURE }

## Название, подсказка игроку и числа. Чего нет в списке — то обычное.
## count, health, speed — множители; tower_range — дальность башен;
## reward — на сколько больше кредитов за врагов.
const KINDS: Dictionary[Kind, Dictionary] = {
	Kind.NONE: {"title": "", "hint": ""},
	Kind.BLIZZARD: {
		"title": "Метель", "hint": "Видно плохо, башни стреляют ближе. За врагов +40%",
		"tower_range": 0.7, "reward": 0.4, "color": Color(0.75, 0.9, 1.0),
	},
	Kind.SWARM: {
		"title": "Рой", "hint": "Врагов почти вдвое больше, но они слабые. Бей взрывами",
		"count": 1.8, "health": 0.5, "reward": -0.3, "color": Color(0.7, 1.0, 0.45),
	},
	Kind.ARMOR: {
		"title": "Тяжёлая броня", "hint": "Враги крепкие и медленные. Целься в голову. За врагов +30%",
		"health": 1.5, "speed": 0.82, "reward": 0.3, "color": Color(0.8, 0.7, 1.0),
	},
	Kind.RUSH: {
		"title": "Рывок", "hint": "Враги бегут! Замедляй их и держи базу",
		"health": 0.85, "speed": 1.4, "reward": 0.2, "color": Color(1.0, 0.6, 0.3),
	},
	Kind.NIGHT: {
		"title": "Затмение", "hint": "Темно. Врагов выдают огни. Элитные чаще, за врагов +40%",
		"elite": 0.2, "reward": 0.4, "color": Color(0.55, 0.6, 1.0),
	},
	Kind.TREASURE: {
		"title": "Караван", "hint": "За врагов платят вдвое, и упадут два груза",
		"reward": 1.0, "supplies": 2, "color": Color(1.0, 0.85, 0.3),
	},
}


static func get_value(kind: int, id: String, normal: Variant) -> Variant:
	return KINDS[kind].get(id, normal)


## Выбирает условие для волны. Первая волна и волны с боссом — без сюрпризов,
## и дважды подряд одно и то же не выпадает.
static func pick(number: int, has_boss: bool, last: int) -> Kind:
	if number < 2 or has_boss:
		return Kind.NONE
	# Каждая четвёртая волна обычная, чтобы особые не приелись.
	if randf() < 0.25 and last != Kind.NONE:
		return Kind.NONE
	var kinds: Array = KINDS.keys().filter(func(kind: Kind) -> bool: return kind != Kind.NONE and kind != last)
	return kinds.pick_random()
