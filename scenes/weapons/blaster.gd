class_name Blaster
extends Node3D
## Бластер: выпускает мгновенный луч и показывает лазер, вспышку и искры.
## Куда стрелять, решает тот, кто держит оружие.

## Выстрел сделан: куда попал луч. Нужно, чтобы показать его другим игрокам.
signal fired(to: Vector3, has_hit: bool, normal: Vector3)
## Луч попал во врага. is_kill — этот выстрел его добил, is_head — в голову.
signal hit_confirmed(is_kill: bool, is_head: bool)
## Выстрел задел хотя бы одного моба: один раз, даже если лучей много.
signal attack_landed

## Куда попали. HEAD — смерть, WEAK_SPOT — то же место у великанов:
## их одним выстрелом не убить, но там гораздо больнее.
enum Zone { LIMB, BODY, HEAD, WEAK_SPOT }

const BODY_FACTOR: float = 1.5
const WEAK_SPOT_FACTOR: float = 3.0
## Урон, который убивает кого угодно.
const DEADLY: float = 100000.0
## С какого нагрева идёт дымок.
const SMOKE_HEAT: float = 0.45
## Попадания чаще этого складываются в одно число.
const NUMBER_TIME: float = 0.45
const HEAD_COLOR := Color(1.0, 0.13, 0.1)


## Сколько урона один выстрел нанёс одному врагу.
class Hit:
	var damage: float = 0.0
	var is_head: bool = false
	var point: Vector3
	## Во что попали и куда толкает: см. Robot.feel_hit.
	var part: int = Robot.Part.BODY
	var push: Vector3

## Чем стреляем. Сам бластер описан в data/blaster.tres.
@export var weapon: WeaponData
## Во сколько раз быстрее обычного стреляет любое оружие (улучшение из магазина).
@export var fire_speed: float = 1.0

## Критический удар: вероятность и во сколько раз он сильнее.
var crit_chance: float = 0.0
var crit_power: float = 2.0
## Прокачка: прибавка к урону и отдельно к урону по великанам.
var damage_bonus: float = 1.0
## Склад оружия отбит: вся команда бьёт сильнее.
static var team_bonus: float = 1.0
var giant_bonus: float = 1.0
## Команда того, кто держит оружие.
var team: int = Team.BLUE
## Как подписать стрелка на экране смерти его жертвы.
var owner_title: String = ""

const LASER_BEAM: PackedScene = preload("res://scenes/weapons/laser_beam.tscn")
## Стены (слой 1), точный хитбокс роботов (слой 3) и герои (слой 4): по своим
## тоже можно попасть. Слой 2 нужен роботам только для ходьбы: он круглый
## и шире модели, по нему не стреляем.
const HIT_LAYERS: int = 1 | 4 | 8

var _cooldown: float = 0.0
var _has_hit_robot: bool = false
var _hits: Dictionary[Object, Hit] = {}
## Недобранная доля урона и тот, кому она причитается.
## Усиления героя. У башен и роботов их нет.
var boons: HeroBoons
var is_last_shot: bool = false
## Стреляет игрок за этим компьютером: попадания считаем точно по моделям врагов.
var is_precise: bool = false
var _rest: float = 0.0
var _rest_owner: int = 0
var _flash_tween: Tween
var _flash_size: float = 1.0
## Насколько раскалён ствол, от 0 до 1. Нужно только для дымка.
var _heat: float = 0.0
## Числа урона, которые ещё видны: враг -> [надпись, сколько всего, когда].
var _numbers: Dictionary[int, Array] = {}

@onready var _muzzle: Marker3D = $Muzzle
@onready var _flash: Node3D = $Flash
@onready var _smoke: GPUParticles3D = $Smoke
@onready var _shot_sound: AudioStreamPlayer3D = $ShotSound


func _ready() -> void:
	_flash.hide()


func _physics_process(delta: float) -> void:
	_cooldown -= delta
	_heat = maxf(_heat - delta * 0.35, 0.0)
	_smoke.emitting = _heat > SMOKE_HEAT and Graphics.values.detail >= 1 and not Toaster.is_on


## Дымок тянется от горячего ствола. Рука движется, поэтому место обновляем.
func place_smoke(point: Vector3) -> void:
	if _smoke.emitting:
		_smoke.global_position = point


## Глазами героя вспышка совсем рядом и заслоняла бы цель, поэтому её уменьшаем.
func set_flash_size(size: float) -> void:
	_flash_size = size


