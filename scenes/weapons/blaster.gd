class_name Blaster
extends Node3D
## Бластер: выпускает мгновенный луч и показывает лазер, вспышку и искры.
## Куда стрелять, решает тот, кто держит оружие.

## Выстрел сделан: куда попал луч. Нужно, чтобы показать его другим игрокам.
signal fired(to: Vector3, has_hit: bool, normal: Vector3)
## Луч попал во врага. is_kill — этот выстрел его добил.
signal hit_confirmed(is_kill: bool)
## Выстрел задел хотя бы одного моба: один раз, даже если лучей много.
signal attack_landed

## Чем стреляем. Сам бластер описан в data/blaster.tres.
@export var weapon: WeaponData
## Во сколько раз быстрее обычного стреляет любое оружие (улучшение из магазина).
@export var fire_speed: float = 1.0

## Критический удар: вероятность и во сколько раз он сильнее.
var crit_chance: float = 0.0
var crit_power: float = 2.0
## Команда того, кто держит оружие.
var team: int = Team.BLUE

const LASER_BEAM: PackedScene = preload("res://scenes/weapons/laser_beam.tscn")
const IMPACT: PackedScene = preload("res://scenes/weapons/impact.tscn")
## Стены (слой 1), точный хитбокс роботов (слой 3) и герои (слой 4): по своим
## тоже можно попасть. Слой 2 нужен роботам только для ходьбы: он круглый
## и шире модели, по нему не стреляем.
const HIT_LAYERS: int = 1 | 4 | 8

var _cooldown: float = 0.0
var _has_hit_robot: bool = false
var _flash_tween: Tween

@onready var _muzzle: Marker3D = $Muzzle
@onready var _flash: Node3D = $Flash
@onready var _shot_sound: AudioStreamPlayer3D = $ShotSound


func _ready() -> void:
	_flash.hide()


func _physics_process(delta: float) -> void:
	_cooldown -= delta


## Глазами героя вспышка совсем рядом и заслоняла бы цель, поэтому её уменьшаем.
func set_flash_size(size: float) -> void:
	$Flash/Mesh.scale = Vector3.ONE * size


func set_weapon(value: WeaponData) -> void:
	weapon = value
	_cooldown = 0.25
	$Flash/Light.light_color = weapon.flash_color
	$Flash/Mesh.material_override = weapon.beam_material
	if weapon.sound:
		var randomizer := AudioStreamRandomizer.new()
		randomizer.random_pitch = 1.08
		randomizer.add_stream(0, weapon.sound)
		_shot_sound.stream = randomizer
	_shot_sound.volume_db = weapon.volume_db


func can_shoot() -> bool:
	return _cooldown <= 0.0


## Стреляет из дула в точку aim_point.
## body_point: точка внутри стрелка, exclude: в кого луч не попадает (сам стрелок).
## is_aiming: с прицелом разброс меньше.
## barrel_tip: откуда рисовать лазер и вспышку. Рука качается на бегу, поэтому
## попадание считаем от неподвижной точки Muzzle, а рисуем от настоящего ствола.
func shoot(aim_point: Vector3, body_point: Vector3, barrel_tip: Vector3, exclude: Array[RID], is_aiming: bool = false) -> void:
	_cooldown = weapon.fire_interval / fire_speed
	_has_hit_robot = false
	var from: Vector3 = _muzzle.global_position

	# Если дуло просунулось сквозь стену, выстрел должен попасть в эту стену.
	var wall: Dictionary = _cast_ray(body_point, from, exclude)
	if wall:
		show_shot(wall.position, wall.position, true, wall.normal)
		fired.emit(wall.position, true, wall.normal)
		_deal_damage(wall.collider)
		return

	var forward: Vector3 = -_muzzle.global_basis.z
	var direction: Vector3 = from.direction_to(aim_point)
	# Цель вплотную или за дулом: стреляем просто вперёд, а не назад.
	if direction.dot(forward) < 0.2:
		direction = forward
	for i in weapon.pellets:
		_shoot_ray(from, _scatter(direction, is_aiming), barrel_tip, exclude, i == 0)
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
		_deal_damage(hit.collider)
		if i == weapon.pierce - 1 or not hit.collider.has_method("take_damage"):
			end = hit.position
			break
		_spawn_impact(hit.position, hit.normal)
		skipped.append(hit.rid)
	var normal: Vector3 = hit.normal if hit else Vector3.UP
	show_shot(barrel_tip, end, not hit.is_empty(), normal, is_first)
	fired.emit(end, not hit.is_empty(), normal)


