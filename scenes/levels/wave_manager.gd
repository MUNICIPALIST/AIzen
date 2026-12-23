class_name WaveManager
extends Node3D
## Выпускает роботов волнами и считает очки.
## Точки появления — дочерние узлы Marker3D, их можно двигать в редакторе.

signal wave_started(number: int, total: int)
signal score_changed(score: int)
## Уничтожен последний робот последней волны.
signal all_waves_cleared

## Сколько роботов в каждой волне. Добавь число — появится ещё одна волна.
@export var robots_per_wave: Array[int] = [2, 3, 4, 5]
## Пауза перед каждой волной в секундах.
@export var wave_delay: float = 3.0
## Очки за одного робота.
@export var points_per_robot: int = 100
## Узел, в который складываем роботов.
@export var enemies: Node3D

const ROBOT: PackedScene = preload("res://scenes/enemies/robot.tscn")

var score: int = 0
## Номер текущей волны, 0 — бой ещё не начался.
var wave: int = 0

var _robots_left: int = 0
var _player: Player


func _ready() -> void:
	_player = get_tree().get_first_node_in_group("player")
	_schedule_next_wave()


func _schedule_next_wave() -> void:
	# Tween привязан к этому узлу: он встаёт на паузу вместе с игрой.
	var tween: Tween = create_tween()
	tween.tween_interval(wave_delay)
	tween.tween_callback(_start_next_wave)


func _start_next_wave() -> void:
	if not _player.health.is_alive():
		return
	_player.health.heal_fully()
	_robots_left = robots_per_wave[wave]
	wave += 1
	for point: Vector3 in _pick_spawn_points(_robots_left):
		_spawn_robot(point)
	wave_started.emit(wave, robots_per_wave.size())


func _spawn_robot(point: Vector3) -> void:
	var robot: Robot = ROBOT.instantiate()
	enemies.add_child(robot)
	robot.global_position = point
	robot.reset_physics_interpolation()
	robot.state = Robot.State.CHASE
	robot.health.died.connect(_on_robot_died)


## Выбирает самые далёкие от героя точки, чтобы робот не возник за спиной.
func _pick_spawn_points(count: int) -> Array[Vector3]:
	var points: Array[Vector3] = []
	for marker: Node in get_children():
		if marker is Marker3D:
			points.append(marker.global_position)
	var center: Vector3 = _player.global_position
	points.sort_custom(func(a: Vector3, b: Vector3) -> bool:
		return a.distance_squared_to(center) > b.distance_squared_to(center))

	var result: Array[Vector3] = []
	for i in count:
		# Если роботов больше, чем точек, следующих ставим рядом.
		var lap: int = i / points.size()
		result.append(points[i % points.size()] + Vector3(1.2 * lap, 0.0, 0.0))
	return result


func _on_robot_died() -> void:
	score += points_per_robot
	score_changed.emit(score)
	_robots_left -= 1
	if _robots_left > 0:
		return
	if wave < robots_per_wave.size():
		_schedule_next_wave()
	else:
		all_waves_cleared.emit()