func set_weapon(value: WeaponData) -> void:
	weapon = value
	_cooldown = 0.25
	$Flash/Light.light_color = weapon.flash_color
	$Flash/Mesh.material_override.set_shader_parameter("color", weapon.flash_color)
	if weapon.sound:
		var randomizer := AudioStreamRandomizer.new()
		randomizer.random_pitch = 1.08
		randomizer.add_stream(0, weapon.sound)
		_shot_sound.stream = randomizer
	_shot_sound.volume_db = weapon.volume_db - (12.0 if weapon.is_silent else 0.0)
	$TailSound.volume_db = weapon.volume_db - 15.0 + minf(weapon.kick, 5.0) * 1.4
	_heat = 0.0


## Следующий выстрел очереди раньше обычного.
func hurry(interval: float) -> void:
	_cooldown = interval / fire_speed


func can_shoot() -> bool:
	return _cooldown <= 0.0


## Стреляет из дула в точку aim_point.
## body_point: точка внутри стрелка, exclude: в кого луч не попадает (сам стрелок).
## spread: разброс в градусах, зависит от того, как держат оружие.
## barrel_tip: откуда рисовать лазер и вспышку.
## eye: откуда смотрит прицел. Попадание считаем отсюда, поэтому пуля летит ровно
## туда, куда показывает прицел, даже если ствол ниже края окна.
func shoot(aim_point: Vector3, body_point: Vector3, barrel_tip: Vector3, exclude: Array[RID], spread: float = 0.0, eye: Vector3 = Vector3.INF) -> void:
	# Кадр физики длится 1/60 секунды. Остаток переносим на следующий выстрел,
	# иначе скорострельная пушка стреляла бы реже, чем написано.
	_cooldown = maxf(_cooldown, -1.0 / 60.0) + weapon.fire_interval / fire_speed
	_has_hit_robot = false
	var from: Vector3 = eye if eye.is_finite() else _muzzle.global_position

	# Если дуло просунулось сквозь стену, выстрел должен попасть в эту стену.
	var wall: Dictionary = _cast_ray(body_point, from, exclude)
	if weapon.shell > 0:
		var start: Vector3 = body_point if wall else barrel_tip
		var to_aim: Vector3 = from.direction_to(aim_point)
		# Стволу мешает край окна, а глазу нет: снаряд вылетает с линии взгляда.
		var near: float = minf(start.distance_to(aim_point) - 0.5, 3.0)
		if not wall and near > 0.0 and (_cast_ray(from, start, exclude) or _cast_ray(start, start + start.direction_to(aim_point) * near, exclude)):
			start = from + to_aim * minf(0.4, from.distance_to(aim_point) * 0.5)
		var way: Vector3 = _scatter(start.direction_to(aim_point) if start.distance_to(aim_point) > 2.0 else -_muzzle.global_basis.z, spread)
		show_shot(start, start + way * 100.0, false, Vector3.UP, true, exclude)
		fired.emit(start + way * 100.0, false, Vector3.UP)
		return
	if wall:
		show_shot(wall.position, wall.position, true, wall.normal)
		fired.emit(wall.position, true, wall.normal)
		_add_hit(wall.collider, body_point, wall.position)
		_deal_damage()
		return

	var forward: Vector3 = -_muzzle.global_basis.z
	var direction: Vector3 = from.direction_to(aim_point)
	# Цель вплотную или за дулом: стреляем просто вперёд, а не назад.
	if direction.dot(forward) < 0.2:
		direction = forward
	for i in weapon.pellets:
		_shoot_ray(from, _scatter(direction, spread), barrel_tip, exclude, i == 0)
	_deal_damage()
	if _has_hit_robot:
		attack_landed.emit()


## Один луч: пробивает врагов, пока хватает силы, и останавливается у стены.
func _shoot_ray(from: Vector3, direction: Vector3, barrel_tip: Vector3, exclude: Array[RID], is_first: bool) -> void:
	var end: Vector3 = from + direction * weapon.max_range
	var skipped: Array[RID] = exclude.duplicate()
	var hit: Dictionary = {}
	for i in weapon.pierce:
		hit = _cast_ray(from, end, skipped)
		if hit.is_empty():
			break
		_add_hit(hit.collider, from, hit.position)
		if i == weapon.pierce - 1 or hit.collider is EnergyDome or hit.collider is Cover or not hit.collider.has_method("take_damage"):
			end = hit.position
			break
		_spawn_impact(hit.position, hit.normal, direction)
		skipped.append(hit.rid)
	var normal: Vector3 = hit.normal if hit else Vector3.UP
	if weapon.blast_radius > 0.0:
		_blast(end)
	show_shot(barrel_tip, end, not hit.is_empty(), normal, is_first)
	if hit and hit.collider is EnergyDome:
		hit.collider.show_hit(end)
	if hit and (hit.collider is Cover or not hit.collider.has_method("take_damage")) and Impact.is_visible_here():
		Impact.leave_mark(get_tree().current_scene, end, normal, weapon.beam_width)
	if hit and weapon.blast_radius <= 0.0 and (hit.collider is StaticBody3D or hit.collider is CSGShape3D) and not hit.collider.has_method("take_damage"):
		# Пули тоже крошат стены, только медленно.
		get_tree().call_group("map_ruin", "chip_at", end, 0.4, maxi(roundi(weapon.damage), 1))
	fired.emit(end, not hit.is_empty(), normal)


