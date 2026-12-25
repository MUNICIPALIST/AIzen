class_name Trooper
extends Monster
## Солдат. Сам решает мало: куда идти и что делать, говорит отряд (Squad).
## Боец выбирает место, откуда видно героя, лучше за укрытием по пояс,
## и стреляет очередями. На ходу тоже стреляет, но хуже.

enum Role { RIFLE, GRENADIER, SHIELD, HEAVY }

@export_group("Солдат")
@export var role: Role = Role.RIFLE
## Сколько пуль в очереди и пауза между ними.
@export var burst: int = 4
@export var burst_interval: float = 0.13
## Насколько быстро летят пули.
@export var bullet_speed: float = 30.0
## Разброс в метрах на каждые десять метров до цели.
@export var spread: float = 0.75
## С какого расстояния хочет стрелять.
@export var near: float = 10.0
@export var far: float = 20.0
@export var fire_range: float = 42.0

## Какая деталь модели у какой роли.
const PARTS: Dictionary[String, Array] = {"Rifle": [Role.RIFLE, Role.SHIELD], "Launcher": [Role.GRENADIER], "Minigun": [Role.HEAVY], "Shield": [Role.SHIELD]}
const RUN_FACTOR: float = 1.25
## Щит держит такую долю здоровья бойца, пока не разлетится.
const SHIELD_TOUGHNESS: float = 1.4
const GRENADE_RANGE: float = 30.0
const GRENADE_MIN: float = 8.0
const GRENADE_TIME: float = 1.35
const GRENADE_RADIUS: float = 3.4
const TRIES: int = 9

var squad: Squad
var duty: Squad.Duty = Squad.Duty.MARCH

var _post: Vector3
var _is_moving: bool = false
var _angle: float = 0.0
var _number: int = 0
var _burst_left: int = 0
var _bullet_wait: float = 0.0
var _burst_wait: float = randf_range(0.6, 1.6)
var _look_wait: float = 0.0
var _sees: bool = false
var _order_age: float = 0.0
var _shield_left: float = 0.0


func _ready() -> void:
	_post = global_position
	super()
	_shield_left = 1.0


func _prepare_model() -> void:
	super()
	for part: String in PARTS:
		var node: Node3D = $Visual/Model.find_child(part, true, false)
		if node:
			node.visible = role in PARTS[part]


## Кто появился один, прибивается к ближайшему отряду или начинает свой.
func _join_squad() -> void:
	for other: Squad in Squad.all:
		if other.members and other.members.size() < 7 and is_instance_valid(other.members[0]) and other.members[0].team == team and other.members[0].global_position.distance_to(global_position) < 18.0:
			other.add(self)
			return
	Squad.new().add(self)


func get_post() -> Vector3:
	return _post if _is_moving else global_position


func is_firing() -> bool:
	return _burst_left > 0


func wants_retreat() -> bool:
	return role != Role.SHIELD and role != Role.HEAVY and health.current < health.maximum * 0.4 and duty != Squad.Duty.RETREAT


## Отряд дал задачу. angle — с какой стороны от героя заходить.
func take_order(value: Squad.Duty, number: int, angle: float) -> void:
	duty = value
	_number = number
	_angle = angle
	_order_age = 0.0
	_post = _choose_post()
	_is_moving = true
	_repath_timer = 0.0


## Перебирает точки вокруг героя и берёт лучшую: откуда его видно,
## где прикрывают по пояс, недалеко идти и нет своих.
func _choose_post() -> Vector3:
	var enemy: Vector3 = squad.last_seen
	var map: RID = _agent.get_navigation_map()
	var from_enemy: Vector3 = (global_position - enemy) * Vector3(1, 0, 1)
	var base: Vector3 = from_enemy.normalized() if from_enemy.length() > 0.5 else Vector3.FORWARD
	match duty:
		Squad.Duty.MARCH:
			# Строй: пара шагов в сторону от соседа.
			var side: Vector3 = base.cross(Vector3.UP) * (float(_number) - 2.0) * 2.2
			return NavigationServer3D.map_get_closest_point(map, enemy + base * far + side)
		Squad.Duty.SEARCH:
			return NavigationServer3D.map_get_closest_point(map, enemy + Vector3.FORWARD.rotated(Vector3.UP, _angle) * randf_range(3.0, 9.0))
	var best: Vector3 = global_position
	var best_score: float = -INF
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	for i in TRIES:
		var turn: float = _angle + randf_range(-0.45, 0.45)
		var distance: float = randf_range(near, far)
		match duty:
			Squad.Duty.PUSH:
				distance = randf_range(4.0, 8.0) if role != Role.SHIELD else 4.5
			Squad.Duty.RETREAT:
				distance = from_enemy.length() + randf_range(6.0, 14.0)
				turn = randf_range(-0.9, 0.9)
		var wish: Vector3 = enemy + base.rotated(Vector3.UP, turn) * distance
		var point: Vector3 = NavigationServer3D.map_get_closest_point(map, wish)
		if point.distance_to(wish) > 4.0 or squad.is_taken(point, self):
			continue
		var eye: Vector3 = enemy + Vector3.UP * 1.2
		var is_open: bool = space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, point + Vector3.UP * 1.45, 1)).is_empty()
		var is_covered: bool = not space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, point + Vector3.UP * 0.55, 1)).is_empty()
		var score: float = -point.distance_to(global_position) * 0.12 + randf()
		if duty == Squad.Duty.RETREAT:
			score += 5.0 if not is_open else 0.0
		else:
			score += (4.0 if is_open else 0.0) + (2.5 if is_open and is_covered else 0.0)
		if score > best_score:
			best_score = score
			best = point
	return best


