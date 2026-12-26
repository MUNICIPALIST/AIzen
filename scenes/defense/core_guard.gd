class_name CoreGuard
extends Node3D
## Защита реактора: энергощит, стражи и отталкивающая волна.
## Покупают в магазине (B), одна на всю команду. Решает сервер, у игроков —
## картинка и числа для экрана.

## Изменилась ступень защиты или запас щита.
signal changed

const PRICES: Dictionary[String, Array] = {
	"shield": [150, 220, 320],
	"guards": [180, 250, 350],
	"wave": [160, 260],
}
const TITLES: Dictionary[String, String] = {
	"shield": "Щит реактора", "guards": "Стражи", "wave": "Импульс реактора",
}
const HINTS: Dictionary[String, String] = {
	"shield": "Купол над базой держит заряды и удары: 80, 160, 280 урона. Через 6 секунд тишины заряжается сам.",
	"guards": "Шары летают вокруг базы и сами стреляют по врагам до 22 м. Каждая ступень: ещё один страж, и все сильнее.",
	"wave": "Когда враги подошли вплотную, база бьёт волной: ранит, отбрасывает и замедляет.",
}
const SHIELD_POWER: Array[int] = [0, 80, 160, 280]
const SHIELD_RADIUS: float = 8.0
const SHIELD_WAIT: float = 6.0
## За сколько секунд пустой щит заряжается полностью.
const SHIELD_FILL_TIME: float = 14.0
const GUARD_DAMAGE: Array[int] = [0, 3, 5, 8]
const GUARD_RANGE: float = 22.0
const GUARD_INTERVAL: float = 0.55
const PULSE_DAMAGE: Array[int] = [0, 12, 26]
const PULSE_COOLDOWN: Array[float] = [0.0, 12.0, 8.0]
const PULSE_RADIUS: float = 10.0
## Волна ждёт, пока кто-то подойдёт так близко к краю базы.
const PULSE_TRIGGER: float = 2.5
const ORBIT: float = 5.2
const ORBIT_HEIGHT: float = 5.5
const WAVE: PackedScene = preload("res://scenes/player/ability_wave.tscn")

var levels: Dictionary[String, int] = {"shield": 0, "guards": 0, "wave": 0}
var dome: EnergyDome

## Дальше от середины, чем стены базы: база растёт, и защита вместе с ней.
var _orbit: float = ORBIT
var _core: Structure
var _orbs: Array[Node3D] = []
var _quiet_time: float = 0.0
var _charge: float = 0.0
var _guard_time: float = 0.0
var _pulse_time: float = 0.0
var _sent_power: int = 0
var _send_time: float = 0.0


func _ready() -> void:
	name = "Guard"
	_core = get_parent()
	dome = EnergyDome.new()
	dome.name = "Dome"
	dome.radius = SHIELD_RADIUS
	dome.team = _core.team
	dome.color = Color(1.0, 0.45, 0.2) if _core.team == Team.RED else Team.COLORS[_core.team]
	# Единица, а не ноль: ноль значит «держит всё», а щита ещё нет.
	dome.max_power = 1
	add_child(dome)


## База стала шире или выше: купол и стражи раздвигаются.
func fit(radius: float, top: float) -> void:
	_orbit = maxf(ORBIT, radius + 1.8)
	dome.cover(maxf(SHIELD_RADIUS, radius + 4.0), top)


static func get_price(item: String, owned: int) -> int:
	return PRICES[item][owned] if owned < PRICES[item].size() else -1


## Щит принимает удар на себя. Возвращает урон, который дошёл до базы.
func absorb(amount: int) -> int:
	return dome.absorb(amount) if dome.is_up() else amount


func get_shield_text() -> String:
	return "     Щит: %d" % dome.power if levels.shield > 0 else ""


## Новая ступень. У всех сразу.
@rpc("authority", "call_local", "reliable")
func set_level(item: String, level: int) -> void:
	levels[item] = level
	match item:
		"shield":
			dome.max_power = maxi(SHIELD_POWER[level], 1)
			dome.power = SHIELD_POWER[level]
		"guards":
			_show_orbs(level)
	changed.emit()


## Для новичка: ступени и запас щита.
func describe() -> Array:
	return [levels, dome.power]


func restore(data: Array) -> void:
	for item: String in data[0]:
		set_level(item, data[0][item])
	dome.power = data[1]
	changed.emit()


func reset() -> void:
	for item: String in levels:
		set_level.rpc(item, 0)


func _process(_delta: float) -> void:
	var time: float = Time.get_ticks_msec() * 0.001
	for i in _orbs.size():
		var angle: float = time * 0.8 + TAU * i / _orbs.size()
		_orbs[i].position = Vector3(cos(angle) * _orbit, ORBIT_HEIGHT + sin(time * 1.6 + i * 2.0) * 0.4, sin(angle) * _orbit)
		_orbs[i].rotation.y = -angle


