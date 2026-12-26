class_name Flood
extends Node3D
## Сброс воды на карте «Плотина». Пульты стоят на гребне: герой нажимает E,
## воет сирена, и по каньону идёт волна. Врагов на дне она ранит, отбрасывает
## и замедляет. Кто стоит на уступе или летает, того не заденет.
## Решает сервер, саму воду каждый игрок рисует у себя.

const FLOW: Image = preload("res://scenes/canyon/flow.res")
const WAVE: Shader = preload("res://scenes/canyon/flood.gdshader")
const MASK: Texture2D = preload("res://assets/models/canyon/foam_noise.png")
const RIPPLES: Texture2D = preload("res://assets/models/snow_base/textures/snow_02_normal.jpg")
const SIREN: AudioStream = preload("res://assets/audio/alarm.wav")
const ROAR: AudioStream = preload("res://assets/audio/water_loop.wav")
const CONSOLES: Array[Vector3] = [Vector3(-33.0, 31.0, 44.6), Vector3(33.0, 31.0, 44.6)]
const REACH: float = 3.2
## Сколько секунд от сирены до воды, как быстро она бежит и сколько метров пройдёт.
const WARNING: float = 2.5
const SPEED: float = 21.0
const FAR: float = 170.0
## После сброса озеро снова набирается.
const REFILL: float = 80.0
## Урон: столько здоровья и ещё доля от полного. Великанам — только малая доля.
const DAMAGE: int = 14
const SHARE: float = 0.35
const GIANT_SHARE: float = 0.08
const GIANT_DAMAGE: int = 8
const CHILL: float = 0.45
const CHILL_TIME: float = 5.0
## Выше этого над дном вода не достаёт.
const DEPTH: float = 2.8

var _wait: float = 0.0
## Где сейчас край волны: метров от плотины. Меньше нуля — ещё звучит сирена.
var _front: float = INF
var _hit: Dictionary[int, bool] = {}
var _water: MeshInstance3D
var _material: ShaderMaterial
var _sound: AudioStreamPlayer3D
var _lamps: Array[StandardMaterial3D] = []


static func find(tree: SceneTree) -> Flood:
	return tree.get_first_node_in_group("flood")


static func _get_distance(point: Vector3) -> float:
	return FLOW.get_pixel(clampi(floori(point.x) + Canyon.HALF, 0, 255), clampi(floori(point.z) + Canyon.HALF, 0, 255)).r * 255.0


func _ready() -> void:
	add_to_group("flood")
	if Network.mode == Network.Mode.SERVER:
		return
	for place: Vector3 in CONSOLES:
		_add_console(place)
	_material = ShaderMaterial.new()
	_material.shader = WAVE
	_material.set_meta(Toaster.KEEP, true)
	_material.set_shader_parameter("flow", ImageTexture.create_from_image(FLOW))
	_material.set_shader_parameter("noise_texture", MASK)
	_material.set_shader_parameter("wave_normal", RIPPLES)
	var plane := PlaneMesh.new()
	plane.size = Vector2(256, 256)
	plane.subdivide_width = 170
	plane.subdivide_depth = 170
	plane.material = _material
	_water = MeshInstance3D.new()
	_water.mesh = plane
	_water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_water.custom_aabb = AABB(Vector3(-128, -2, -128), Vector3(256, 7, 256))
	_water.hide()
	add_child(_water)
	_sound = AudioStreamPlayer3D.new()
	_sound.stream = ROAR
	_sound.bus = &"SFX"
	_sound.unit_size = 26.0
	_sound.max_distance = 220.0
	add_child(_sound)
	var waves: DefenseWaves = get_tree().get_first_node_in_group("wave_manager")
	waves.wave_started.connect(func(number: int, _total: int) -> void:
		if number == 1:
			_say("ШЛЮЗ ГОТОВ: ПУЛЬТЫ НА ГРЕБНЕ ПЛОТИНЫ"))


## Можно ли герою нажать пульт. Ждать ли ещё, скажет get_wait.
func is_near(hero: Player, spare: float = 0.0) -> bool:
	return hero.health.is_alive() and not hero.vehicle and CONSOLES.any(func(place: Vector3) -> bool: return place.distance_to(hero.global_position) < REACH + spare)


func get_wait() -> int:
	return ceili(_wait)


func request() -> void:
	_ask.rpc_id(1)


@rpc("any_peer", "call_local", "reliable")
func _ask() -> void:
	if not Network.is_host() or _wait > 0.0:
		return
	var id: int = multiplayer.get_remote_sender_id() if Network.is_online() else 1
	for hero: Player in get_tree().get_nodes_in_group("player"):
		# Сервер видит героя чуть позади, поэтому даёт запас.
		if hero.peer_id == id and is_near(hero, 1.5):
			_open.rpc()
			return


@rpc("authority", "call_local", "reliable")
func _open() -> void:
	_wait = REFILL
	_front = -WARNING * SPEED
	_hit.clear()
	if Network.mode == Network.Mode.SERVER:
		return
	_say("СБРОС ВОДЫ! УЙДИ СО ДНА")
	for place: Vector3 in CONSOLES:
		var horn := AudioStreamPlayer3D.new()
		horn.stream = SIREN
		horn.bus = &"SFX"
		horn.unit_size = 34.0
		horn.max_distance = 260.0
		horn.position = place
		add_child(horn)
		horn.play()
		horn.finished.connect(horn.queue_free)


func _say(text: String) -> void:
	get_tree().call_group("player_ui", "show_big", tr(text))


