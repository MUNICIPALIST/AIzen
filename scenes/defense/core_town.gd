class_name CoreTown
extends Node3D
## Прокачка базы, как ратуша в стратегиях: пять уровней. С каждым крепость
## больше и прочнее, приносит больше кредитов и открывает новые башни.
## С третьего уровня на ней стоят свои турели, с пятого стреляет главное орудие.
## Здесь же исследования: они усиливают все башни команды.
## Решает сервер, у игроков — вид и числа для экрана.

signal changed

const MAX_LEVEL: int = 5
## Цена второго, третьего, четвёртого и пятого уровня.
const PRICES: Array[int] = [300, 700, 1300, 2200]
## Сколько здоровья прибавляется к обычному.
const HEALTH: Array[int] = [0, 120, 280, 480, 750]
## Кредитов в секунду.
const INCOME: Array[float] = [1.5, 3.0, 5.0, 7.5, 10.0]
const RADIUS: Array[float] = [3.4, 4.4, 5.7, 5.7, 6.9]
## Из чего сложено столкновение башни на каждом уровне: радиус, низ, верх.
## Повторяет модель: широкие стены внизу, тонкая башня, корона и шпиль.
const SOLIDS: Array[Array] = [
	[[3.2, 0.0, 3.0], [2.65, 3.0, 7.7]],
	[[4.5, 0.0, 2.4], [2.65, 2.4, 8.4], [4.2, 8.7, 11.8]],
	[[5.0, 0.0, 2.4], [2.65, 2.4, 8.4], [4.2, 8.7, 11.8]],
	[[5.0, 0.0, 2.4], [2.65, 2.4, 10.0], [4.7, 10.0, 12.0], [1.9, 12.0, 13.5], [4.2, 13.5, 16.6]],
	[[6.8, 0.0, 2.6], [2.65, 2.6, 10.0], [4.7, 10.0, 12.0], [4.2, 13.5, 16.6], [1.9, 16.6, 20.3], [1.9, 12.0, 13.5]],
]
## Четыре пилона с пулемётами: место, ширина и высота.
const PYLON := Vector3(3.05, 6.5, 3.05)
const PYLON_SIZE: float = 1.75
const HEIGHT: Array[float] = [5.0, 8.0, 8.0, 13.0, 13.0]
## Верх щита над землёй: чуть выше самой высокой детали уровня.
const TOP: Array[float] = [9.0, 15.0, 15.0, 19.5, 22.5]
## Что открывает уровень.
const NEWS: Array[String] = [
	"",
	"Командный мостик: E — вести бой всей базой. Светлый луч у стены поднимает в рубку: оттуда можно стрелять. 4 гнезда для твоих башен на стенах. Новые башни: тесла и ракетница.",
	"Четыре своих пулемёта на пилонах. На мостике: ударная волна, форсаж башен и ремонт. Новая башня: лазер.",
	"Корона с лазерами и ракетами, купол на мостике. Башни — до 4 уровня.",
	"Главное орудие бьёт до 70 м, с мостика целишься им сам. Ещё 4 гнезда. Башни — до 5 уровня.",
]
## Исследование: название, подсказка, цена первой ступени, прибавка за ступень.
const RESEARCH: Dictionary[String, Array] = {
	"damage": ["Мощные заряды", "урон башен", 160, 0.15],
	"fire": ["Охлаждение", "скорость стрельбы башен", 160, 0.1],
	"reach": ["Дальномеры", "дальность башен", 140, 0.06],
	"armor": ["Броня башен", "прочность башен, чинятся сами", 120, 0.3],
	"income": ["Добыча", "пассивный доход базы", 150, 0.25],
	"walls": ["Толстые стены", "здоровье базы", 130, 0.2],
}
## В «Двух базах» места меньше, поэтому крепость тоже меньше.
const SMALL: float = 0.72
## Доход в «Двух базах» и без того есть, поэтому здесь половина.
const BASES_INCOME: float = 0.5
const GUN_POINTS: Array[Vector3] = [Vector3(3.43, 6.52, 3.43), Vector3(-3.43, 6.52, 3.43), Vector3(-3.43, 6.52, -3.43), Vector3(3.43, 6.52, -3.43)]
const CROWN_POINTS: Array[Vector3] = [Vector3(0, 11.5, 3.4), Vector3(0, 11.5, -3.4), Vector3(3.4, 11.5, 0), Vector3(-3.4, 11.5, 0)]
## Гнёзда на стенах для башен игрока: место и с какого уровня базы.
const MOUNTS: Array[Array] = [
	[Vector3(0, 2.45, 4.6), 2], [Vector3(4.6, 2.45, 0), 2], [Vector3(0, 2.45, -4.6), 2], [Vector3(-4.6, 2.45, 0), 2],
	[Vector3(4.7, 2.2, 4.7), 5], [Vector3(4.7, 2.2, -4.7), 5], [Vector3(-4.7, 2.2, -4.7), 5], [Vector3(-4.7, 2.2, 4.7), 5],
]
const CANNON_INTERVAL: float = 14.0
const CANNON_RANGE: float = 70.0
const CANNON_RADIUS: float = 7.0
const CANNON_DAMAGE: int = 45
const CANNON_CHARGE: float = 1.3
const CRYSTAL: Vector3 = Vector3(0, 18.4, 0)
const RAY: PackedScene = preload("res://scenes/weapons/laser_beam.tscn")