func _choose_target() -> void:
	if squad and squad.is_hunting():
		_target = squad.victim
	else:
		super()


func _get_destination() -> Vector3:
	return _post if squad and squad.is_hunting() and _is_moving else super()


func _think(delta: float) -> void:
	if squad == null:
		_join_squad()
	squad.update(delta)
	if not squad.is_hunting():
		# Охотиться не на кого: идём ломать базу, как все.
		super(delta)
		return
	_target = squad.victim
	_order_age += delta
	_look_wait -= delta
	if _look_wait <= 0.0:
		_look_wait = 0.2
		_sees = _target.global_position.distance_to(global_position) < fire_range and _can_see_player()
		if _sees:
			squad.report(_target.global_position)
	if _is_moving and (global_position * Vector3(1, 0, 1)).distance_to(_post * Vector3(1, 0, 1)) < 0.9:
		_is_moving = false
		# С этого места героя не видно: ищем другое, но не каждый кадр.
		if not _sees and duty in [Squad.Duty.SUPPRESS, Squad.Duty.FLANK, Squad.Duty.PUSH] and _order_age > 1.0:
			take_order(duty, _number, _angle)
	elif not _is_moving and _order_age > 2.6 and duty != Squad.Duty.RETREAT:
		# Засиделся: перебегаем, чтобы в нас было труднее целиться.
		take_order(duty if _sees else Squad.Duty.PUSH if squad.seen_ago < Squad.MEMORY else Squad.Duty.SEARCH, _number, _angle + randf_range(-0.6, 0.6))
	var is_near: bool = _sees and _target.global_position.distance_to(global_position) < fire_range
	var step: Vector3 = _direction_along_path(delta) if _is_moving else Vector3.ZERO
	# Под огнём бегом, прикрывая — шагом.
	step *= 0.62 if _burst_left > 0 else (RUN_FACTOR if duty != Squad.Duty.PUSH or role != Role.SHIELD else 0.8)
	var yaw: float = _visual.rotation.y
	_move(step, delta)
	if is_near:
		# Идёт в одну сторону, а смотрит на героя.
		_visual.rotation.y = yaw
		_turn_to(_target.global_position - global_position, delta)
	_fire(is_near, delta)


## Держит героя под огнём с занятого места.
func _is_waiting() -> bool:
	return squad != null and squad.is_hunting() and not _is_moving


func _fire(is_near: bool, delta: float) -> void:
	_burst_wait -= delta * _speed_factor
	_attack_timer = _burst_wait
	state = State.ATTACK if is_near else State.CHASE
	if _burst_left > 0:
		_bullet_wait -= delta
		if _bullet_wait <= 0.0:
			_bullet_wait = burst_interval
			_burst_left -= 1
			_shoot_bullet()
		return
	if role == Role.GRENADIER:
		_throw_if_needed()
	# Прижимаем и тогда, когда герой только что спрятался.
	var can_press: bool = squad.seen_ago < 1.6 and duty == Squad.Duty.SUPPRESS and _look_clear()
	if _burst_wait <= 0.0 and (is_near or can_press) and squad.may_fire(self):
		_burst_left = burst
		_bullet_wait = 0.0
		_burst_wait = attack_interval * randf_range(0.75, 1.3) + burst * burst_interval


## Хотя бы не в стену перед собой.
func _look_clear() -> bool:
	var from: Vector3 = global_position + Vector3.UP * 1.4
	var way: Vector3 = from.direction_to(squad.last_seen + Vector3.UP)
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + way * 5.0, 1)).is_empty()


func _shoot_bullet() -> void:
	var from: Vector3 = _muzzle.global_position
	var aim: Vector3 = _target.get_aim_point() if _sees else squad.last_seen + Vector3.UP
	var distance: float = from.distance_to(aim)
	if _sees:
		aim += _target.velocity * distance / bullet_speed * (0.9 if Difficulty.get_value("smart") else 0.45)
	var wide: float = spread * distance / 10.0 * (1.7 if Vector2(velocity.x, velocity.z).length() > 1.0 else 1.0)
	aim += Vector3(randf_range(-1, 1), randf_range(-0.6, 0.6), randf_range(-1, 1)) * wide
	var body: Vector3 = global_position + Vector3.UP * (_muzzle.global_position.y - global_position.y)
	_fire_bullet.rpc(body, from, aim, damage)


