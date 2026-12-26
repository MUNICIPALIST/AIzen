class_name Monster
extends Robot
## Остальные мобы: паук, дрон, шагатель и босс. Думают как обычный робот,
## но по-своему двигаются, бьют и погибают. Различия вынесены в настройки сцен.

## Босс просит выпустить подмогу.
signal called_help(count: int)

@export_group("Повадки")
## Бьёт вплотную, а не стреляет.
@export var is_melee: bool = false
## Сколько зарядов выпускает за раз.
@export var bolts: int = 1
## Расстояние между зарядами.
@export var bolt_spacing: float = 0.8
## Больше нуля — летает на этой высоте.
@export var hover_height: float = 0.0
## Не отвлекается на героя, идёт ломать башни и базу.
@export var ignores_heroes: bool = false
## Сколько пауков зовёт на помощь. Ноль — никого.
@export var help_count: int = 0
@export var help_interval: float = 14.0

## Прыгает на героя с такого расстояния. Ноль — не прыгает.
@export var leap_range: float = 0.0
## Залп по герою с неба: сколько снарядов, как часто и как далеко.
@export var barrage: int = 0
@export var barrage_interval: float = 11.0
@export var barrage_range: float = 34.0
@export var barrage_damage: int = 3

@export_group("Вид")
## Чем светится. Белый — ничем.
@export var glow: Color = Color.WHITE
@export var walk_clip: String = "Walk"
## Скорость моба, при которой анимация ходьбы идёт без ускорения.
@export var walk_clip_speed: float = 2.0
@export var tint: Color = Color.WHITE
@export var blast_size: float = 0.8

const LEAP_TIME: float = 0.7
const LEAP_COOLDOWN: float = 4.5
const SHELL_TIME: float = 1.5
const SHELL_RADIUS: float = 2.8
## Анимации, которые повторяются по кругу.
const LOOPS: Array[String] = ["Walk", "Run", "Idle"]

var _player: AnimationPlayer
var _age: float = randf() * 10.0
var _side: float = [-1.0, 1.0].pick_random()
var _help_time: float = 6.0
var _stomp_time: float = 0.0
var _leap_wait: float = randf_range(0.5, 2.5)
var _leap_time: float = 0.0
var _barrage_time: float = randf_range(3.0, 7.0)


func _physics_process(delta: float) -> void:
	_age += delta
	if state != State.DEAD:
		if is_flying and Network.is_host():
			var height: float = hover_height + sin(_age * 2.0) * 0.4
			var climb: float = 5.0
			if Network.is_dam:
				# Над каньоном летают поверх скал, а не сквозь них.
				var ahead: Vector3 = global_position + velocity * Vector3(1.4, 0.0, 1.4)
				height = maxf(height, maxf(Canyon.get_roof(global_position), Canyon.get_roof(ahead)) + 3.0)
				climb = 11.0
			velocity.y = clampf((height - global_position.y) * 2.5, -climb, climb)
		if help_count > 0 and state != State.IDLE and Network.is_host():
			_help_time -= delta
			if _help_time <= 0.0:
				_help_time = help_interval
				_play_once("Look")
				called_help.emit(help_count)
		if help_count > 0:
			_stomp(delta)
		if barrage > 0 and state != State.IDLE and Network.is_host():
			_barrage_time -= delta * Difficulty.get_value("rate")
			if _barrage_time <= 0.0:
				_fire_barrage()
	super(delta)