var level: int = 1
var ranks: Dictionary[String, int] = {"damage": 0, "fire": 0, "reach": 0, "armor": 0, "income": 0, "walls": 0}
## Тот, кто считает кредиты: DefenseWaves. Без типа, иначе скрипты ссылаются по кругу.
var waves: Node

## Рубка на вершине, откуда герой командует базой.
var bridge: BaseBridge

var _nests: Array[Node3D] = []
var _core: Structure
var _base_health: int
var _solid_level: int = 0
## Где рубка стояла до прокачки: герой внутри поднимается вместе с ней.
var _cabin := Transform3D()
## Простая форма базы: по ней обходят враги.
var _coarse: StaticBody3D
var _solids: Array[CollisionShape3D] = []
var _money: float = 0.0
var _repair: float = 0.0
var _cannon_time: float = 0.0
var _guns: Array[Turret] = []
var _sound := AudioStreamPlayer3D.new()


func _ready() -> void:
	name = "Town"
	_core = get_parent()
	_base_health = _core.health.maximum
	_sound.bus = &"SFX"
	_sound.unit_size = 30.0
	_sound.position.y = 6.0
	add_child(_sound)
	bridge = BaseBridge.new()
	add_child(bridge)
	_apply()


func _exit_tree() -> void:
	Turret.boosts[_core.team] = {}


func get_scale_factor() -> float:
	return SMALL if Network.is_bases else 1.0


## Доход в секунду на этом уровне.
func get_income(at_level: int = level) -> float:
	return INCOME[at_level - 1] * (1.0 + RESEARCH.income[3] * ranks.income) * (BASES_INCOME if Network.is_bases else 1.0)


func get_health(at_level: int = level) -> int:
	return roundi((_base_health + HEALTH[at_level - 1]) * (1.0 + RESEARCH.walls[3] * ranks.walls))


## Цена следующего уровня или ступени. Минус один — дальше некуда.
func get_price(item: String) -> int:
	if item == "level":
		return PRICES[level - 1] if level < MAX_LEVEL else -1
	return int(RESEARCH[item][2]) * (ranks[item] + 1) if ranks[item] < MAX_LEVEL else -1


## Почему купить нельзя. Пустая строка — можно.
func get_problem(item: String) -> String:
	if get_price(item) < 0:
		return "Готово"
	if item != "level" and ranks[item] >= level:
		return "Нужна база %d уровня" % (ranks[item] + 1)
	return ""


## Новый уровень базы или ступень исследования. Происходит у всех сразу.
@rpc("authority", "call_local", "reliable")
func set_rank(item: String, value: int) -> void:
	if item == "level":
		level = clampi(value, 1, MAX_LEVEL)
		if value > 1:
			_celebrate()
	else:
		ranks[item] = value
	_apply()


func describe() -> Array:
	return [level, ranks, bridge.driver]


func restore(data: Array) -> void:
	level = data[0]
	for item: String in data[1]:
		ranks[item] = data[1][item]
	_apply()
	bridge.set_driver(data[2])


func reset() -> void:
	set_rank.rpc("level", 1)
	for item: String in ranks:
		set_rank.rpc(item, 0)
	bridge.reset()
	_money = 0.0
	_cannon_time = CANNON_INTERVAL


