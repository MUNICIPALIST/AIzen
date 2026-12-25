class_name Arachna
extends Boss
## Арахна — босс-паук. Шесть ног шагают сами: каждая ступня стоит на земле,
## пока тело не уйдёт далеко, потом переступает.
## 1 — щит держат два кокона на брюхе, из них лезут пауки;
## 2 — импульс отключает башни, а по земле идёт волна;
## 3 — прыгает на героя и водит лазером.

const EMP_RANGE: float = 24.0
const EMP_TIME: float = 7.0
const JUMP_TIME: float = 1.25
const JUMP_RADIUS: float = 5.0
## Устройство ног в размерах модели: плечо, бедро и голень.
const HIP_X: float = 0.12
const HIP_Z: Array[float] = [-0.12, 0.0, 0.12]
const THIGH: float = 0.26
const SHIN: float = 0.37
const FOOT_X: Array[float] = [0.4, 0.47, 0.4]
const FOOT_Z: Array[float] = [-0.34, 0.02, 0.36]
const STEP_TIME: float = 0.2
const STEP_LENGTH: float = 0.13
const STEP_HEIGHT: float = 0.13

var _jump_wait: float = 6.0
var _jump_left: float = 0.0
var _emp_wait: float = 4.0
var _legs: Array[Dictionary] = []


func _init() -> void:
	boss_name = "АРАХНА"
	shield_word = "коконы"
	shield_shout = "КОКОН ЛОПНУЛ"
	intro_hint = "Щит держат два светящихся кокона на брюхе. Заходи сзади"
	phase_shouts = ["ФАЗА 2: ОНА ГЛУШИТ БАШНИ!", "ФАЗА 3: ОНА ПРЫГАЕТ — ОТБЕГАЙ!"]
	parts = [Vector3(-1.17, 3.06, 2.88), Vector3(1.17, 3.06, 2.88), Vector3(-0.85, 3.6, -1.7), Vector3(0.85, 3.6, -1.7)]
	part_names = ["EggL", "EggR", "GunL", "GunR"]
	part_radius = 0.8


func _prepare_model() -> void:
	super()
	_find_legs()


## В энциклопедии ноги просто стоят: шагать там некому.
func pose_model(shown: Node3D) -> void:
	_model = shown
	_find_legs()
	var body: Vector3 = _model.get_node(_path_to_hips()).position - Vector3(0, 0.28, 0)
	for leg: Dictionary in _legs:
		_bend(leg, leg.home, body)


func _find_legs() -> void:
	for i in 6:
		var side: float = -1.0 if i < 3 else 1.0
		var row: int = i % 3
		_legs.append({
			"thigh": _model.find_child("Thigh%s%d" % ["L" if i < 3 else "R", row], true, false),
			"shin": _model.find_child("Shin%s%d" % ["L" if i < 3 else "R", row], true, false),
			"hip": Vector3(side * HIP_X, 0.27, HIP_Z[row]),
			"home": Vector3(side * FOOT_X[row], 0.0, FOOT_Z[row]),
			# Ноги шагают тройками, как у жука.
			"group": (row + (0 if i < 3 else 1)) % 2,
			"foot": Vector3.INF, "from": Vector3.ZERO, "to": Vector3.ZERO, "step": 1.0,
		})


## Стоит на ногах, поэтому обычные шаги не нужны: их звук даёт каждая ступня.
func _stomp(_delta: float) -> void:
	pass


func _process(delta: float) -> void:
	super(delta)
	if _visual.visible and Network.mode != Network.Mode.SERVER:
		_move_legs(delta)


func _move_legs(delta: float) -> void:
	var frame: Transform3D = _model.global_transform
	var size: float = frame.basis.get_scale().x
	var is_dead: bool = state == State.DEAD
	var in_air: bool = _visual.position.y > 0.6
	var lead: Vector3 = Vector3(velocity.x, 0, velocity.z) * STEP_TIME * 1.2
	var body: Vector3 = _model.get_node(_path_to_hips()).position - Vector3(0, 0.28, 0)
	for leg: Dictionary in _legs:
		var home: Vector3 = frame * leg.home
		if in_air or is_dead:
			# В полёте и после гибели ноги поджаты.
			var tucked: Vector3 = frame * (leg.home * Vector3(0.62, 1, 0.62) + Vector3.UP * (0.02 if is_dead else -0.06))
			leg.foot = tucked if leg.foot == Vector3.INF else leg.foot.lerp(tucked, minf(delta * 14.0, 1.0))
			leg.step = 1.0
		else:
			if leg.foot == Vector3.INF or leg.foot.distance_to(home) > size * 0.6:
				leg.foot = home
				leg.step = 1.0
			if leg.step >= 1.0 and leg.foot.distance_to(home) > size * STEP_LENGTH and _can_step(leg.group):
				leg.from = leg.foot
				leg.step = 0.0
			if leg.step < 1.0:
				leg.step = minf(leg.step + delta / STEP_TIME, 1.0)
				var to: Vector3 = home + lead * (1.0 - leg.step)
				leg.foot = leg.from.lerp(to, smoothstep(0.0, 1.0, leg.step)) + Vector3.UP * sin(leg.step * PI) * STEP_HEIGHT * size
				if leg.step >= 1.0:
					_put_foot(leg.foot)
		_bend(leg, frame.affine_inverse() * leg.foot, body)