## Паук прыгает на героя: в полёте он не сворачивает, поэтому можно отскочить.
func _think(delta: float) -> void:
	_leap_wait -= delta
	if _leap_time > 0.0:
		_leap_time -= delta
		if _leap_time < LEAP_TIME - 0.15 and is_on_floor():
			_leap_time = 0.0
		if _leap_time <= 0.0 and _target is Player and _target.health.is_alive() and global_position.distance_to(_target.global_position) < 2.0:
			_target.feel_threat(global_position)
			_target.take_damage(damage + 1, Player.Source.MELEE, get_title())
		return
	super(delta)
	if leap_range <= 0.0 or _leap_wait > 0.0 or state != State.CHASE or not _target is Player or not is_on_floor():
		return
	var way: Vector3 = _target.global_position - global_position
	if absf(way.y) > 1.5 or way.length() > leap_range or way.length() < 3.0 or not _can_see_player():
		return
	_leap_wait = LEAP_COOLDOWN / Difficulty.get_value("rate") * randf_range(0.8, 1.3)
	_leap_time = LEAP_TIME
	velocity = way * Vector3(1, 0, 1) / LEAP_TIME + Vector3.UP * get_gravity().length() * LEAP_TIME * 0.5
	_show_attack.rpc()


## Пилот паука прыгает пробелом: быстро сблизиться или перескочить укрытие.
func _obey(delta: float) -> void:
	_leap_wait -= delta
	if _leap_time > 0.0:
		_leap_time -= delta
		if _leap_time <= 0.0 or (_leap_time < LEAP_TIME - 0.15 and is_on_floor()):
			_leap_time = 0.0
			_attack_timer = 0.0
		return
	if pilot.jumps:
		pilot.jumps = false
		if leap_range > 0.0 and _leap_wait <= 0.0 and is_on_floor():
			var way: Vector3 = pilot.way if pilot.way.length() > 0.3 else (pilot.aim - global_position) * Vector3(1, 0, 1)
			_leap_wait = LEAP_COOLDOWN * 0.5
			_leap_time = LEAP_TIME
			velocity = way.normalized() * leap_range / LEAP_TIME + Vector3.UP * get_gravity().length() * LEAP_TIME * 0.5
			_show_attack.rpc()
			return
	super(delta)


## Кого достанет удар пилота: ближайший чужой перед мобом.
func _find_bite() -> PhysicsBody3D:
	var best: PhysicsBody3D = null
	var best_distance: float = attack_range + 1.6
	for other: Node3D in get_tree().get_nodes_in_group("enemies") + get_tree().get_nodes_in_group("player") + get_tree().get_nodes_in_group("turrets") + get_tree().get_nodes_in_group("core"):
		if other.team == team or not other.health.is_alive() or (other is Robot and not _can_reach(other)):
			continue
		var way: Vector3 = (other.global_position - global_position) * Vector3(1, 0, 1)
		var distance: float = way.length() - (other.radius if other is Structure else 0.0)
		if distance < best_distance and (-_visual.global_basis.z).dot(way.normalized()) > 0.2:
			best = other
			best_distance = distance
	return best


## Снаряды падают с неба вокруг ближайшего героя. Красные круги видно заранее.
func _fire_barrage() -> void:
	_barrage_time = barrage_interval
	var victim: Player = null
	for hero: Player in get_tree().get_nodes_in_group("player"):
		var distance: float = hero.global_position.distance_to(global_position)
		if hero.team != team and hero.health.is_alive() and not hero.is_hidden and distance < barrage_range:
			if victim == null or distance < victim.global_position.distance_to(global_position):
				victim = hero
	if victim == null:
		_barrage_time = 2.0
		return
	var points: PackedVector3Array = []
	for i in barrage:
		var point: Vector3 = victim.global_position
		if i > 0:
			point += (Vector3.FORWARD * randf_range(2.0, 6.0)).rotated(Vector3.UP, randf() * TAU)
		var query := PhysicsRayQueryParameters3D.create(point + Vector3.UP * 3.0, point + Vector3.DOWN * 20.0, 1)
		var ground: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
		points.append(ground.position if ground else point)
	_launch_barrage.rpc(points, roundi(barrage_damage * Difficulty.get_value("damage")))