## Приводит здоровье, размеры, турели и усиления в соответствие с уровнями.
func _apply() -> void:
	var health: Health = _core.health
	# Прокачка не чинит: побитая база остаётся побитой на столько же процентов.
	var share: float = float(health.current) / maxi(health.maximum, 1)
	health.maximum = get_health()
	if health.is_alive() and Network.is_host():
		health.current = clampi(roundi(health.maximum * share), 1, health.maximum)
	var factor: float = get_scale_factor()
	_core.radius = RADIUS[level - 1] * factor
	if _solid_level != level:
		_solid_level = level
		var guest: Vector3 = _find_guest()
		_build_solids(factor)
		if guest.is_finite():
			Player.find_local(get_tree()).teleport(to_global(bridge.get_place() * guest) + Vector3.UP * 0.1)
		else:
			_push_heroes()
		_cabin = bridge.get_place() if bridge.is_open() else Transform3D()
		if is_inside_tree() and _core.is_inside_tree():
			get_tree().call_group("navigation_area", "rebuild")
	_core.guard.fit(_core.radius, TOP[level - 1] * factor)
	bridge.fit()
	_show_nests()
	refresh_boosts()
	for turret: Turret in get_tree().get_nodes_in_group("turrets"):
		if turret.team == _core.team:
			turret.refresh_health()
	_place_guns()
	var fort: Node = _core.get_node_or_null("Visual")
	if fort and fort.has_method("show_level"):
		fort.call("show_level", level)
	health.changed.emit(health.current, health.maximum)
	changed.emit()


## Что дают башням исследования и командир на мостике.
func refresh_boosts() -> void:
	var boosts: Dictionary = {"base_level": float(level)}
	for id: String in ["damage", "fire", "reach", "armor"]:
		boosts[id] = 1.0 + RESEARCH[id][3] * ranks[id]
	if bridge.driver != 0:
		boosts.fire *= BaseBridge.COMMAND_FIRE
	Turret.boosts[_core.team] = boosts


## Гнёзда, открытые на этом уровне, в мировых координатах.
func get_mounts() -> Array[Vector3]:
	var places: Array[Vector3] = []
	for mount: Array in MOUNTS:
		if level >= int(mount[1]):
			places.append(to_global(mount[0] * get_scale_factor()))
	return places


## Гнездо рядом с точкой. INF — рядом его нет.
func find_mount(point: Vector3) -> Vector3:
	for place: Vector3 in get_mounts():
		if place.distance_to(point) < 0.6:
			return place
	return Vector3.INF


## Место героя внутри рубки до прокачки. INF — его там не было.
func _find_guest() -> Vector3:
	var hero: Player = Player.find_local(get_tree()) if is_inside_tree() else null
	if hero == null or _cabin == Transform3D() or not bridge.is_open():
		return Vector3.INF
	var own: Vector3 = _cabin.affine_inverse() * to_local(hero.global_position)
	return own if own.y > -0.3 and own.y < 2.4 and Vector2(own.x, own.z).length() < 4.3 else Vector3.INF


## Где на стенах стоят гнёзда, относительно базы.
func get_nest_places() -> Array[Transform3D]:
	var places: Array[Transform3D] = []
	var factor: float = get_scale_factor()
	for mount: Array in MOUNTS:
		if level >= int(mount[1]):
			var place: Vector3 = mount[0] * factor
			places.append(Transform3D(Basis(Vector3.UP, atan2(-place.x, -place.z)) * Basis.from_scale(Vector3.ONE * factor), place))
	return places


func _show_nests() -> void:
	if Network.mode == Network.Mode.SERVER:
		return
	for i in range(_nests.size(), get_mounts().size()):
		var model: Node3D = BaseBridge.MODEL.instantiate()
		var nest := MeshInstance3D.new()
		nest.mesh = (model.find_child("Nest") as MeshInstance3D).mesh
		model.free()
		nest.position = MOUNTS[i][0] * get_scale_factor()
		nest.scale = Vector3.ONE * get_scale_factor()
		nest.rotation.y = atan2(-nest.position.x, -nest.position.z)
		add_child(nest)
		_nests.append(nest)
	while _nests.size() > get_mounts().size():
		_nests.pop_back().queue_free()