## Взрыв там, куда попал луч: ранит всех рядом, кроме своих и того,
## в кого попали прямо. Чем дальше от центра, тем слабее.
func _blast(center: Vector3) -> void:
	for robot: Robot in get_tree().get_nodes_in_group("enemies"):
		var distance: float = robot.get_aim_point().distance_to(center)
		if robot.team == team or robot in _hits or not robot.health.is_alive() or distance > weapon.blast_radius + 0.5:
			continue
		var hit := Hit.new()
		hit.damage = weapon.damage * weapon.damage_factor * lerpf(1.0, 0.45, distance / (weapon.blast_radius + 0.5))
		hit.point = robot.get_aim_point()
		hit.part = Robot.Part.BLAST
		hit.push = center.direction_to(robot.get_aim_point())
		_hits[robot] = hit
	for cover: Node in get_tree().get_nodes_in_group("covers"):
		if cover is Cover and cover.global_position.distance_to(center) < weapon.blast_radius + 1.0:
			cover.take_damage(roundi(weapon.damage * weapon.ruin))
	for barrel: ExplosiveBarrel in get_tree().get_nodes_in_group("barrels"):
		if barrel not in _hits and barrel.global_position.distance_to(center) < weapon.blast_radius:
			barrel.take_damage(barrel.toughness)
	Team.hurt_others(get_tree(), center, weapon.blast_radius, team, 3, 0, 0)
	get_tree().call_group("map_ruin", "chip_at", center, weapon.blast_radius * 0.8, roundi(weapon.damage * weapon.ruin))


## Снаряд долетел. Пушку за это время могли сменить, поэтому считаем по старой.
func burst_at(center: Vector3, data: WeaponData, target: Object, from: Vector3) -> void:
	var now: WeaponData = weapon
	weapon = data
	_has_hit_robot = false
	if is_instance_valid(target):
		_add_hit(target, from, center)
	_blast(center)
	_deal_damage()
	weapon = now
	if _has_hit_robot:
		attack_landed.emit()


## Отклоняет луч в случайную сторону внутри конуса разброса.
func _scatter(direction: Vector3, spread: float) -> Vector3:
	var angle: float = deg_to_rad(spread)
	if angle <= 0.0:
		return direction
	var side: Vector3 = direction.cross(Vector3.RIGHT if absf(direction.y) > 0.99 else Vector3.UP).normalized()
	side = side.rotated(direction, randf() * TAU)
	return direction.rotated(side, angle * sqrt(randf()))


## Запоминает попадание. Урон наносим в конце выстрела: у дробовика
## много лучей, а число и щелчок нужны одни.
func _add_hit(target: Object, from: Vector3, point: Vector3) -> void:
	if not target.has_method("take_damage") and not _is_foe_structure(target):
		return
	# У робота попадаем в точную форму, а здоровье хранит он сам.
	var victim: Object = target.robot if "robot" in target else target
	var damage: float = weapon.damage
	var is_head: bool = false
	if victim is Robot or (victim is Player and Network.is_bases):
		var zone: Zone = victim.get_zone(from, from.direction_to(point), point)
		damage *= weapon.damage_factor * _get_falloff(from.distance_to(point))
		match zone:
			Zone.HEAD:
				is_head = true
				damage = DEADLY if weapon.head_factor <= 0.0 else damage * weapon.head_factor
			Zone.WEAK_SPOT:
				is_head = true
				damage *= WEAK_SPOT_FACTOR
			Zone.BODY:
				damage *= BODY_FACTOR
		if weapon.is_one_shot and damage < DEADLY and (victim is Player and zone == Zone.BODY or victim is Robot and victim.is_head_deadly):
			damage = DEADLY
	elif not victim is Player:
		damage *= weapon.damage_factor
	var hit: Hit = _hits.get_or_add(victim, Hit.new())
	hit.damage += damage
	hit.is_head = hit.is_head or is_head
	hit.point = point
	hit.push = from.direction_to(point)
	if victim is Robot and not is_head:
		hit.part = victim.get_part(point)


