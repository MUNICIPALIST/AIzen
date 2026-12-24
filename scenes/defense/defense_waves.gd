class_name DefenseWaves
extends WaveManager
## Волны для режима «Оборона»: мобы выходят из ворот по одному и идут к базе.
## За каждого дают кредиты. Поражение — когда разрушена база, а не когда погиб герой.

signal credits_changed(credits: int)
signal boss_appeared(boss: Monster)

const SCENES: Dictionary[String, PackedScene] = {
	"robot": preload("res://scenes/enemies/robot.tscn"),
	"spider": preload("res://scenes/enemies/spider.tscn"),
	"drone": preload("res://scenes/enemies/drone.tscn"),
	"strider": preload("res://scenes/enemies/strider.tscn"),
	"boss": preload("res://scenes/enemies/boss.tscn"),
}
const BLAST: PackedScene = preload("res://scenes/defense/blast.tscn")
const NAMES: Dictionary[String, String] = {
	"robot": "Робот", "spider": "Паук", "drone": "Дрон", "strider": "Шагатель", "boss": "БОСС",
}

@export var core: Structure
## Состав волн: «кто сколько» через запятую. Можно добавить свою строку.
@export var waves: Array[String] = [
	"spider 4, robot 2",
	"robot 4, spider 6",
	"drone 5, robot 5",
	"spider 12, robot 4, strider 1",
	"drone 8, robot 8, strider 2",
	"spider 16, robot 8, strider 3, drone 6",
	"boss 1, strider 2, robot 8, spider 10, drone 6",
]
@export var start_credits: int = 250
@export var credits_per_wave: int = 140
## Пауза между мобами, выходящими из ворот.
@export var spawn_interval: float = 0.8
## На какую долю мобы крепче с каждой новой волной.
@export var health_growth: float = 0.15
## Через сколько секунд погибший герой возвращается.
@export var hero_respawn_delay: float = 5.0

var credits: int = 0:
	set(value):
		credits = value
		credits_changed.emit(credits)

## Сколько мобов уничтожил сам герой: выстрелами, без башен.
var hero_kills: int = 0

var _kills: int = 0
var _earned: int = 0
var _fight_time: float = 0.0
var _next_wave_time: float = 0.0


func _ready() -> void:
	credits = start_credits
	robots_per_wave.clear()
	for text: String in waves:
		robots_per_wave.append(_read_wave(text).size())
	core.health.died.connect(func() -> void: _finish(Outcome.DEFEAT))
	core.health.died.connect(_blow_up_core)
	var hero: Player = Player.find_local(get_tree())
	hero.hit_confirmed.connect(func(is_kill: bool) -> void: hero_kills += int(is_kill))
	hero.health.died.connect(_return_hero.bind(hero))
	super()


func _physics_process(delta: float) -> void:
	_next_wave_time = maxf(_next_wave_time - delta, 0.0)
	if outcome == Outcome.NONE:
		_fight_time += delta


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("start_wave") and is_preparing():
		_timer.kill()
		_start_next_wave()


## Сейчас передышка: можно строить и начать волну раньше.
func is_preparing() -> bool:
	return outcome == Outcome.NONE and _next_wave_time > 0.0


func get_seconds_to_wave() -> int:
	return ceili(_next_wave_time)


## Кто придёт в следующей волне, например «Паук ×4, Робот ×2».
func get_next_wave_text() -> String:
	var parts: PackedStringArray = []
	for part: String in waves[wave].split(", "):
		parts.append("%s ×%s" % [NAMES[part.get_slice(" ", 0)], part.get_slice(" ", 1)])
	return ", ".join(parts)


## Тратит кредиты, если их хватает.
func pay(cost: int) -> bool:
	if credits < cost:
		return false
	credits -= cost
	return true


## Итоги боя: звёзды за целую базу и немного чисел.
func get_summary() -> String:
	var part: float = float(core.health.current) / core.health.maximum
	var stars: int = 0
	if outcome == Outcome.VICTORY:
		stars = 3 if part >= 0.9 else (2 if part >= 0.5 else 1)
	var text: String = "%s%s\n" % ["★".repeat(stars), "☆".repeat(3 - stars)] if outcome != Outcome.NONE and not is_endless else ""
	return text + "Уничтожено: %d, из них тобой: %d\nЗаработано кредитов: %d\nВремя: %d:%02d" % [_kills, hero_kills, _earned, int(_fight_time) / 60, int(_fight_time) % 60]


## После победы волны продолжаются, пока база не падёт.
func continue_endless() -> void:
	is_endless = true
	_add_endless_wave()
	outcome = Outcome.NONE
	_schedule_next_wave()