## Складывает столкновение из цилиндров и пилонов.
func _build_solids(factor: float) -> void:
	for old: Node in _solids:
		old.queue_free()
	_solids.clear()
	var first: CollisionShape3D = _core.get_node("Shape")
	if Network.mode != Network.Mode.SERVER:
		# Герой и пули встречают саму модель, враги обходят простые цилиндры.
		first.position = Vector3.ZERO
		first.shape = ExactShapes.get_fort(self)
		if _coarse == null:
			_coarse = StaticBody3D.new()
			_coarse.name = "Coarse"
			_coarse.collision_layer = ExactShapes.COARSE_LAYER
			_coarse.collision_mask = 0
			_core.add_child(_coarse)
		first = _add_solid()
	var parts: Array = SOLIDS[level - 1]
	for i in parts.size():
		var form := CylinderShape3D.new()
		form.radius = parts[i][0] * factor
		form.height = (parts[i][2] - parts[i][1]) * factor
		var solid: CollisionShape3D = first if i == 0 else _add_solid()
		solid.shape = form
		solid.position = Vector3.UP * (parts[i][1] + parts[i][2]) * 0.5 * factor
	if _coarse == null:
		_open_cabin()
	for i in 4 if level >= 3 else 0:
		var solid: CollisionShape3D = _add_solid()
		var form := BoxShape3D.new()
		form.size = Vector3(PYLON_SIZE, PYLON.y, PYLON_SIZE) * factor
		solid.shape = form
		solid.rotation.y = PI / 4.0
		solid.position = Vector3(PYLON.x * (1 if i % 2 else -1), PYLON.y * 0.5, PYLON.z * (1 if i > 1 else -1)) * factor


## На сервере моделей нет, а роботы там решают, видят ли героя. Поэтому вместо
## сплошного цилиндра рубки ставим пол, крышу, столб и подоконники.
func _open_cabin() -> void:
	if not bridge.is_open():
		return
	var place: Transform3D = bridge.get_place()
	for solid: CollisionShape3D in _solids + [_core.get_node("Shape") as CollisionShape3D]:
		if solid.shape is CylinderShape3D and absf(solid.shape.radius - 4.2 * get_scale_factor()) < 0.01:
			solid.disabled = true
	for row: Array in [[4.15, -0.4, 0.02], [4.7, 2.3, 2.7], [1.35, 0.0, 2.3]]:
		var solid: CollisionShape3D = _add_solid()
		var form := CylinderShape3D.new()
		form.radius = row[0] * place.basis.x.x
		form.height = (row[2] - row[1]) * place.basis.x.x
		solid.shape = form
		solid.position = place * Vector3(0, (row[1] + row[2]) * 0.5, 0)
	for i in 16:
		var solid: CollisionShape3D = _add_solid()
		var form := BoxShape3D.new()
		form.size = Vector3(1.7, 0.78, 0.7) * place.basis.x.x
		solid.shape = form
		var turn := Basis(Vector3.UP, TAU * i / 16.0)
		solid.basis = turn
		solid.position = place * (turn * Vector3(0, 0.39, 3.95))


func _add_solid() -> CollisionShape3D:
	var solid := CollisionShape3D.new()
	(_coarse if _coarse else _core as Node3D).add_child(solid)
	_solids.append(solid)
	return solid


## Базе стало тесно: своего героя мягко выставляем за новую стену.
func _push_heroes() -> void:
	var hero: Player = Player.find_local(get_tree())
	if hero == null:
		return
	var way: Vector3 = (hero.global_position - global_position) * Vector3(1, 0, 1)
	if way.length() < _core.radius + 0.6 and hero.global_position.y < HEIGHT[level - 1]:
		if way.length() < 0.1:
			way = Vector3.BACK
		hero.teleport(global_position + way.normalized() * (_core.radius + 1.0) + Vector3.UP * maxf(hero.global_position.y - global_position.y, 0.05))


## Свои турели крепости: пулемёты на пилонах, лазеры и ракеты на короне.
func _place_guns() -> void:
	var wished: Array = []
	if level >= 3:
		for point: Vector3 in GUN_POINTS:
			wished.append([Turret.Kind.GUN, point, level - 2])
	if level >= 4:
		for i in CROWN_POINTS.size():
			wished.append([Turret.Kind.ROCKET if i < 2 else Turret.Kind.LASER, CROWN_POINTS[i], level - 3])
	while _guns.size() > wished.size():
		var extra: Turret = _guns.pop_back()
		extra.queue_free()
	for i in wished.size():
		if i == _guns.size():
			var turret: Turret = load(TowerPad.TURRET).instantiate()
			turret.name = "Gun%d" % i
			turret.kind = wished[i][0]
			turret.team = _core.team
			turret.is_fixed = true
			turret.position = wished[i][1] * get_scale_factor()
			turret.scale = Vector3.ONE * get_scale_factor()
			add_child(turret)
			_guns.append(turret)
		while _guns[i].level < wished[i][2]:
			_guns[i].upgrade()


