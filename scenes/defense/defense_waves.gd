class_name DefenseWaves
extends WaveManager
## Волны для режима «Оборона»: роботы выходят из ворот по одному и идут к базе.
## За каждого дают кредиты. Поражение — когда разрушена база, а не когда погиб герой.

signal credits_changed(credits: int)

@export var core: Structure
@export var start_credits: int = 250
@export var credits_per_robot: int = 15
@export var credits_per_wave: int = 75
## Пауза между роботами, выходящими из ворот.
@export var spawn_interval: float = 0.9
## На какую долю роботы крепче с каждой новой волной.
@export var health_growth: float = 0.5
## Через сколько секунд погибший герой возвращается.
@export var hero_respawn_delay: float = 5.0

var credits: int = 0:
	set(value):
		credits = value
		credits_changed.emit(credits)

var _next_wave_time: float = 0.0


func _ready() -> void:
	credits = start_credits
	core.health.died.connect(func() -> void: _finish(Outcome.DEFEAT))
	var hero: Player = Player.find_local(get_tree())
	hero.health.died.connect(_return_hero.bind(hero))
	super()


func _physics_process(delta: float) -> void:
	_next_wave_time = maxf(_next_wave_time - delta, 0.0)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("start_wave") and is_preparing():
		_timer.kill()
		_start_next_wave()


## Сейчас передышка: можно строить и начать волну раньше.
func is_preparing() -> bool:
	return outcome == Outcome.NONE and _next_wave_time > 0.0


func get_seconds_to_wave() -> int:
	return ceili(_next_wave_time)


## Тратит кредиты, если их хватает.
func pay(cost: int) -> bool:
	if credits < cost:
		return false
	credits -= cost
	return true


func _schedule_next_wave() -> void:
	super()
	_next_wave_time = wave_delay


func _start_next_wave() -> void:
	_next_wave_time = 0.0
	if outcome != Outcome.NONE:
		return
	_robots_left = robots_per_wave[wave]
	wave += 1
	for hero: Player in get_tree().get_nodes_in_group("player"):
		if hero.health.is_alive():
			hero.health.restore()
	# За передышку башни чинятся сами.
	for turret: Turret in get_tree().get_nodes_in_group("turrets"):
		turret.health.restore()
	var gates: Array[Node] = get_children().filter(func(node: Node) -> bool: return node is Marker3D)
	_timer = create_tween()
	for i in _robots_left:
		_timer.tween_callback(_send_robot.bind(gates[i % gates.size()]))
		_timer.tween_interval(spawn_interval)


func _send_robot(gate: Marker3D) -> void:
	_spawn_robot(gate.global_position)
	var robot: Robot = enemies.get_child(-1)
	robot.goal = core
	robot.health.maximum = roundi(robot.health.maximum * (1.0 + health_growth * (wave - 1)))
	robot.health.restore()


func _on_robot_died() -> void:
	credits += credits_per_robot
	if _robots_left == 1:
		credits += credits_per_wave
	super()


func _return_hero(hero: Player) -> void:
	await get_tree().create_timer(hero_respawn_delay, false).timeout
	if outcome == Outcome.NONE:
		hero.health.restore()
		hero.respawn()
