class_name Mission
extends Node3D
## Задание в здании во время волны. Три вида: запустить пульт, перебить засаду
## или вынести груз на базу. Когда герой входит в здание, срабатывает тревога
## и внутри появляются враги. Они охотятся на героев, а волна их не ждёт.
## Решает всё сервер, остальные только показывают (см. _sync).

enum Kind { LAUNCH, CLEAR, CARGO }
enum State {
	WAIT, ## Внутри ещё никого не было.
	FIGHT, ## Засада сработала.
	CARRY, ## Груз кто-то несёт.
	DONE,
	FAILED,
}

## Что делать в каждом здании: вид, надпись на экране, что даёт и как это назвать.
const SITES: Dictionary[String, Dictionary] = {
	"Power": {"kind": Kind.LAUNCH, "text": "Запусти электростанцию", "bonus": "power", "gift": "башни стреляют на 50% быстрее"},
	"Command": {"kind": Kind.LAUNCH, "text": "Включи наведение в штабе", "bonus": "strikes", "gift": "удары с орбиты по врагам"},
	"Barracks": {"kind": Kind.CLEAR, "text": "Отбей казарму", "bonus": "repair", "gift": "база и башни починены"},
	"Warehouse": {"kind": Kind.CLEAR, "text": "Отбей склад оружия", "bonus": "ammo", "gift": "урон героев на 50% больше"},
	"Hangar": {"kind": Kind.CARGO, "text": "Вынеси груз из ангара", "bonus": "credits", "gift": "двойная награда"},
	"Lab": {"kind": Kind.CARGO, "text": "Спаси данные из лаборатории", "bonus": "skill", "gift": "очко прокачки"},
}
const MODEL: PackedScene = preload("res://assets/models/shared/mission_kit.glb")
const RING: Shader = preload("res://scenes/defense/mission_ring.gdshader")
const ALARM: AudioStream = preload("res://assets/audio/alarm.wav")
const DONE_SOUND: AudioStream = preload("res://assets/audio/tower_upgrade.wav")

const COLOR := Color(0.35, 0.9, 1.0)
const DANGER := Color(1.0, 0.35, 0.2)
const GOOD := Color(0.4, 1.0, 0.55)
## Сколько секунд ждёт задание и сколько даётся после начала засады.
const WAIT_TIME: float = 100.0
const FIGHT_TIME: float = 90.0
const LAUNCH_TIME: float = 12.0
const RADIUS: float = 3.0
const PICK_RADIUS: float = 1.8
## На каком расстоянии от базы груз считается доставленным.
const HOME_RADIUS: float = 10.0
## С грузом герой идёт медленнее.
const LOAD_FACTOR: float = 0.8
const ENEMY_GAP: float = 0.35

var building: Building
var kind: Kind
var state: State = State.WAIT
## Секунды до провала и готовность от 0 до 1.
var time_left: float = WAIT_TIME
var progress: float = 0.0
## Номер игрока, который несёт груз.
var carrier: int = 0
var reward: int = 0

var _waves: DefenseWaves
var _guards: Array[Robot] = []
## Сколько отрядов засады уже вышло и сколько врагов в них.
var _squads: int = 0
var _sent: int = 0
var _coming: int = 0
var _sync_time: float = 0.0
var _pick_wait: float = 0.0
var _model: Node3D
var _glow: StandardMaterial3D
var _ring: MeshInstance3D
var _siren: AudioStreamPlayer3D
## Какое состояние уже показали на экране.
var _shown: State = State.WAIT


static func launch(waves: DefenseWaves, id: int, site: String, point: Vector3, value: int) -> Mission:
	var mission := Mission.new()
	# По имени игроки понимают, о каком задании говорит сервер.
	mission.name = "Mission%d" % id
	mission.building = waves.get_parent().get_node("Buildings/" + site)
	mission.kind = SITES[site].kind
	mission.reward = value
	mission._waves = waves
	mission.position = point
	waves.add_child(mission)
	return mission