@rpc("authority", "call_local", "reliable")
func _launch_barrage(points: PackedVector3Array, power: int) -> void:
	_play_once("Shoot" if _player.has_animation("Shoot") else "Attack")
	$ShotSound.play()
	for i in points.size():
		var shell: MortarShell = MortarShell.create()
		shell.is_real = Network.is_host()
		shell.team = team
		shell.hero_damage = maxi(power, 1)
		shell.shooter_title = get_title()
		shell.radius = SHELL_RADIUS
		shell.flight_time = SHELL_TIME + i * 0.18
		shell.arc_height = 13.0
		get_parent().add_child(shell)
		shell.launch(get_aim_point() + Vector3.UP * aim_height * 0.6, points[i], 0)
		DangerZone.show_at(get_parent(), points[i], SHELL_RADIUS, shell.flight_time)


func _can_strafe() -> bool:
	return not is_melee and not is_flying and is_head_deadly


## От шагов босса дрожит земля.
func _stomp(delta: float) -> void:
	_stomp_time -= delta
	if _stomp_time <= 0.0 and Vector2(velocity.x, velocity.z).length() > 0.5:
		_stomp_time = 0.75
		_side = -_side
		GroundMarks.add_step(self, global_position + _visual.global_basis.x.normalized() * _side * 2.0, _visual.global_rotation.y, 5.0)
		CameraShake.add(get_viewport().get_camera_3d(), global_position, 0.38)


func _has_shields() -> bool:
	return false


func _can_reach(other: Robot) -> bool:
	return not is_melee or not other.is_flying


func _paint_team() -> void:
	# Свой оттенок мешал бы: титан бурый, и синего не отличить от красного.
	tint = Color.WHITE.lerp(Team.COLORS[team], 0.75)
	Team.add_ring(self, team, clampf(aim_height * 0.75, 0.7, 2.2))


func _prepare_model() -> void:
	is_flying = hover_height > 0.0
	_player = $Visual/Model.find_child("AnimationPlayer")
	for clip: String in LOOPS:
		if _player.has_animation(clip):
			_player.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	# На сервере моделей нет, красить нечего. Без этой строки он закрывался с ошибкой.
	if Network.mode == Network.Mode.SERVER:
		return
	paint_model($Visual/Model)


## Свой оттенок и свечение. Зовёт и энциклопедия врагов.
func paint_model(model: Node3D) -> void:
	_dress(model)
	# Одна копия материала на все куски модели.
	var looks: Dictionary[BaseMaterial3D, BaseMaterial3D] = {}
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if tint != Color.WHITE or glow != Color.WHITE:
			# Пламя двигателей нарисовано своим шейдером, его не красим.
			if mesh.get_parent() is JetFlame:
				continue
			for surface in mesh.mesh.get_surface_count():
				var source := mesh.mesh.surface_get_material(surface) as BaseMaterial3D
				if source == null:
					continue
				if source not in looks:
					looks[source] = _paint(source)
				mesh.set_surface_override_material(surface, looks[source])


## Ставит модель в позу для показа, если её движения считает скрипт.
func pose_model(_shown: Node3D) -> void:
	pass


## Лишние детали общей модели прячут солдаты.
func _dress(_model_to_dress: Node3D) -> void:
	pass


## Корпусу — оттенок, огням — свой цвет. Огни узнаём по свечению.
func _paint(source: BaseMaterial3D) -> BaseMaterial3D:
	if source.emission_enabled:
		if glow == Color.WHITE:
			return source
		var lamp: BaseMaterial3D = source.duplicate()
		lamp.albedo_color = glow * 0.3
		lamp.emission = glow
		return lamp
	var material: BaseMaterial3D = source.duplicate()
	material.albedo_color = tint
	return material


func _choose_target() -> void:
	if ignores_heroes and goal:
		var rival: Robot = _find_rival()
		_target = rival if rival else _find_structure()
	else:
		super()