func _get_falloff(distance: float) -> float:
	return lerpf(1.0, weapon.falloff_min, clampf(inverse_lerp(weapon.falloff_start, weapon.falloff_end, distance), 0.0, 1.0))


func _is_foe_structure(target: Object) -> bool:
	return target is Structure and Network.is_bases and target.team != team


## Наносит накопленный за выстрел урон.
func _deal_damage() -> void:
	for victim: Object in _hits:
		_hurt(victim, _hits[victim])
	_hits.clear()


func _hurt(victim: Object, hit: Hit) -> void:
	var is_deadly: bool = hit.damage >= DEADLY
	if victim is Robot and not is_deadly:
		hit.damage *= damage_bonus * team_bonus * (1.0 if victim.is_head_deadly else giant_bonus)
		if boons:
			hit.damage *= boons.get_factor(victim, hit.part, hit.is_head, is_last_shot)
	var is_critical: bool = victim is Robot and not is_deadly and randf() < crit_chance
	if is_critical:
		hit.damage *= crit_power
	# Здоровье целое, поэтому половинки копим до следующего попадания в него же.
	if _rest_owner != victim.get_instance_id():
		_rest_owner = victim.get_instance_id()
		_rest = 0.0
	var damage: int = floori(hit.damage + _rest + 0.001)
	_rest = 0.0 if is_deadly else maxf(hit.damage + _rest - damage, 0.0)

	var life: Health = victim.health if "health" in victim and victim.health is Health else null
	if victim is Player and Network.is_bases and not is_deadly:
		damage = mini(damage, Team.MAX_HERO_HIT)
	if life and is_deadly:
		damage = life.maximum
	var is_kill: bool = life != null and life.is_alive() and life.current <= damage
	if damage > 0:
		if victim is Structure:
			victim.hit_by_player(damage)
		elif victim is Player:
			victim.take_damage(damage, Player.Source.SHOT, owner_title)
		else:
			# Взрыв сначала толкает: тогда и погибший отлетит.
			if hit.part == Robot.Part.BLAST:
				victim.feel_hit(hit.part, hit.push, damage)
			victim.take_damage(damage)
			if victim is Robot and hit.part != Robot.Part.BLAST:
				victim.feel_hit(hit.part, hit.push, damage)
	if victim is Robot:
		_has_hit_robot = true
	if victim is Robot or victim is Player:
		_show_number(victim, hit, damage, is_critical, is_kill)
	hit_confirmed.emit(is_kill, hit.is_head)
	if boons and victim is Robot and damage > 0:
		boons.on_hit(victim, damage, is_kill, hit.is_head)


## Число у места попадания: белое — тело, красное — голова, оранжевое — крит.
func _show_number(victim: Object, hit: Hit, damage: int, is_critical: bool, is_kill: bool) -> void:
	var id: int = victim.get_instance_id()
	var now: float = Time.get_ticks_msec() * 0.001
	for old: int in _numbers.keys():
		if now - _numbers[old][2] > NUMBER_TIME or not is_instance_valid(_numbers[old][0]):
			_numbers.erase(old)
	# Очередь по одному врагу — одно растущее число, а не каша из цифр.
	var is_plain: bool = not is_critical and not hit.is_head
	if is_plain and _numbers.has(id):
		damage += _numbers[id][1]
		_numbers[id][0].queue_free()
	var label := Label3D.new()
	if is_plain:
		_numbers[id] = [label, damage, now]
	else:
		_numbers.erase(id)
	label.text = str(damage)
	label.modulate = Color(1.0, 1.0, 1.0, 0.95)
	label.font_size = 30
	if is_critical:
		label.text = "КРИТ %d" % damage
		label.modulate = Color(1.0, 0.5, 0.1)
		label.font_size = 44
	if hit.is_head:
		label.text = "HEADSHOT" if is_kill else "HEADSHOT %d" % damage
		label.modulate = HEAD_COLOR
		label.font_size = 50
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.fixed_size = true
	# Через оптику картинка крупнее, а число должно остаться прежним.
	var camera: Camera3D = get_viewport().get_camera_3d()
	label.pixel_size = 0.001 * (tan(deg_to_rad(camera.fov * 0.5)) / 0.7 if camera else 1.0)
	label.outline_size = 12
	label.no_depth_test = true
	label.top_level = true
	add_child(label)
	label.global_position = hit.point + Vector3(randf_range(-0.25, 0.25), 0.35, 0.0)
	label.reset_physics_interpolation()
	var tween: Tween = label.create_tween().set_parallel()
	# Число выпрыгивает и садится на место.
	tween.tween_property(label, "scale", Vector3.ONE, 0.16).from(Vector3.ONE * 1.55).set_ease(Tween.EASE_OUT)
	tween.tween_property(label, "global_position:y", label.global_position.y + 0.7, 0.55)
	tween.tween_property(label, "modulate:a", 0.0, 0.55).set_ease(Tween.EASE_IN)
	tween.tween_property(label, "outline_modulate:a", 0.0, 0.55).set_ease(Tween.EASE_IN)
	tween.chain().tween_callback(label.queue_free)