func _ready() -> void:
	add_to_group("missions")
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	if Network.mode == Network.Mode.SERVER:
		return
	_glow = StandardMaterial3D.new()
	_glow.albedo_color = Color.BLACK
	_glow.emission_enabled = true
	_glow.emission_energy_multiplier = 1.1
	if kind != Kind.CLEAR:
		_add_model("Console" if kind == Kind.LAUNCH else "Cargo")
		_add_ring()
	_siren = AudioStreamPlayer3D.new()
	_siren.stream = ALARM
	_siren.bus = &"SFX"
	_siren.unit_size = 14.0
	_siren.max_distance = 70.0
	add_child(_siren)
	_paint(COLOR)
	get_tree().call_group("hud", "show_big", get_site().text)
	get_tree().call_group("battle_sound", "say", get_site().text)


func _exit_tree() -> void:
	if is_instance_valid(building):
		building.set_alarm(false)


func get_site() -> Dictionary:
	return SITES[building.name]


## Всё, что нужно вошедшему посреди задания: см. launch.
func describe() -> Array:
	return [name.trim_prefix("Mission").to_int(), String(building.name), global_position, reward]


func is_active() -> bool:
	return state < State.DONE


## Куда вести игрока: к пульту, к грузу или с грузом на базу.
func get_goal_point() -> Vector3:
	if state == State.CARRY and _is_mine():
		return _waves.core.global_position
	return global_position


## Что делать прямо сейчас, одной строкой.
func get_task() -> String:
	match state:
		State.WAIT:
			return get_site().text
		State.CARRY:
			return "Неси груз на базу" if _is_mine() else "Прикрой товарища с грузом"
		State.FIGHT:
			match kind:
				Kind.LAUNCH:
					return "Стой у пульта: %d%%" % roundi(progress * 100.0)
				Kind.CLEAR:
					return "Перебей засаду: %d%%" % roundi(progress * 100.0)
				Kind.CARGO:
					return "Забери груз"
	return ""


## Во сколько раз медленнее идёт этот герой: груз тяжёлый.
static func get_load_factor(hero: Player) -> float:
	for mission: Mission in hero.get_tree().get_nodes_in_group("missions"):
		if mission.state == State.CARRY and mission.carrier == hero.peer_id:
			return LOAD_FACTOR
	return 1.0


func _is_mine() -> bool:
	var hero: Player = Player.find_local(get_tree())
	return hero != null and hero.peer_id == carrier


func _find_carrier() -> Player:
	for hero: Player in get_tree().get_nodes_in_group("player"):
		if hero.peer_id == carrier and hero.health.is_alive():
			return hero
	return null


func _physics_process(delta: float) -> void:
	if not is_active():
		return
	time_left = maxf(time_left - delta, 0.0)
	if Network.is_host():
		_decide(delta)
	if state == State.CARRY:
		var hero: Player = _find_carrier()
		if hero:
			var back: Vector3 = hero.get_node("Visual").global_basis.z * 0.45
			global_position = hero.global_position + Vector3.UP * 0.75 + back
			rotation.y = atan2(back.x, back.z)
	if _ring:
		_ring.visible = state != State.CARRY
		_ring.scale = Vector3.ONE * (RADIUS if kind == Kind.LAUNCH else PICK_RADIUS) * (1.0 - 0.5 * progress)


# --- Решает сервер ---

func _decide(delta: float) -> void:
	if _waves.outcome != WaveManager.Outcome.NONE:
		_end(State.FAILED)
		return
	_pick_wait = maxf(_pick_wait - delta, 0.0)
	match state:
		State.WAIT:
			if _get_heroes_inside().size() > 0:
				time_left = FIGHT_TIME
				_set_state(State.FIGHT)
				_send_squad()
		State.FIGHT:
			match kind:
				Kind.LAUNCH:
					_run_console(delta)
				Kind.CLEAR:
					_count_guards()
				Kind.CARGO:
					_wait_for_pick()
		State.CARRY:
			_watch_carrier()
	if not is_active():
		return
	# Груз в руках не пропадает: его уже спасли, осталось донести.
	if time_left <= 0.0 and state != State.CARRY:
		_end(State.FAILED)
		return
	_sync_time -= delta
	if _sync_time <= 0.0:
		_sync_time = 0.25
		_send_state()


