class_name Squad
extends RefCounted
## Отряд солдат. Бойцы делятся тем, что видят, и действуют вместе:
## одни прижимают героя огнём, другие в это время обходят его с боков.
## Каждые несколько секунд роли меняются. Щитоносец идёт первым, гранатомётчик
## выкуривает того, кто засел за укрытием, раненые отходят.
## Работает только там, где решается игра.

enum Duty {
	MARCH, ## Герой далеко: идём к нему строем.
	SUPPRESS, ## Стоит там, откуда видно героя, и стреляет очередями.
	FLANK, ## Обходит сбоку или со спины.
	PUSH, ## Наступает в лоб.
	SEARCH, ## Герой пропал: прочёсываем место, где его видели.
	RETREAT, ## Ранен: отходит за укрытие.
}

## Ближе этого начинается бой, дальше — марш.
const FIGHT_RANGE: float = 34.0
## Через столько секунд без глаз на героя отряд начинает искать.
const MEMORY: float = 4.0
const FIRE_LIMIT: int = 3
const SHIFT_TIME: float = 6.5
## Все отряды, чтобы они не лезли на одного героя с одной стороны.
static var all: Array[Squad] = []

var members: Array[Trooper] = []
var victim: Player
var last_seen: Vector3
var seen_ago: float = 100.0
## Сколько герой сидит на одном месте. По такому летят гранаты.
var camp_time: float = 0.0
var grenade_wait: float = 3.0

var _camp_point: Vector3
var _shift: float = 0.0
var _turn: int = 0
var _last_frame: int = -1
var _radio: float = 0.0
var _side: float = [-1.0, 1.0].pick_random()


func _init() -> void:
	all = all.filter(func(squad: Squad) -> bool: return not squad.is_gone())
	all.append(self)


func add(trooper: Trooper) -> void:
	members.append(trooper)
	trooper.squad = self


func is_gone() -> bool:
	return members.is_empty()


## Зовёт каждый боец, но считаем один раз за кадр.
func update(delta: float) -> void:
	var frame: int = Engine.get_physics_frames()
	if frame == _last_frame:
		return
	_last_frame = frame
	members = members.filter(func(trooper: Variant) -> bool: return is_instance_valid(trooper) and trooper.health.is_alive())
	if members.is_empty():
		return
	seen_ago += delta
	grenade_wait -= delta
	_choose_victim()
	if victim == null:
		return
	if victim.global_position.distance_to(_camp_point) > 4.5:
		_camp_point = victim.global_position
		camp_time = 0.0
	camp_time += delta
	# По рации иногда передают, где герой: вечно прятаться не выйдет.
	_radio -= delta
	if _radio <= 0.0 and seen_ago > MEMORY:
		_radio = 7.0
		last_seen = victim.global_position + Vector3(randf_range(-6, 6), 0, randf_range(-6, 6))
	_shift -= delta
	if _shift <= 0.0:
		_shift = SHIFT_TIME * randf_range(0.8, 1.2)
		_give_orders()


## Боец увидел героя и сообщает остальным.
func report(point: Vector3) -> void:
	last_seen = point
	seen_ago = 0.0


## Идёт ли охота. Иначе бойцы ведут себя как обычные мобы и идут на базу.
func is_hunting() -> bool:
	return victim != null


func get_center() -> Vector3:
	var sum := Vector3.ZERO
	for trooper: Trooper in members:
		sum += trooper.global_position
	return sum / maxf(members.size(), 1.0)


func _choose_victim() -> void:
	if members.is_empty():
		return
	var center: Vector3 = get_center()
	var best: Player = null
	var best_distance: float = INF
	for hero: Player in members[0].get_tree().get_nodes_in_group("player"):
		if hero.team == members[0].team or not hero.health.is_alive() or hero.is_hidden:
			continue
		var distance: float = hero.global_position.distance_to(center) - (10.0 if hero == victim else 0.0)
		# Другой отряд уже занят этим героем — возьмём товарища, если он недалеко.
		for squad: Squad in all:
			if squad != self and squad.victim == hero:
				distance += 15.0
		if distance < best_distance:
			best = hero
			best_distance = distance
	if best != victim:
		victim = best
		_shift = 0.0
		if victim:
			last_seen = victim.global_position


## Раздаёт роли. Кто в прошлый раз прикрывал, теперь идёт в обход.
func _give_orders() -> void:
	_turn += 1
	var center: Vector3 = get_center()
	if center.distance_to(last_seen) > FIGHT_RANGE:
		for i in members.size():
			members[i].take_order(Duty.MARCH, i, 0.0)
		return
	if seen_ago > MEMORY:
		for i in members.size():
			members[i].take_order(Duty.SEARCH, i, TAU * i / members.size())
		return
	# Герой слаб или нас намного больше — давим все сразу.
	var is_weak: bool = victim.health.current < victim.health.maximum * 0.4
	_side = -_side
	var flankers: int = 0
	for i in members.size():
		var trooper: Trooper = members[i]
		if trooper.wants_retreat():
			trooper.take_order(Duty.RETREAT, i, 0.0)
			continue
		match trooper.role:
			Trooper.Role.SHIELD:
				trooper.take_order(Duty.PUSH, i, 0.0)
			Trooper.Role.HEAVY, Trooper.Role.GRENADIER:
				trooper.take_order(Duty.SUPPRESS, i, 0.0)
			_:
				if is_weak:
					trooper.take_order(Duty.PUSH, i, 0.35 * (i % 3 - 1))
				elif (i + _turn) % 2 == 0 and flankers < 3:
					flankers += 1
					trooper.take_order(Duty.FLANK, i, _side * (1.25 + 0.5 * (flankers - 1)) * (-1.0 if flankers == 2 else 1.0))
				else:
					trooper.take_order(Duty.SUPPRESS, i, 0.0)


## Одновременно по герою бьют не больше трёх бойцов: бой жаркий, но честный.
func may_fire(by: Trooper) -> bool:
	return members.filter(func(other: Trooper) -> bool: return other != by and other.is_firing()).size() < FIRE_LIMIT


## Занято ли это место кем-то из своих.
func is_taken(point: Vector3, by: Trooper) -> bool:
	return members.any(func(other: Trooper) -> bool: return other != by and other.get_post().distance_to(point) < 2.6)
