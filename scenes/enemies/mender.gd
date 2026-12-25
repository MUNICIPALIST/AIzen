class_name Mender
extends Monster
## Ремонтник: лечит соседей зелёным лучом, а погибших собирает заново.
## Пока он сваривает, рядом с ним видно место, где встанет враг: успей помешать.
## Баллоны на спине взрываются от одного попадания.

const HEAL_RANGE: float = 15.0
const HEAL_STEP: float = 0.5
## Доля здоровья за один шаг лечения.
const HEAL_SHARE: float = 0.05
const BUILD_RANGE: float = 16.0
const BUILD_TIME: float = 2.8
const BUILD_WAIT: float = 11.0
## Сколько секунд обломки ещё можно собрать.
const MEMORY: float = 9.0
const COLOR := Color(0.25, 1.0, 0.4, 0.75)
## Кого собрать нельзя: слишком сильные и те, кто взорвался.
const NOT_REPAIRED: Array[String] = ["boss", "arachna", "dread", "ravager", "mender", "bomber", "siege"]

var _heal_step: float = 0.0
var _build_wait: float = 4.0
var _build_time: float = 0.0
var _build_point: Vector3
var _build_kind: String = ""
var _build_health: int = 0
## Кто недавно погиб рядом: вид, место, когда.
var _fallen: Array[Dictionary] = []
var _beam: EnergyBeam
var _patient: Robot
var _sparks: float = 0.0


func _ready() -> void:
	add_to_group("menders")
	super()
	if Network.mode != Network.Mode.SERVER:
		_beam = EnergyBeam.create(self, COLOR, 0.055)


## Робот погиб: об этом сообщают всем ремонтникам.
func remember(robot: Robot) -> void:
	if robot == self or robot.team != team or not Network.is_host() or Network.is_bases:
		return
	var kind: String = robot.scene_file_path.get_file().get_basename()
	if kind not in NOT_REPAIRED and not robot.is_rebuilt:
		_fallen.append({"kind": kind, "point": robot.global_position, "time": MEMORY})


func _physics_process(delta: float) -> void:
	super(delta)
	if state == State.DEAD:
		return
	_build_time -= delta
	_heal_step -= delta
	if _heal_step <= 0.0:
		_heal_step = HEAL_STEP
		_patient = _find_patient()
		if Network.is_host() and _patient and _build_time <= 0.0:
			_patient.health.restore_part(maxi(ceili(_patient.health.maximum * HEAL_SHARE), 1))
	if _beam:
		_show_beam(delta)


func _find_patient() -> Robot:
	var best: Robot = null
	var worst: float = 0.999
	for other: Robot in get_tree().get_nodes_in_group("enemies"):
		if other == self or other.team != team or other is Boss or not other.health.is_alive() or other.global_position.distance_to(global_position) > HEAL_RANGE:
			continue
		var share: float = float(other.health.current) / other.health.maximum
		if share < worst:
			worst = share
			best = other
	return best


func _show_beam(delta: float) -> void:
	var from: Vector3 = _muzzle.global_position
	if _build_time > 0.0:
		_beam.stretch(from, _build_point + Vector3.UP * 0.5, 1.4)
		_sparks -= delta
		if _sparks <= 0.0:
			_sparks = 0.16
			Impact.burst(get_tree(), _build_point + Vector3(randf_range(-0.5, 0.5), randf_range(0.2, 1.2), randf_range(-0.5, 0.5)), Vector3.UP)
	elif is_instance_valid(_patient) and _patient.health.is_alive():
		_beam.stretch(from, _patient.get_aim_point())
	else:
		_beam.hide()


func _think(delta: float) -> void:
	_build_wait -= delta
	for i in range(_fallen.size() - 1, -1, -1):
		_fallen[i].time -= delta
		if _fallen[i].time <= 0.0:
			_fallen.remove_at(i)
	if not _build_kind.is_empty():
		_move(Vector3.ZERO, delta)
		_turn_to(_build_point - global_position, delta)
		if health.current <= _build_health - ceili(health.maximum * 0.2):
			# Хорошо попали: сварка сорвалась.
			_stop_build.rpc()
		elif _build_time <= 0.0:
			_finish_build()
		return
	super(delta)
	if _build_wait <= 0.0 and is_on_floor():
		for wreck in _fallen:
			if wreck.point.distance_to(global_position) < BUILD_RANGE:
				_fallen.erase(wreck)
				_build_kind = wreck.kind
				_build_health = health.current
				_start_build.rpc(wreck.point * Vector3(1, 0, 1) + Vector3.UP * global_position.y if wreck.point.y > global_position.y + 2.0 else wreck.point)
				break


func _finish_build() -> void:
	var waves: DefenseWaves = get_tree().get_first_node_in_group("wave_manager") as DefenseWaves
	if waves and get_tree().get_nodes_in_group("enemies").size() < 70:
		var point: Vector3 = NavigationServer3D.map_get_closest_point(_agent.get_navigation_map(), _build_point)
		var robot: Robot = waves.send_extra(_build_kind, point)
		robot.is_rebuilt = true
		# Собран на скорую руку: здоровья половина, награды почти нет.
		robot.bounty = 0
		robot.health.maximum = maxi(robot.health.maximum / 2, 1)
		robot.health.restore()
	_stop_build.rpc()


@rpc("authority", "call_local", "reliable")
func _start_build(point: Vector3) -> void:
	_build_point = point
	_build_time = BUILD_TIME
	_player.play("Build", 0.15)
	_charge_sound.play()
	DangerZone.show_at(get_parent(), point, 1.2, BUILD_TIME)


@rpc("authority", "call_local", "reliable")
func _stop_build() -> void:
	_build_time = 0.0
	_build_kind = ""
	_build_wait = BUILD_WAIT / Difficulty.get_value("rate")
	_player.play("Idle", 0.2)


func _animate(is_warning: bool) -> void:
	if _build_time > 0.0:
		return
	super(is_warning)