@rpc("authority", "call_local", "unreliable")
func _fire_bullet(body_point: Vector3, from: Vector3, target: Vector3, power: int) -> void:
	if state == State.DEAD:
		return
	var bolt: RobotBolt = make_bolt()
	bolt.speed = bullet_speed
	get_parent().add_child(bolt)
	bolt.shooter_title = get_title()
	bolt.scale = Vector3(0.55, 0.55, 1.6)
	bolt.launch(body_point, from, target, power, get_rid(), team)
	bolt.scale = Vector3(0.55, 0.55, 1.6)
	$ShotSound.pitch_scale = randf_range(0.93, 1.07)
	$ShotSound.play()


## Герой засел на одном месте — граната под ноги. Одна на отряд за раз.
func _throw_if_needed() -> void:
	if squad.grenade_wait > 0.0 or squad.camp_time < 2.2 or squad.seen_ago > 5.0:
		return
	var distance: float = global_position.distance_to(squad.last_seen)
	if distance > GRENADE_RANGE or distance < GRENADE_MIN:
		return
	squad.grenade_wait = randf_range(4.0, 6.5) / float(Difficulty.get_value("rate"))
	var points: PackedVector3Array = [squad.last_seen, squad.last_seen + Vector3(randf_range(-3, 3), 0, randf_range(-3, 3))]
	_launch_grenades.rpc(points, maxi(roundi(3 * Difficulty.get_value("damage")), 2))


@rpc("authority", "call_local", "reliable")
func _launch_grenades(points: PackedVector3Array, power: int) -> void:
	_play_once("Attack")
	for i in points.size():
		var shell: MortarShell = MortarShell.create()
		shell.is_real = Network.is_host()
		shell.team = team
		shell.hero_damage = power
		shell.shooter_title = get_title()
		shell.radius = GRENADE_RADIUS
		shell.flight_time = GRENADE_TIME + i * 0.25
		shell.arc_height = 5.0
		get_parent().add_child(shell)
		shell.launch(_muzzle.global_position, points[i], 0)
		DangerZone.show_at(get_parent(), points[i], GRENADE_RADIUS, shell.flight_time)


# --- Движения ---

## Ноги идут туда, куда движется боец, а корпус смотрит на героя.
func _animate(_is_warning: bool) -> void:
	var way: Vector3 = _visual.global_basis.inverse() * Vector3(velocity.x, 0.0, velocity.z)
	var speed: float = Vector2(way.x, way.z).length()
	var is_walking: bool = speed > 0.4
	if is_walking and not _walk_sound.playing:
		_walk_sound.play(randf() * _walk_sound.stream.get_length())
	elif not is_walking:
		_walk_sound.stop()
	if _player.is_playing() and _player.current_animation in ["Hit", "Attack", "TurnOff"]:
		return
	if not is_walking:
		_player.play("Idle" if squad and not squad.is_hunting() else "Aim", 0.2)
		return
	var clip: String = "Walk"
	var pace: float = speed / walk_clip_speed
	if absf(way.x) > absf(way.z) * 1.1:
		clip = "WalkL" if way.x < 0.0 else "WalkR"
	elif way.z > 0.0:
		pace = -pace
	_player.play(clip, 0.2, pace)


# --- Щит ---

## Щит — отдельное тело: попадание в него не считается попаданием в солдата.
func get_solid_parts() -> Array[MeshInstance3D]:
	if _solid_parts.is_empty():
		var plate: Node = $Visual/Model.find_child("Shield", true, false)
		_solid_parts = super().filter(func(part: Node) -> bool: return plate == null or not (part == plate or plate.is_ancestor_of(part)))
	return _solid_parts


func _has_shields() -> bool:
	return false


## Щит — отдельное тело (TrooperShield), оно и сообщает, что в него попали.
func _hurt_part(part: int, amount: int) -> void:
	if part != Part.LEFT_SHIELD or role != Role.SHIELD or broken & 1:
		return
	_shield_left -= amount / (health.maximum * SHIELD_TOUGHNESS)
	if _shield_left <= 0.0:
		_show_broken(broken | 1)


func _drop_shield(index: int) -> void:
	if index != 0 or role != Role.SHIELD:
		return
	var plate: Node3D = $Visual/Model.find_child("Shield", true, false)
	plate.hide()
	$Visual/ShieldBody.queue_free()
	Debris.throw_plates(get_parent(), plate.global_position + Vector3.UP * 1.0, 6, 1.6, Color(0.3, 0.32, 0.3), -_visual.global_basis.z * 3.0)
	$HitSound.play()