## Дрон летит напрямик, слегка виляя: так в него труднее попасть.
func _direction_along_path(delta: float) -> Vector3:
	if not is_flying:
		return super(delta)
	if _is_on_post():
		return Vector3.ZERO
	var direction: Vector3 = _get_destination() - global_position
	direction.y = 0.0
	direction = direction.normalized()
	return (direction + direction.cross(Vector3.UP) * sin(_age * 1.7) * 0.7).normalized()


## В бою дрон не висит на месте, а кружит.
func _move(direction: Vector3, delta: float) -> void:
	super(direction, delta)
	if is_flying and state == State.ATTACK and _target:
		var around: Vector3 = (_target.global_position - global_position).cross(Vector3.UP)
		around.y = 0.0
		var drift: Vector3 = around.normalized() * _side * walk_speed * 0.45 * _speed_factor
		velocity.x = drift.x
		velocity.z = drift.z


func _shoot() -> void:
	_show_attack.rpc()
	if is_melee and death_blast > 0.0:
		# Подрывник добежал.
		health.take_damage(health.maximum)
		return
	if is_melee:
		if is_piloted():
			_target = _find_bite()
		if _target is Structure:
			_target.take_robot_damage(damage)
		elif _target is Player:
			_target.feel_threat(global_position)
			_target.take_damage(damage, Player.Source.MELEE, get_title())
		elif _target is Robot:
			_target.take_damage(damage)
		return
	var side: Vector3 = _visual.global_basis.x.normalized() * bolt_spacing
	var body_point := Vector3(global_position.x, _muzzle.global_position.y, global_position.z)
	for i in bolts:
		var offset: Vector3 = side * (i - (bolts - 1) * 0.5)
		_launch_bolt.rpc(body_point + offset, _muzzle.global_position + offset, _predict_aim() + offset * 0.4, damage)


@rpc("authority", "call_local", "unreliable")
func _show_attack() -> void:
	_play_once("Attack")
	if is_melee:
		$ShotSound.play()


func _animate(is_warning: bool) -> void:
	var speed: float = Vector2(velocity.x, velocity.z).length()
	var is_walking: bool = speed > 0.3 and not is_flying
	if is_walking and not _walk_sound.playing:
		_walk_sound.play(randf() * _walk_sound.stream.get_length())
	elif not is_walking:
		_walk_sound.stop()

	_charge.visible = is_warning and not is_melee
	if _charge.visible:
		_charge_time += get_physics_process_delta_time()
		_charge.scale = Vector3.ONE * clampf(_charge_time / WARNING_TIME, 0.1, 1.0)
	else:
		_charge_time = 0.0

	# Дрон наклоняется туда, куда летит.
	if is_flying:
		var tilt: Vector3 = _visual.global_basis.inverse() * Vector3(velocity.x, 0.0, velocity.z)
		_model.rotation.x = lerpf(_model.rotation.x, tilt.z * 0.06, 0.1)
	if _player.is_playing() and not _player.current_animation in LOOPS:
		return
	_player.play(walk_clip if is_walking else "Idle", 0.15, speed / walk_clip_speed if is_walking else 1.0)


## Короткое движение: удар, вздрагивание. Потом снова ходьба.
func _play_once(clip: String) -> void:
	if _player.has_animation(clip):
		_player.play(clip, 0.05)


func _show_death() -> void:
	var is_thrown: bool = Vector2(velocity.x, velocity.z).length() > 6.5
	await _fly_away()
	if not is_thrown and not is_flying and _player.has_animation("TurnOff"):
		# Сначала падает, потом взрывается.
		_player.play("TurnOff", 0.05, 1.6)
		await get_tree().create_timer(0.55, false).timeout
	_visual.hide()
	Debris.throw_plates(get_parent(), _visual.global_position + Vector3.UP * aim_height * 0.7, 4, clampf(aim_height, 0.7, 2.6), tint * Color(0.5, 0.5, 0.55))
	Blast.burst(get_parent(), _visual.global_position, blast_size)