## Чем дальше, тем больше мобов. Каждая пятая волна — с боссом.
func _add_endless_wave() -> void:
	var extra: int = waves.size() - 6
	var text: String = "spider %d, robot %d, drone %d, strider %d" % [mini(8 + extra * 2, 24), mini(6 + extra, 16), mini(4 + extra, 14), mini(1 + extra / 2, 6)]
	if waves.size() % 5 == 4:
		text = "boss 1, " + text
	waves.append(text)
	robots_per_wave.append(_read_wave(text).size())


## База взрывается несколько раз подряд.
func _blow_up_core() -> void:
	for i in 5:
		var blast: Blast = BLAST.instantiate()
		core.add_child(blast)
		blast.play(core.global_position + Vector3(randf_range(-2, 2), 0.5 + i * 0.7, randf_range(-2, 2)), 1.2 + i * 0.35)
		await get_tree().create_timer(0.22, false).timeout


## Превращает строку в список видов: босс первым, остальные вперемешку.
func _read_wave(text: String) -> Array[String]:
	var kinds: Array[String] = []
	for part: String in text.split(", "):
		for i in part.get_slice(" ", 1).to_int():
			kinds.append(part.get_slice(" ", 0))
	kinds.shuffle()
	if "boss" in kinds:
		kinds.erase("boss")
		kinds.push_front("boss")
	return kinds


func _schedule_next_wave() -> void:
	super()
	_next_wave_time = wave_delay


func _start_next_wave() -> void:
	_next_wave_time = 0.0
	if outcome != Outcome.NONE:
		return
	var kinds: Array[String] = _read_wave(waves[wave])
	_robots_left = kinds.size()
	wave += 1
	for hero: Player in get_tree().get_nodes_in_group("player"):
		if hero.health.is_alive():
			hero.health.restore()
	# За передышку башни чинятся сами.
	for turret: Turret in get_tree().get_nodes_in_group("turrets"):
		turret.health.restore()
	var gates: Array[Node] = get_children().filter(func(node: Node) -> bool: return node is Marker3D)
	_timer = create_tween()
	for i in kinds.size():
		var gate: Marker3D = gates[1] if kinds[i] == "boss" else gates.pick_random()
		_timer.tween_callback(_send_robot.bind(kinds[i], gate.global_position))
		_timer.tween_interval(spawn_interval)


func _send_robot(kind: String, point: Vector3) -> void:
	var robot: Robot = _spawn_robot(point, SCENES[kind])
	robot.goal = core
	robot.health.maximum = roundi(robot.health.maximum * (1.0 + health_growth * (wave - 1)))
	robot.health.restore()
	robot.health.died.connect(_pay_bounty.bind(robot))
	# У босса своя большая полоска наверху экрана.
	if kind != "boss":
		HealthBar.attach(robot, robot.health, robot.aim_height * 1.35 + 0.9, 1.1 if kind != "strider" else 2.2, Color(1.0, 0.32, 0.22))
	if kind == "boss":
		robot.called_help.connect(_send_help)
		boss_appeared.emit(robot)


## Босс вызвал пауков: выпускаем их из ворот сверх волны.
func _send_help(count: int) -> void:
	if outcome != Outcome.NONE:
		return
	var gates: Array[Node] = get_children().filter(func(node: Node) -> bool: return node is Marker3D)
	_robots_left += count
	for i in count:
		_send_robot("spider", gates[i % gates.size()].global_position + Vector3(i, 0.0, 0.0))


func _pay_bounty(robot: Robot) -> void:
	credits += robot.bounty
	_kills += 1
	_earned += robot.bounty
	var label := Label3D.new()
	label.text = "+%d" % robot.bounty
	label.modulate = Color(1.0, 0.85, 0.3)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.fixed_size = true
	label.pixel_size = 0.0011
	label.font_size = 40
	label.outline_size = 12
	label.no_depth_test = true
	add_child(label)
	label.global_position = robot.get_aim_point() + Vector3.UP
	label.reset_physics_interpolation()
	var tween: Tween = label.create_tween()
	tween.tween_property(label, "position:y", label.position.y + 1.8, 0.9)
	tween.parallel().tween_property(label, "modulate:a", 0.0, 0.4).set_delay(0.5)
	tween.tween_callback(label.queue_free)


func _on_robot_died() -> void:
	if _robots_left == 1:
		credits += credits_per_wave
		_earned += credits_per_wave
		if is_endless:
			_add_endless_wave()
	super()


func _return_hero(hero: Player) -> void:
	await get_tree().create_timer(hero_respawn_delay, false).timeout
	if outcome == Outcome.NONE:
		hero.health.restore()
		hero.respawn()