func _get_heroes_inside() -> Array[Player]:
	var result: Array[Player] = []
	for hero: Player in get_tree().get_nodes_in_group("player"):
		if hero.health.is_alive() and building.has_inside(hero.global_position):
			result.append(hero)
	return result


func _find_near(radius: float) -> Player:
	for hero: Player in get_tree().get_nodes_in_group("player"):
		if hero.health.is_alive() and hero.global_position.distance_to(global_position) < radius:
			return hero
	return null


func _run_console(delta: float) -> void:
	if _find_near(RADIUS):
		progress = minf(progress + delta / LAUNCH_TIME, 1.0)
	if progress >= 0.5 and _squads < 2:
		_send_squad()
	if progress >= 1.0:
		_end(State.DONE)


func _count_guards() -> void:
	var alive: int = _guards.filter(_is_alive).size() + _coming
	# Второй отряд выходит, когда от первого почти никого не осталось.
	if _squads < 2 and alive <= 1:
		_send_squad()
		return
	progress = clampf(float(_sent - alive) / maxi(_sent, 1) * (0.5 if _squads < 2 else 1.0), 0.0, 1.0)
	if alive == 0:
		_end(State.DONE)


func _wait_for_pick() -> void:
	var hero: Player = _find_near(PICK_RADIUS)
	if hero == null or _pick_wait > 0.0:
		return
	carrier = hero.peer_id
	_set_state(State.CARRY)
	if _squads < 2:
		_send_squad()


func _watch_carrier() -> void:
	var hero: Player = _find_carrier()
	if hero == null:
		# Погиб или вышел: груз остаётся на земле там, где упал.
		carrier = 0
		_pick_wait = 1.0
		time_left = maxf(time_left, 45.0)
		var map: RID = get_world_3d().navigation_map
		global_position = NavigationServer3D.map_get_closest_point(map, global_position + Vector3.DOWN * 0.7)
		_set_state(State.FIGHT)
		return
	progress = 0.0
	if hero.global_position.distance_to(_waves.core.global_position) < HOME_RADIUS:
		_end(State.DONE)


func _is_alive(robot: Variant) -> bool:
	return is_instance_valid(robot) and robot.health.is_alive()


## Враги выходят по одному, каждый со вспышкой, и не вплотную к герою.
func _send_squad() -> void:
	_squads += 1
	var kinds: Array[String] = _waves.pick_ambush(_squads)
	_sent += kinds.size()
	_coming += kinds.size()
	var tween: Tween = create_tween()
	for each: String in kinds:
		tween.tween_interval(ENEMY_GAP)
		tween.tween_callback(_send_guard.bind(each))


func _send_guard(each: String) -> void:
	_coming -= 1
	if not is_active():
		return
	var point: Vector3 = _pick_guard_point()
	_guards.append(_waves.send_ambusher(each, point))
	_flash.rpc(point)


func _pick_guard_point() -> Vector3:
	var best: Vector3 = global_position
	var best_gap: float = -1.0
	for i in 12:
		var point: Vector3 = find_floor(building, 9.0)
		var gap: float = INF
		for hero: Player in get_tree().get_nodes_in_group("player"):
			gap = minf(gap, hero.global_position.distance_to(point))
		if point.is_finite() and gap > best_gap:
			best = point
			best_gap = gap
		if best_gap > 7.0:
			break
	return best


## Случайное место на полу здания, куда можно дойти с улицы. INF — не нашли.
static func find_floor(house: Building, highest: float = 0.6) -> Vector3:
	var map: RID = house.get_world_3d().navigation_map
	var door: Vector3 = house.to_global(Vector3(0.0, 0.2, house.size.z * 0.5 + 6.0))
	for i in 24:
		var own := Vector3(randf_range(-0.42, 0.42) * house.size.x, randf_range(0.0, highest), randf_range(-0.42, 0.42) * house.size.z)
		var point: Vector3 = NavigationServer3D.map_get_closest_point(map, house.to_global(own))
		if not house.has_inside(point, -1.3) or point.y > highest:
			continue
		var path: PackedVector3Array = NavigationServer3D.map_get_path(map, door, point, true)
		if path.size() > 0 and path[-1].distance_to(point) < 0.6:
			return point
	return Vector3.INF


