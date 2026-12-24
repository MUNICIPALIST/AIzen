class_name WaveManager
extends Node3D
## Выпускает роботов волнами, считает очки и решает, чем кончился бой.
## Точки появления — дочерние узлы Marker3D, их можно двигать в редакторе.
## В сетевой игре всё это делает сервер, а игрокам приходят готовые
## wave, score и outcome. Они вызывают те же сигналы.

signal wave_started(number: int, total: int)
signal score_changed(score: int)
## Уничтожен последний робот последней волны.
signal all_waves_cleared
## Живых героев не осталось.
signal team_defeated
## В сетевой игре начался новый бой.
signal match_restarted

enum Outcome {
	NONE, ## Бой ещё идёт.
	VICTORY,
	DEFEAT,
}

## Сколько роботов в каждой волне. Добавь число — появится ещё одна волна.
@export var robots_per_wave: Array[int] = [2, 3, 4, 5]
## Сколько роботов добавить в каждую волну за каждого товарища.
@export var extra_robots_per_teammate: int = 1
## Пауза перед каждой волной в секундах.
@export var wave_delay: float = 3.0
## Через сколько секунд после конца сетевого боя начать новый.
@export var restart_delay: float = 8.0
## Очки за одного робота.
@export var points_per_robot: int = 100
## Узел, в который складываем роботов.
@export var enemies: Node3D

const ROBOT: PackedScene = preload("res://scenes/enemies/robot.tscn")

var score: int = 0:
	set(value):
		if value != score:
			score = value
			score_changed.emit(score)
## Номер текущей волны, 0 — бой ещё не начался.
var wave: int = 0:
	set(value):
		if value != wave:
			wave = value
			if wave > 0:
				wave_started.emit(wave, robots_per_wave.size())
var outcome: Outcome = Outcome.NONE:
	set(value):
		if value == outcome:
			return
		outcome = value
		_report_outcome()

## Волны идут без конца: их число не показываем.
var is_endless: bool = false

var _robots_left: int = 0
var _robots_spawned: int = 0
var _is_running: bool = false
var _timer: Tween


func _ready() -> void:
	# На сервере бой начнётся, когда войдёт первый игрок.
	if not Network.is_online():
		_is_running = true
		_schedule_next_wave()


func _report_outcome() -> void:
	match outcome:
		Outcome.NONE:
			match_restarted.emit()
		Outcome.VICTORY:
			all_waves_cleared.emit()
		Outcome.DEFEAT:
			team_defeated.emit()


func _physics_process(_delta: float) -> void:
	if not _is_running or outcome != Outcome.NONE:
		return
	var heroes: Array[Node] = get_tree().get_nodes_in_group("player")
	if heroes.any(func(hero: Player) -> bool: return hero.health.is_alive()):
		return
	_finish(Outcome.DEFEAT)


## Герой вошёл в игру и вышел из неё. Нужно только обороне.
func hero_joined(_hero: Player) -> void:
	pass


func hero_left(_peer: int) -> void:
	pass


## Начинает бой с первой волны. Вызывается только на сервере.
func restart_match() -> void:
	stop_match()
	_is_running = true
	for hero: Player in get_tree().get_nodes_in_group("player"):
		hero.health.restore()
		# Место своего героя знает только сам игрок, поэтому просим его.
		if hero.peer_id in multiplayer.get_peers():
			hero.respawn.rpc_id(hero.peer_id)
	_schedule_next_wave()


## Убирает роботов и обнуляет счёт. Сервер ждёт игроков.
func stop_match() -> void:
	_is_running = false
	if _timer:
		_timer.kill()
	for node: Node in enemies.get_children():
		node.queue_free()
	_robots_left = 0
	wave = 0
	score = 0
	outcome = Outcome.NONE


## Строка о ходе боя для меню.
func get_progress_text() -> String:
	if is_endless:
		return "Волна %d\nОчки: %d" % [wave, score]
	return "Волна %d из %d\nОчки: %d" % [wave, robots_per_wave.size(), score]


## Дополнительная строка для меню итогов.
func get_summary() -> String:
	return ""


func _finish(result: Outcome) -> void:
	if _timer:
		_timer.kill()
	outcome = result
	if Network.is_online():
		_timer = create_tween()
		_timer.tween_interval(restart_delay)
		_timer.tween_callback(restart_match)


func _schedule_next_wave() -> void:
	# Tween привязан к этому узлу: он встаёт на паузу вместе с игрой.
	_timer = create_tween()
	_timer.tween_interval(wave_delay)
	_timer.tween_callback(_start_next_wave)


func _start_next_wave() -> void:
	if outcome != Outcome.NONE:
		return
	# Лечит всех и возвращает в бой погибших товарищей.
	var heroes: Array[Node] = get_tree().get_nodes_in_group("player")
	for hero: Player in heroes:
		hero.health.restore()
	_robots_left = robots_per_wave[wave] + extra_robots_per_teammate * maxi(heroes.size() - 1, 0)
	for point: Vector3 in _pick_spawn_points(_robots_left):
		_spawn_robot(point)
	wave += 1


func _spawn_robot(point: Vector3, scene: PackedScene = ROBOT, team: int = Team.RED) -> Robot:
	var robot: Robot = scene.instantiate()
	robot.team = team
	# По имени игроки понимают, о каком роботе говорит сервер.
	_robots_spawned += 1
	robot.name = "Robot%d" % _robots_spawned
	robot.position = enemies.to_local(point)
	enemies.add_child(robot)
	robot.reset_physics_interpolation()
	robot.state = Robot.State.CHASE
	robot.health.died.connect(_on_robot_died)
	return robot


## Выбирает самые далёкие от героев точки, чтобы робот не возник за спиной.
func _pick_spawn_points(count: int) -> Array[Vector3]:
	var points: Array[Vector3] = []
	for marker: Node in get_children():
		if marker is Marker3D:
			points.append(marker.global_position)
	points.sort_custom(func(a: Vector3, b: Vector3) -> bool:
		return _distance_to_heroes(a) > _distance_to_heroes(b))

	var result: Array[Vector3] = []
	for i in count:
		# Если роботов больше, чем точек, следующих ставим рядом.
		var lap: int = i / points.size()
		result.append(points[i % points.size()] + Vector3(2.5 * lap, 0.0, 0.0))
	return result


## Расстояние до ближайшего героя.
func _distance_to_heroes(point: Vector3) -> float:
	var nearest: float = INF
	for hero: Player in get_tree().get_nodes_in_group("player"):
		nearest = minf(nearest, point.distance_to(hero.global_position))
	return nearest


func _on_robot_died() -> void:
	if outcome != Outcome.NONE:
		return
	score += points_per_robot
	_robots_left -= 1
	if _robots_left > 0:
		return
	if wave < robots_per_wave.size():
		_schedule_next_wave()
	else:
		_finish(Outcome.VICTORY)