func _physics_process(delta: float) -> void:
	if _wait > 0.0:
		_wait -= delta
		if _wait <= 0.0 and Network.mode != Network.Mode.SERVER:
			_say("ШЛЮЗ СНОВА ГОТОВ")
	if _front > FAR * 1.6:
		return
	_front += SPEED * delta
	if _front < 0.0:
		return
	if Network.is_host():
		_wash()
	_push_hero()


## Каждого врага волна бьёт один раз, когда до него доходит её край.
func _wash() -> void:
	for robot: Robot in get_tree().get_nodes_in_group("enemies"):
		if robot.is_flying or not robot.health.is_alive() or _hit.has(robot.get_instance_id()) or not _is_under(robot.global_position):
			continue
		_hit[robot.get_instance_id()] = true
		var is_giant: bool = robot is Boss or not robot.is_head_deadly
		robot.chill(CHILL, CHILL_TIME)
		robot.knock_back(robot.global_position - _get_course(robot.global_position) * 3.0)
		robot.take_damage(roundi(robot.health.maximum * GIANT_SHARE) + GIANT_DAMAGE if is_giant else DAMAGE + roundi(robot.health.maximum * SHARE))


func _is_under(point: Vector3) -> bool:
	var path: float = _get_distance(point)
	return point.y < DEPTH and path < _front and path > _front - 30.0 and path < FAR


## Куда здесь течёт вода: туда, где до плотины дальше.
func _get_course(point: Vector3) -> Vector3:
	var course := Vector3(_get_distance(point + Vector3(3, 0, 0)) - _get_distance(point - Vector3(3, 0, 0)), 0, _get_distance(point + Vector3(0, 0, 3)) - _get_distance(point - Vector3(0, 0, 3)))
	return course.normalized() if course.length() < 60.0 and course.length() > 0.1 else Vector3.FORWARD


## Своих вода не ранит, но сбивает с ног и несёт. Каждый двигает своего героя сам.
func _push_hero() -> void:
	if Network.mode == Network.Mode.SERVER:
		return
	var hero: Player = Player.find_local(get_tree())
	if hero == null or _hit.has(-1) or hero.vehicle or hero.is_inside or not hero.health.is_alive() or not _is_under(hero.global_position):
		return
	_hit[-1] = true
	hero.launch(_get_course(hero.global_position) * 13.0 + Vector3.UP * 5.5)
	CameraShake.add(get_viewport().get_camera_3d(), hero.global_position, 0.8)


func _process(_delta: float) -> void:
	if _water == null:
		return
	var is_running: bool = _front > -4.0 and _front < FAR * 1.6
	if _water.visible != is_running:
		_water.visible = is_running
		_sound.playing = is_running
	if is_running:
		_material.set_shader_parameter("front", _front)
		_material.set_shader_parameter("drain", clampf((_front - FAR) / (FAR * 0.55), 0.0, 1.0))
		_sound.volume_db = lerpf(4.0, -30.0, clampf((_front - FAR) / (FAR * 0.55), 0.0, 1.0))
		_sound.position = Vector3(0, 2, clampf(28.0 - _front, -70.0, 28.0))
	for lamp: StandardMaterial3D in _lamps:
		var color := Color(1.0, 0.25, 0.08) if _front < FAR else Color(1.0, 0.7, 0.2) if _wait > 0.0 else Color(0.35, 1.0, 0.55)
		lamp.emission = color
		lamp.emission_energy_multiplier = 4.0 if _wait > 0.0 or fmod(Time.get_ticks_msec() * 0.001, 1.2) < 0.8 else 0.6


## Пульт: тумба, наклонная панель, рычаг и лампа-маячок.
func _add_console(place: Vector3) -> void:
	var stand := Node3D.new()
	add_child(stand)
	stand.position = place
	stand.look_at(Vector3(0, place.y, -48))
	var metal: Material = MapDressing.make_worn("t_metal", 0)
	var paint: Material = MapDressing.make_worn("t_paint", 2)
	var lamp := StandardMaterial3D.new()
	lamp.albedo_color = Color(0.05, 0.05, 0.05)
	lamp.emission_enabled = true
	_lamps.append(lamp)
	for part: Array in [
		[Vector3(1.1, 0.9, 0.55), Vector3(0, 0.45, 0), 0.0, paint], [Vector3(1.25, 0.1, 0.7), Vector3(0, 0.05, 0), 0.0, metal],
		[Vector3(1.2, 0.08, 0.72), Vector3(0, 1.0, 0.04), 0.42, metal], [Vector3(0.5, 0.02, 0.32), Vector3(-0.25, 1.06, 0.03), 0.42, lamp],
		[Vector3(0.06, 0.42, 0.06), Vector3(0.36, 1.2, 0.02), -0.35, metal], [Vector3(0.2, 0.09, 0.09), Vector3(0.36, 1.4, -0.06), -0.35, lamp],
		[Vector3(0.07, 2.4, 0.07), Vector3(0.5, 1.2, 0.26), 0.0, metal], [Vector3(0.2, 0.26, 0.2), Vector3(0.5, 2.5, 0.26), 0.0, lamp],
	]:
		var piece := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = part[0]
		box.material = part[3]
		piece.mesh = box
		piece.position = part[1]
		piece.rotation.x = part[2]
		stand.add_child(piece)
	var body := StaticBody3D.new()
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var hull := BoxShape3D.new()
	hull.size = Vector3(1.2, 1.1, 0.65)
	shape.shape = hull
	shape.position.y = 0.55
	body.add_child(shape)
	stand.add_child(body)