## Другая тройка сейчас в воздухе — ждём, пока встанет.
func _can_step(group: int) -> bool:
	return not _legs.any(func(leg: Dictionary) -> bool: return leg.group != group and leg.step < 0.75)


func _put_foot(point: Vector3) -> void:
	CameraShake.add(get_viewport().get_camera_3d(), point, 0.16)
	GroundMarks.add_step(self, point, randf() * TAU, 1.6)
	if not _walk_sound.playing:
		_walk_sound.play(randf() * 0.5)


## Сгибает ногу так, чтобы её конец оказался в нужной точке, а колено — сверху.
func _bend(leg: Dictionary, foot: Vector3, body: Vector3) -> void:
	var hip: Vector3 = leg.hip + body
	var way: Vector3 = foot - hip
	var length: float = clampf(way.length(), 0.13, THIGH + SHIN - 0.004)
	var forward: Vector3 = way.normalized()
	var flat: Vector3 = Vector3(way.x, 0, way.z).normalized()
	var axis: Vector3 = flat.cross(Vector3.UP).normalized()
	var bend: float = acos(clampf((THIGH * THIGH + length * length - SHIN * SHIN) / (2.0 * THIGH * length), -1.0, 1.0))
	var thigh_way: Vector3 = forward.rotated(axis, bend)
	var knee: Vector3 = hip + thigh_way * THIGH
	var shin_way: Vector3 = (hip + forward * length - knee).normalized()
	var thigh := Transform3D(Basis(thigh_way, axis.cross(thigh_way), axis), hip)
	var shin := Transform3D(Basis(shin_way, axis.cross(shin_way), axis), knee)
	leg.thigh.transform = thigh
	leg.shin.transform = thigh.affine_inverse() * shin


func _path_to_hips() -> NodePath:
	return _model.get_path_to(_model.find_child("Hips", true, false))


# --- Удары ---

func _use_powers(delta: float) -> void:
	_jump_wait -= delta
	_emp_wait -= delta
	if _phase >= 2 and _emp_wait <= 0.0:
		_emp_wait = 16.0 / Difficulty.get_value("rate")
		_stagger_time = 0.8
		_launch_emp.rpc(global_position + Vector3.UP * 2.5)
	if _phase == 2 and _wave_wait <= 0.0:
		_wave_wait = WAVE_INTERVAL * 1.3 / Difficulty.get_value("rate")
		if _find_victim(WAVE_RANGE):
			_stagger_time = 0.6
			_launch_wave.rpc(global_position, _get_power(3))
	if _phase >= 3 and _laser_wait <= 0.0:
		var victim: Player = _find_victim(LASER_RANGE)
		_laser_wait = LASER_INTERVAL * 1.2 / Difficulty.get_value("rate") if victim else 1.0
		if victim:
			_stagger_time = BossLaser.WARNING + BossLaser.SWEEP
			_jump_wait = maxf(_jump_wait, _stagger_time + 1.0)
			_launch_laser.rpc(victim.global_position, [-1.0, 1.0].pick_random(), _get_power(2))
	elif _jump_wait <= 0.0:
		_jump_wait = (6.5 if _phase >= 3 else 12.0) / Difficulty.get_value("rate")
		var prey: Player = _find_victim(40.0)
		if prey and prey.global_position.distance_to(global_position) > 7.0:
			var point: Vector3 = NavigationServer3D.map_get_closest_point(_agent.get_navigation_map(), prey.global_position)
			if point.distance_to(prey.global_position) < 5.0:
				_jump.rpc(point)


@rpc("authority", "call_local", "reliable")
func _launch_emp(point: Vector3) -> void:
	_play_once("Look")
	EmpWave.start(get_parent(), point, EMP_RANGE, EMP_TIME, team)


## Прыжок на героя: красный круг, полёт по дуге и удар.
@rpc("authority", "call_local", "reliable")
func _jump(point: Vector3) -> void:
	_play_once("Attack")
	DangerZone.show_at(get_parent(), point, JUMP_RADIUS, JUMP_TIME)
	_stagger_time = maxf(_stagger_time, JUMP_TIME + 0.5)
	var tween: Tween = create_tween()
	tween.tween_property(_visual, "position:y", 9.0, JUMP_TIME * 0.5).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tween.tween_property(_visual, "position:y", 0.0, JUMP_TIME * 0.5).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	if Network.is_host():
		velocity = Vector3.ZERO
		var glide: Tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
		glide.tween_property(self, "global_position", point + Vector3.UP * 0.1, JUMP_TIME)
	await tween.finished
	if state == State.DEAD:
		return
	Blast.burst(get_parent(), global_position, 2.2)
	CameraShake.add(get_viewport().get_camera_3d(), global_position, 0.9)
	Debris.throw_plates(get_parent(), global_position, 8, 1.4, Color(0.6, 0.62, 0.66), Vector3.UP * 5.0)
	if Network.is_host():
		Team.hurt_by_mob(get_tree(), global_position, JUMP_RADIUS, team, _get_power(5), get_title())
		Cover.hurt_all(get_tree(), global_position, JUMP_RADIUS, 1000)