func _set_state(value: State) -> void:
	state = value
	_send_state()


func _send_state() -> void:
	if Network.is_online():
		_sync.rpc(state, time_left, progress, carrier, global_position)
	_show_state()


func _end(result: State) -> void:
	if not is_active():
		return
	# Кто из засады уцелел, идёт к базе вместе с остальными.
	for robot: Variant in _guards:
		if _is_alive(robot):
			robot.goal = _waves.core
	if result == State.DONE:
		_waves.take_mission(get_site().bonus, reward)
	_finish.rpc(result)


# --- Показываем у всех ---

@rpc("authority", "call_remote", "reliable")
func _sync(new_state: State, new_time: float, new_progress: float, new_carrier: int, point: Vector3) -> void:
	if not is_active():
		return
	state = new_state
	time_left = new_time
	progress = new_progress
	carrier = new_carrier
	if state != State.CARRY:
		global_position = point
	_show_state()


func _show_state() -> void:
	if state == _shown:
		return
	var was: State = _shown
	_shown = state
	if Network.mode == Network.Mode.SERVER:
		return
	if was == State.WAIT:
		building.set_alarm(true)
		_siren.play()
		_paint(DANGER)
		get_tree().call_group("hud", "show_big", "ЗАСАДА!")
		get_tree().call_group("battle_sound", "say", "Засада!", true)
	elif state == State.CARRY:
		_paint(COLOR)
		get_tree().call_group("hud", "show_news", "Груз взят: неси на базу", COLOR)
	elif state == State.FIGHT:
		_paint(DANGER)
		get_tree().call_group("hud", "show_news", "Груз потерян: подбери его", DANGER)


@rpc("authority", "call_local", "unreliable")
func _flash(point: Vector3) -> void:
	if Network.mode != Network.Mode.SERVER:
		Blast.burst(get_parent(), point + Vector3.UP * 0.8, 0.7, Blast.Look.PLASMA)


@rpc("authority", "call_local", "reliable")
func _finish(result: State) -> void:
	state = result
	building.set_alarm(false)
	if _ring:
		_ring.hide()
	if Network.mode != Network.Mode.SERVER and _waves.outcome == WaveManager.Outcome.NONE:
		if result == State.DONE:
			_siren.stream = DONE_SOUND
			_siren.play()
			_paint(GOOD)
			var value: int = reward * (2 if get_site().bonus == "credits" else 1)
			get_tree().call_group("hud", "show_big", "ЗАДАНИЕ ВЫПОЛНЕНО")
			get_tree().call_group("hud", "show_news", "+%d кредитов, %s" % [value, get_site().gift], GOOD)
			get_tree().call_group("progress", "finish_mission")
			get_tree().call_group("battle_sound", "say", "Задание выполнено", true)
		else:
			_paint(DANGER)
			get_tree().call_group("hud", "show_news", "Задание провалено", DANGER)
	await get_tree().create_timer(3.0, false).timeout
	queue_free()


func _add_model(id: String) -> void:
	_model = MODEL.instantiate()
	add_child(_model)
	for mesh: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false):
		if not mesh.name.begins_with(id):
			mesh.queue_free()
			continue
		for i in mesh.mesh.get_surface_count():
			var look: String = mesh.mesh.surface_get_material(i).resource_name
			mesh.set_surface_override_material(i, _glow if look == "glow" else MapDressing.make_worn(look, 0, Color.BLACK, 0.0))
	# Пульт стоит лицом ко входу.
	if kind == Kind.LAUNCH:
		rotation.y = building.global_rotation.y


func _add_ring() -> void:
	_ring = MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(2, 2)
	var look := ShaderMaterial.new()
	look.shader = RING
	plane.material = look
	_ring.mesh = plane
	_ring.position.y = 0.08
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ring)


func _paint(color: Color) -> void:
	_glow.emission = color
	if _ring:
		(_ring.mesh.surface_get_material(0) as ShaderMaterial).set_shader_parameter("color", color)
