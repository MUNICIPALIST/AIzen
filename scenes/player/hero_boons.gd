class_name HeroBoons
extends Node
## Усиления на один бой. После каждой волны герою предлагают три, он берёт одно.
## Они меняют не числа, а манеру игры: одному выгодно бить издалека,
## другому — вплотную, третьему — считать патроны. Вместе складываются в связки.
## Всё считается у того, кто стреляет, поэтому по сети передавать нечего.

signal changed

## Название, что делает, предел.
const BOONS: Dictionary[String, Array] = {
	"last_shot": ["Последний патрон", "Последний выстрел в магазине бьёт вчетверо сильнее", 1],
	"head_blast": ["Горячая голова", "Убийство в голову взрывает врага и ранит соседей", 2],
	"finish": ["Без пощады", "По врагам, у которых меньше трети здоровья, урон +60%", 2],
	"far": ["Дальний глаз", "Чем дальше цель, тем больнее: до +50% с 40 метров", 2],
	"close": ["В упор", "Ближе 8 метров урон +45%", 2],
	"streak": ["Разгон", "Каждое убийство подряд даёт +12% урона, до +60%. Серия гаснет за 5 секунд", 1],
	"spark": ["Искра", "Каждое пятое попадание бьёт молнией по двум соседям", 2],
	"frost": ["Ледяные заряды", "Каждое третье попадание замедляет врага на 2 секунды", 1],
	"reload": ["Добыча", "Убийство возвращает в магазин четверть зарядов", 2],
	"motion": ["На ходу", "После подката, переката или прыжка 3 секунды урон +50%", 1],
	"legs": ["Подсечка", "По ногам и щитам урон вдвое больше", 1],
	"giant": ["Охотник", "По шагателям и боссу урон +35%", 2],
}
const STREAK_TIME: float = 5.0
const SPARK_RANGE: float = 9.0
const BLAST_RADIUS: float = 4.0

var owned: Dictionary[String, int] = {}
## Сколько убийств подряд и сколько секунд серия ещё держится.
var streak: int = 0
var streak_left: float = 0.0

var _hits: int = 0
var _motion_left: float = 0.0
## Взрывы и молнии новых взрывов и молний не вызывают.
var _is_chaining: bool = false

@onready var _hero: Player = get_parent()


func _physics_process(delta: float) -> void:
	streak_left = maxf(streak_left - delta, 0.0)
	if streak_left <= 0.0:
		streak = 0
	_motion_left = maxf(_motion_left - delta, 0.0)
	if _hero.moves.kind != HeroMoves.Kind.NONE or not _hero.is_on_floor():
		_motion_left = 3.0


func get_count(id: String) -> int:
	return owned.get(id, 0)


func add(id: String) -> void:
	owned[id] = get_count(id) + 1
	changed.emit()


func clear() -> void:
	owned.clear()
	streak = 0
	changed.emit()


## Три разных усиления, которые ещё можно взять.
func offer() -> Array[String]:
	var free: Array[String] = []
	for id: String in BOONS:
		if get_count(id) < BOONS[id][2]:
			free.append(id)
	free.shuffle()
	return free.slice(0, 3)


## Во сколько раз сильнее этот выстрел. is_last: последний заряд магазина.
func get_factor(robot: Robot, part: int, is_head: bool, is_last: bool) -> float:
	if owned.is_empty():
		return 1.0
	var bonus: float = 0.0
	var distance: float = robot.global_position.distance_to(_hero.global_position)
	if robot.health.current * 3 < robot.health.maximum:
		bonus += 0.6 * get_count("finish")
	bonus += 0.5 * get_count("far") * clampf((distance - 12.0) / 28.0, 0.0, 1.0)
	if distance < 8.0:
		bonus += 0.45 * get_count("close")
	if not robot.is_head_deadly:
		bonus += 0.35 * get_count("giant")
	if _motion_left > 0.0:
		bonus += 0.5 * get_count("motion")
	bonus += 0.12 * mini(streak, 5) * get_count("streak")
	var factor: float = 1.0 + bonus
	if is_last and get_count("last_shot"):
		factor *= 4.0
	if get_count("legs") and not is_head and part in [Robot.Part.LEGS, Robot.Part.LEFT_SHIELD, Robot.Part.RIGHT_SHIELD]:
		factor *= 2.0
	return factor


## Зовёт бластер после каждого попадания во врага.
func on_hit(robot: Robot, damage: int, is_kill: bool, is_head: bool) -> void:
	if is_kill:
		streak += 1
		streak_left = STREAK_TIME
	if _is_chaining or owned.is_empty():
		return
	_is_chaining = true
	_hits += 1
	var point: Vector3 = robot.get_aim_point()
	if is_kill:
		var back: int = get_count("reload")
		if back:
			_hero.gun.give(ceili(_hero.gun.get_magazine() * 0.25 * back))
		if is_head and get_count("head_blast"):
			Blast.burst(get_tree().current_scene, point, 0.9)
			for other in _find_near(robot, point, BLAST_RADIUS):
				_hurt(other, 10 * get_count("head_blast"), point, true)
	elif get_count("frost") and _hits % 3 == 0:
		_chill.rpc(robot.get_path())
	if get_count("spark") and _hits % 5 == 0:
		for other in _find_near(robot, point, SPARK_RANGE).slice(0, 2):
			Lightning.strike(get_tree().current_scene, point, other.get_aim_point(), Color(0.4, 0.8, 1.0))
			_hurt(other, maxi(roundi(damage * 0.5), 3) * get_count("spark"), point, false)
	_is_chaining = false


## Скоростью врагов управляет сервер, а иней виден всем.
@rpc("any_peer", "call_local", "reliable")
func _chill(path: NodePath) -> void:
	var robot: Robot = get_node_or_null(path) as Robot
	if robot and robot.health.is_alive():
		robot.chill(0.5, 2.0)


func _find_near(robot: Robot, point: Vector3, radius: float) -> Array:
	return get_tree().get_nodes_in_group("enemies").filter(func(other: Robot) -> bool:
		return other != robot and other.team != _hero.team and other.health.is_alive() and other.get_aim_point().distance_to(point) < radius)


func _hurt(robot: Robot, damage: int, from: Vector3, is_blast: bool) -> void:
	if is_blast:
		robot.feel_hit(Robot.Part.BLAST, from.direction_to(robot.get_aim_point()), damage)
	var is_kill: bool = robot.health.current <= damage
	robot.take_damage(damage)
	if is_kill:
		_hero.hit_confirmed.emit(true, false)