## Отклоняет луч в случайную сторону внутри конуса разброса.
func _scatter(direction: Vector3, is_aiming: bool) -> Vector3:
	var angle: float = deg_to_rad(weapon.aim_spread if is_aiming else weapon.spread)
	if angle <= 0.0:
		return direction
	var side: Vector3 = direction.cross(Vector3.RIGHT if absf(direction.y) > 0.99 else Vector3.UP).normalized()
	side = side.rotated(direction, randf() * TAU)
	return direction.rotated(side, angle * sqrt(randf()))


## Урон получает любой объект, у которого есть метод take_damage.
func _deal_damage(target: Object) -> void:
	if target is Structure and Network.is_bases and target.team != team:
		target.hit_by_player(weapon.damage)
		hit_confirmed.emit(target.health.is_alive() and target.health.current <= weapon.damage)
		return
	if not target.has_method("take_damage"):
		return
	# У робота попадаем в точную форму, а здоровье хранит он сам.
	var owner_node: Object = target.robot if "robot" in target else target
	var life: Health = owner_node.health if "health" in owner_node and owner_node.health is Health else null
	var damage: int = weapon.damage
	if owner_node is Robot:
		_has_hit_robot = true
		if randf() < crit_chance:
			# Урон целый: половинку округляем случайно, в среднем выходит честно.
			damage = floori(weapon.damage * crit_power + randf())
			_show_crit(owner_node, damage)
	var is_kill: bool = life != null and life.is_alive() and life.current <= damage
	if target is Player:
		if Network.is_bases:
			damage = mini(damage, Team.MAX_HERO_HIT)
			is_kill = life.is_alive() and life.current <= damage
		target.take_damage(damage, Player.Source.SHOT)
	else:
		target.take_damage(damage)
	hit_confirmed.emit(is_kill)


## Оранжевое число над мобом.
func _show_crit(robot: Robot, damage: int) -> void:
	var label := Label3D.new()
	label.text = "КРИТ %d" % damage
	label.modulate = Color(1.0, 0.5, 0.1)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.fixed_size = true
	label.pixel_size = 0.001
	label.font_size = 44
	label.outline_size = 12
	label.no_depth_test = true
	label.top_level = true
	add_child(label)
	label.global_position = robot.get_aim_point() + Vector3(randf_range(-0.4, 0.4), 0.6, 0.0)
	label.reset_physics_interpolation()
	var tween: Tween = label.create_tween().set_parallel()
	tween.tween_property(label, "global_position:y", label.global_position.y + 0.9, 0.55)
	tween.tween_property(label, "modulate:a", 0.0, 0.55).set_ease(Tween.EASE_IN)
	tween.chain().tween_callback(label.queue_free)


## Показывает выстрел: луч, вспышку у ствола, искры и звук. Урона не наносит.
## with_flash: у дробовика много лучей, а вспышка и звук одни.
func show_shot(from: Vector3, to: Vector3, has_hit: bool, normal: Vector3, with_flash: bool = true) -> void:
	_spawn_beam(from, to)
	if with_flash:
		_flash.global_position = from
		_shot_sound.play()
		_show_flash()
	if has_hit:
		_spawn_impact(to, normal)


## Невидимый луч: что первым встретится на пути? Пустой словарь — ничего.
func _cast_ray(from: Vector3, to: Vector3, exclude: Array[RID]) -> Dictionary:
	# Свои бойцы и башни не мешают, а в товарища по-прежнему можно попасть.
	return Team.cast_ray(get_world_3d(), from, to, HIT_LAYERS, exclude, team, false)


func _spawn_beam(from: Vector3, to: Vector3) -> void:
	var beam: LaserBeam = LASER_BEAM.instantiate()
	add_child(beam)
	if weapon.beam_material:
		beam.set_look(weapon.beam_material, weapon.beam_width)
	beam.show_between(from, to)


func _spawn_impact(point: Vector3, normal: Vector3) -> void:
	var impact: Impact = IMPACT.instantiate()
	add_child(impact)
	impact.play(point, normal)


func _show_flash() -> void:
	if _flash_tween:
		_flash_tween.kill()
	_flash.show()
	_flash.rotation.z = randf() * TAU
	_flash_tween = create_tween()
	_flash_tween.tween_interval(0.05)
	_flash_tween.tween_callback(_flash.hide)