func _physics_process(delta: float) -> void:
	if not Network.is_host():
		return
	_charge_shield(delta)
	if not _core.health.is_alive():
		return
	_guard_time -= delta
	if levels.guards > 0 and _guard_time <= 0.0:
		_guard_time = GUARD_INTERVAL
		_shoot_guards()
	_pulse_time -= delta
	if levels.wave > 0 and _pulse_time <= 0.0 and _find_foes(_core.radius + PULSE_TRIGGER).size() > 0:
		_pulse_time = PULSE_COOLDOWN[levels.wave]
		_strike_pulse.rpc()


func _charge_shield(delta: float) -> void:
	_quiet_time += delta
	if dome.power < _sent_power:
		_quiet_time = 0.0
	if levels.shield > 0 and _quiet_time > SHIELD_WAIT and dome.power < dome.max_power:
		_charge += dome.max_power / SHIELD_FILL_TIME * delta
		dome.power += floori(_charge)
		_charge -= floori(_charge)
	_send_time -= delta
	if dome.power != _sent_power and _send_time <= 0.0:
		_send_time = 0.15
		_sent_power = dome.power
		changed.emit()
		if Network.is_online():
			_set_power.rpc(dome.power)


@rpc("authority", "call_remote", "reliable")
func _set_power(power: int) -> void:
	dome.power = power
	changed.emit()


## Живые враги не дальше radius от середины базы, ближние первыми.
func _find_foes(radius: float) -> Array[Robot]:
	var foes: Array[Robot] = []
	for robot: Robot in get_tree().get_nodes_in_group("enemies"):
		if robot.team != _core.team and robot.health.is_alive() and _get_flat_distance(robot) < radius:
			foes.append(robot)
	foes.sort_custom(func(a: Robot, b: Robot) -> bool: return _get_flat_distance(a) < _get_flat_distance(b))
	return foes


func _get_flat_distance(robot: Robot) -> float:
	return Vector2(robot.global_position.x, robot.global_position.z).distance_to(Vector2(global_position.x, global_position.z))


func _shoot_guards() -> void:
	var points: PackedVector3Array = []
	var from: Vector3 = global_position + Vector3.UP * (ORBIT_HEIGHT + 1.0)
	for robot: Robot in _find_foes(GUARD_RANGE):
		if points.size() == levels.guards:
			break
		var wall := PhysicsRayQueryParameters3D.create(from, robot.get_aim_point(), 1, [_core.get_rid()])
		if get_world_3d().direct_space_state.intersect_ray(wall):
			continue
		points.append(robot.get_aim_point())
		robot.take_damage(GUARD_DAMAGE[levels.guards])
	if points:
		_show_shots.rpc(points)


@rpc("authority", "call_local", "unreliable")
func _show_shots(points: PackedVector3Array) -> void:
	for i in mini(points.size(), _orbs.size()):
		Lightning.strike(self, _orbs[i].global_position, points[i], dome.color)


@rpc("authority", "call_local", "reliable")
func _strike_pulse() -> void:
	if Network.mode != Network.Mode.SERVER:
		var wave: AbilityWave = WAVE.instantiate()
		add_child(wave)
		wave.play(global_position, dome.color, PULSE_RADIUS)
		CameraShake.add(get_viewport().get_camera_3d(), global_position, 0.5)
	for robot: Robot in _find_foes(PULSE_RADIUS + _core.radius - 3.4):
		robot.chill(0.4, 3.0)
		if Network.is_host():
			robot.knock_back(global_position)
			robot.take_damage(PULSE_DAMAGE[levels.wave])


func _show_orbs(count: int) -> void:
	for orb: Node3D in _orbs:
		orb.queue_free()
	_orbs.clear()
	if Network.mode == Network.Mode.SERVER:
		return
	for i in count:
		var orb: Node3D = create_orb(dome.color)
		add_child(orb)
		_orbs.append(orb)


## Страж: светящийся шар в кольце. Его же показывает магазин.
static func create_orb(color: Color) -> Node3D:
	var orb := Node3D.new()
	var light := StandardMaterial3D.new()
	light.emission_enabled = true
	light.emission = color
	light.emission_energy_multiplier = 3.0
	light.albedo_color = color
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color(0.75, 0.8, 0.86)
	metal.metallic = 0.8
	metal.roughness = 0.35
	var ball := SphereMesh.new()
	ball.radius = 0.24
	ball.height = 0.48
	var ring := TorusMesh.new()
	ring.inner_radius = 0.33
	ring.outer_radius = 0.45
	ring.rings = 32
	for part: Array in [[ball, light, Vector3.ZERO], [ring, metal, Vector3.ZERO], [ring, metal, Vector3(PI * 0.5, 0.0, 0.0)]]:
		var mesh := MeshInstance3D.new()
		mesh.mesh = part[0]
		mesh.material_override = part[1]
		mesh.rotation = part[2]
		mesh.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		orb.add_child(mesh)
	orb.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	return orb