func _physics_process(delta: float) -> void:
	if not Network.is_host() or waves == null or not waves.is_fighting():
		return
	_money += get_income() * delta
	if _money >= 1.0:
		var whole: int = floori(_money)
		_money -= whole
		waves.refund(whole, _core.team)
	_repair += delta
	if ranks.armor > 0 and _repair >= 5.0:
		_repair = 0.0
		for turret: Turret in get_tree().get_nodes_in_group("turrets"):
			if turret.team == _core.team and turret.health.is_alive() and turret.health.current < turret.health.maximum:
				turret.health.current = mini(turret.health.current + ceili(turret.health.maximum * 0.02 * ranks.armor), turret.health.maximum)
	# Когда командир на мостике, главным орудием целится он.
	if level < MAX_LEVEL or not _core.health.is_alive() or bridge.driver != 0:
		return
	_cannon_time -= delta
	if _cannon_time <= 0.0:
		var point: Vector3 = _find_crowd()
		_cannon_time = CANNON_INTERVAL if point.is_finite() else 1.0
		if point.is_finite():
			_fire_cannon.rpc(point)


## Где врагов больше всего. INF — стрелять не в кого.
func _find_crowd() -> Vector3:
	var foes: Array[Robot] = []
	for robot: Robot in get_tree().get_nodes_in_group("enemies"):
		if robot.team != _core.team and robot.health.is_alive() and robot.global_position.distance_to(global_position) < CANNON_RANGE:
			foes.append(robot)
	var best := Vector3.INF
	var most: int = 0
	for robot: Robot in foes:
		var weight: int = 0
		for other: Robot in foes:
			if other.global_position.distance_to(robot.global_position) < CANNON_RADIUS:
				weight += 1 if other.is_head_deadly else 4
		if weight > most:
			most = weight
			best = robot.global_position + robot.velocity * CANNON_CHARGE
	return best


## Выстрел по приказу с мостика. Зовут сразу у всех.
func shoot_cannon(point: Vector3) -> void:
	_cannon_time = CANNON_INTERVAL
	_fire_cannon(point)


## Главное орудие: шар на вершине копит заряд, потом луч и взрыв.
@rpc("authority", "call_local", "reliable")
func _fire_cannon(point: Vector3) -> void:
	_play(preload("res://assets/audio/orbital_charge.wav"), -2.0)
	if Network.mode != Network.Mode.SERVER:
		_core.get_node("Visual").call("charge", CANNON_CHARGE)
	await get_tree().create_timer(CANNON_CHARGE, false).timeout
	if not is_inside_tree() or level < MAX_LEVEL:
		return
	if Network.mode != Network.Mode.SERVER:
		var from: Vector3 = global_position + CRYSTAL * get_scale_factor()
		var beam: LaserBeam = RAY.instantiate()
		beam.fade_time = 0.5
		add_child(beam)
		beam.set_look(Turret.RAIL_BEAM, 11.0)
		beam.show_between(from, point)
		Blast.burst(self, point, 2.3, Blast.Look.PLASMA)
		_play(preload("res://assets/audio/base_cannon.wav"), 2.0)
	if not Network.is_host():
		return
	for robot: Robot in get_tree().get_nodes_in_group("enemies"):
		if robot.team != _core.team and robot.health.is_alive() and robot.global_position.distance_to(point) < CANNON_RADIUS:
			robot.knock_back(point)
			robot.take_damage(roundi(CANNON_DAMAGE * float(Turret.boosts[_core.team].get("damage", 1.0))))
	Team.hurt_others(get_tree(), point, CANNON_RADIUS, _core.team, 3, CANNON_DAMAGE, 0)


func _celebrate() -> void:
	if Network.mode == Network.Mode.SERVER:
		return
	_play(preload("res://assets/audio/base_upgrade.wav"), 0.0)
	CameraShake.add(get_viewport().get_camera_3d(), global_position, 0.7)
	if Team.get_local(get_tree()) == _core.team:
		get_tree().call_group("player_ui", "show_big", "База: уровень %d" % level)


func play_sound(stream: AudioStream, volume: float) -> void:
	_play(stream, volume)


func _play(stream: AudioStream, volume: float) -> void:
	_sound.stream = stream
	_sound.volume_db = volume
	_sound.play()