## Показывает выстрел: луч, вспышку у ствола, искры и звук. Урона не наносит.
## with_flash: у дробовика много лучей, а вспышка и звук одни.
## Снаряд запускаем и у стрелка, и у товарищей. Настоящий — только с exclude.
func show_shot(from: Vector3, to: Vector3, has_hit: bool, normal: Vector3, with_flash: bool = true, exclude: Array[RID] = []) -> void:
	if weapon.shell > 0:
		# Конец «луча» здесь — просто направление.
		HeroShell.launch(self, from, from.direction_to(to), not exclude.is_empty(), exclude)
	else:
		_spawn_beam(from, to)
	if with_flash:
		_flash.global_position = from
		_smoke.global_position = from
		_shot_sound.play()
		_heat = minf(_heat + 0.05 + weapon.kick * 0.05, 1.0)
		if not weapon.is_silent:
			$TailSound.play()
			_show_flash()
	if weapon.shell > 0:
		return
	if weapon.blast_radius > 0.0 and with_flash and Impact.is_visible_here():
		Blast.burst(get_tree().current_scene, to, 0.7)
	elif has_hit:
		_spawn_impact(to, normal, from.direction_to(to))


## Невидимый луч: что первым встретится на пути? Пустой словарь — ничего.
func _cast_ray(from: Vector3, to: Vector3, exclude: Array[RID]) -> Dictionary:
	# Свои бойцы и башни не мешают, а в товарища по-прежнему можно попасть.
	return cast_precise(get_world_3d(), from, to, exclude, team) if is_precise else Team.cast_ray(get_world_3d(), from, to, HIT_LAYERS, exclude, team, false)


## Стены, купола и герои — как обычно, а враги — по видимой модели.
static func cast_precise(world: World3D, from: Vector3, to: Vector3, exclude: Array[RID], team_of_shot: int) -> Dictionary:
	var skipped: Array[RID] = exclude.duplicate()
	var hit: Dictionary = Team.cast_ray(world, from, to, HIT_LAYERS, skipped, team_of_shot, false)
	while hit and "robot" in hit.collider:
		skipped.append(hit.rid)
		hit = Team.cast_ray(world, from, to, HIT_LAYERS, skipped, team_of_shot, false)
	var foe: Dictionary = ModelRay.find(Engine.get_main_loop(), from, hit.position if hit else to, team_of_shot, exclude)
	return foe if foe else hit


func _spawn_beam(from: Vector3, to: Vector3) -> void:
	var beam: LaserBeam = LASER_BEAM.instantiate()
	add_child(beam)
	if weapon.beam_material:
		beam.set_look(weapon.beam_material, weapon.beam_width)
	beam.show_between(from, to)


## Искры отскакивают в сторону от луча, а не прямо из стены.
func _spawn_impact(point: Vector3, normal: Vector3, direction: Vector3) -> void:
	var away: Vector3 = (normal + direction.bounce(normal) * 0.6).normalized() if direction.dot(normal) < -0.05 else normal
	Impact.burst(get_tree(), point, away, clampf(weapon.beam_width * (0.6 + weapon.kick * 0.12), 0.6, 1.8))


func _show_flash() -> void:
	if _flash_tween:
		_flash_tween.kill()
	_flash.show()
	$Flash/Mesh.set_instance_shader_parameter("seed", randf() * TAU)
	# Каждая вспышка чуть другая и гаснет плавно.
	$Flash/Mesh.scale = Vector3.ONE * _flash_size * randf_range(0.8, 1.25)
	$Flash/Mesh.set_instance_shader_parameter("fade", 1.0)
	var power: float = 2.0 + minf(weapon.kick, 5.0) * 0.6
	_flash_tween = create_tween().set_parallel()
	_flash_tween.tween_property($Flash/Mesh, "instance_shader_parameters/fade", 0.0, 0.065).from(1.0).set_ease(Tween.EASE_IN)
	_flash_tween.tween_property($Flash/Light, "light_energy", 0.0, 0.09).from(power)
	_flash_tween.chain().tween_callback(_flash.hide)
