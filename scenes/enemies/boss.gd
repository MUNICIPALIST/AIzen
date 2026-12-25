class_name Boss
extends Monster
## Титан — главный враг боя. Падает с неба и дерётся в три фазы:
## 1 — его прикрывает щит, пока целы два генератора на плечах;
## 2 — бьёт ногой, и по земле идёт волна: её надо перепрыгнуть;
## 3 — ярость: водит по полю лазером, от которого спасают укрытия.
## Генераторы и обе пушки можно отстрелить.

## Детали: два генератора щита и две пушки. Место — относительно модели.
## Прочность детали: доля от здоровья титана.
const PART_SHARE: float = 0.09
## Какая часть урона проходит, пока цел хотя бы один генератор.
const SHIELD_FACTOR: float = 0.6
## На какой доле здоровья начинаются вторая и третья фазы.
const PHASES: Array[float] = [0.66, 0.33]
const FLAG_INTRO: int = 1 << 8
const INTRO_TIME: float = 4.2
const FALL_TIME: float = 0.9
const FALL_DELAY: float = 0.9
## Ошеломлён, когда отстрелили деталь или сменилась фаза.
const STUN_TIME: float = 2.2
const WAVE_INTERVAL: float = 7.0
const WAVE_RANGE: float = 26.0
const LASER_INTERVAL: float = 9.0
const LASER_RANGE: float = 42.0
const ROAR: AudioStream = preload("res://assets/audio/boss_roar.wav")
const SHIELD_COLOR := Color(0.3, 0.75, 1.0)
const GUN_COLOR := Color(1.0, 0.5, 0.12)

## Детали: первые две держат щит, остальные две — пушки. Место — относительно модели.
## У других боссов всё это своё, см. Arachna и Dreadnought.
var parts: Array[Vector3] = [Vector3(-2.25, 6.9, 0.2), Vector3(2.25, 6.9, 0.2), Vector3(-2.35, 4.1, -1.6), Vector3(2.35, 4.1, -1.6)]
## Как эти детали называются в модели.
var part_names: Array[String] = ["GenL", "GenR", "GunL", "GunR"]
var part_radius: float = 0.75
var boss_name: String = "ТИТАН"
## Как называется то, что держит щит: для подписи и для крика «разбит».
var shield_word: String = "генераторы"
var shield_shout: String = "ГЕНЕРАТОР РАЗБИТ"
var intro_hint: String = "Сначала отстрели два синих генератора на плечах"
var phase_shouts: Array[String] = ["ФАЗА 2: ПРЫГАЙ ЧЕРЕЗ ВОЛНУ!", "ФАЗА 3: ПРЯЧЬСЯ ОТ ЛАЗЕРА!"]

## Идёт появление: титан ещё не дерётся, и ранить его нельзя.
var _intro_time: float = INTRO_TIME
var _has_shown_intro: bool = false
var _phase: int = 1
var _wave_wait: float = 3.0
var _laser_wait: float = 3.0
var _crush_wait: float = 0.0
var _damage_rest: float = 0.0
var _part_nodes: Array[Node3D] = []
var _is_left_step: bool = false


func _ready() -> void:
	for i in parts.size():
		_add_part(i)
	super()
	health.changed.connect(_check_phase.unbind(2))


func _physics_process(delta: float) -> void:
	if Network.is_host():
		_intro_time -= delta
	elif _motion.net_flags & FLAG_INTRO == 0:
		_intro_time = 0.0
	if not _has_shown_intro and state != State.DEAD:
		_has_shown_intro = true
		if health.current == health.maximum and (Network.is_host() or _motion.net_flags & FLAG_INTRO):
			_show_intro()
	if Network.is_host() and is_ready_to_fight():
		_wave_wait -= delta
		_laser_wait -= delta
		_crush_wait -= delta
		if _crush_wait <= 0.0:
			# Титан не обходит укрытия, а давит их.
			_crush_wait = 0.4
			_crush()
	super(delta)


func _crush() -> void:
	Cover.hurt_all(get_tree(), global_position, 2.2, 1000)


func is_ready_to_fight() -> bool:
	return _intro_time <= 0.0 and state != State.DEAD


func get_phase() -> int:
	return _phase


## Подпись над полоской здоровья.
func get_status() -> String:
	var generators: int = 2 - (broken & 1) - (broken >> 1 & 1)
	if generators > 0:
		return "%s — фаза %d. Щит держат %s: %d" % [boss_name, _phase, shield_word, generators]
	return "%s — фаза %d. Щита нет, бей!" % [boss_name, _phase]


func get_armor() -> float:
	return SHIELD_FACTOR if broken & 3 != 3 else 1.0


func take_damage(amount: int) -> void:
	if Network.is_host():
		if _intro_time > 0.0:
			return
		_damage_rest += amount * get_armor()
		amount = floori(_damage_rest + 0.001)
		_damage_rest = maxf(_damage_rest - amount, 0.0)
	super(amount)


func _get_flags(is_warning: bool) -> int:
	return super(is_warning) | (FLAG_INTRO if _intro_time > 0.0 else 0)


func _think(delta: float) -> void:
	if _intro_time > 0.0:
		_move(Vector3.ZERO, delta)
		return
	_use_powers(delta)
	super(delta)


## Особые удары по фазам. У каждого босса свои.
func _use_powers(_delta: float) -> void:
	if _phase >= 2 and _wave_wait <= 0.0:
		_wave_wait = WAVE_INTERVAL / Difficulty.get_value("rate")
		if _find_victim(WAVE_RANGE):
			_stagger_time = 0.6
			_launch_wave.rpc(global_position, _get_power(3))
	if _phase >= 3 and _laser_wait <= 0.0:
		var victim: Player = _find_victim(LASER_RANGE)
		_laser_wait = LASER_INTERVAL / Difficulty.get_value("rate") if victim else 1.0
		if victim:
			_stagger_time = BossLaser.WARNING + BossLaser.SWEEP
			_launch_laser.rpc(victim.global_position, [-1.0, 1.0].pick_random(), _get_power(2))


func _get_power(value: int) -> int:
	return maxi(roundi(value * Difficulty.get_value("damage")), 1)


func _find_victim(distance: float) -> Player:
	var best: Player = null
	for hero: Player in get_tree().get_nodes_in_group("player"):
		var away: float = hero.global_position.distance_to(global_position)
		if hero.team != team and hero.health.is_alive() and not hero.is_hidden and away < distance:
			best = hero
			distance = away
	return best


@rpc("authority", "call_local", "reliable")
func _launch_wave(point: Vector3, power: int) -> void:
	_play_once("Hit")
	ShockWave.start(get_parent(), point, WAVE_RANGE, power, team, get_title())


@rpc("authority", "call_local", "reliable")
func _launch_laser(point: Vector3, side: float, power: int) -> void:
	var laser := BossLaser.new()
	_muzzle.add_child(laser)
	laser.start(self, point, side, power)
	_charge_sound.play()


# --- Детали ---

func get_part(point: Vector3) -> int:
	for i in parts.size():
		if not broken >> i & 1 and point.distance_to(_visual.global_transform * parts[i]) < part_radius + 0.25:
			return Part.BOSS_PARTS + i
	return super(point)


func get_zone(from: Vector3, direction: Vector3, point: Vector3) -> Blaster.Zone:
	return Blaster.Zone.BODY if get_part(point) >= Part.BOSS_PARTS else super(from, direction, point)


func _hurt_part(part: int, amount: int) -> void:
	var index: int = part - Part.BOSS_PARTS
	if index < 0 or index >= parts.size() or broken >> index & 1 or _intro_time > 0.0:
		return
	_parts_damage[part] = _parts_damage.get(part, 0.0) + amount
	if _parts_damage[part] >= health.maximum * PART_SHARE:
		_show_broken(broken | 1 << index)
		_stun()


func _stun() -> void:
	_stagger_time = STUN_TIME
	_attack_timer = maxf(_attack_timer, STUN_TIME)


func _show_broken(bits: int) -> void:
	var fresh: int = bits & ~broken
	broken = bits
	bolts = 4 - 2 * (broken >> 2 & 1) - 2 * (broken >> 3 & 1)
	for i in parts.size():
		if fresh >> i & 1 == 0:
			continue
		_part_nodes[i].hide()
		$Visual/Hitbox.get_node("Part%d" % i).set_deferred("disabled", true)
		var point: Vector3 = _visual.global_transform * parts[i]
		Blast.burst(get_parent(), point, 0.9)
		Debris.throw_plates(get_parent(), point, 6, 2.0, Color(0.5, 0.5, 0.55), Vector3.UP * 3.0)
		_play_once("Hit")
		if broken & 3 == 3 and i < 2:
			_announce("ЩИТ БОССА СБИТ!")
		else:
			_announce(shield_shout if i < 2 else "ПУШКА СБИТА")


## Хитбокс детали. Сама она — часть модели, отстрелили — исчезает.
func _add_part(index: int) -> void:
	var shape := CollisionShape3D.new()
	shape.name = "Part%d" % index
	var ball := SphereShape3D.new()
	ball.radius = part_radius
	shape.shape = ball
	shape.position = parts[index]
	$Visual/Hitbox.add_child(shape)
	var node: MeshInstance3D = $Visual/Model.find_child(part_names[index], true, false)
	_part_nodes.append(node)
	if index < 2 and Network.mode != Network.Mode.SERVER:
		# Генераторы щита светятся голубым: их видно издалека.
		var last: int = node.mesh.get_surface_count() - 1
		var light: BaseMaterial3D = node.mesh.surface_get_material(last).duplicate()
		light.albedo_color = SHIELD_COLOR * 0.4
		light.emission = SHIELD_COLOR
		node.set_surface_override_material(last, light)


## Шаг слышен и виден тогда, когда ступня касается земли в анимации.
func _stomp(_delta: float) -> void:
	if _player.current_animation != walk_clip:
		return
	var is_left: bool = _player.current_animation_position < _player.current_animation_length * 0.5
	if is_left == _is_left_step:
		return
	_is_left_step = is_left
	GroundMarks.add_step(self, global_position + _visual.global_basis.x.normalized() * (-1.0 if is_left else 1.0) + -_visual.global_basis.z.normalized(), _visual.global_rotation.y, 5.0)
	CameraShake.add(get_viewport().get_camera_3d(), global_position, 0.5)


# --- Появление, фазы и гибель ---

## Титан падает с неба прямо в снег.
func _show_intro() -> void:
	_visual.position.y = 60.0
	_visual.reset_physics_interpolation()
	DangerZone.show_at(get_parent(), global_position, 6.0, FALL_DELAY + FALL_TIME)
	var tween: Tween = create_tween()
	tween.tween_interval(FALL_DELAY)
	tween.tween_property(_visual, "position:y", 0.0, FALL_TIME).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tween.tween_callback(_land)
	tween.tween_interval(0.8)
	tween.tween_callback(_roar)


func _land() -> void:
	Blast.burst(get_parent(), global_position, 3.4)
	Debris.throw_plates(get_parent(), global_position, 12, 1.6, Color(0.75, 0.8, 0.9), Vector3.UP * 5.0)
	CameraShake.add(get_viewport().get_camera_3d(), global_position, 1.0)


func _roar() -> void:
	_play_once("Look")
	if Network.mode == Network.Mode.SERVER:
		return
	var sound := AudioStreamPlayer3D.new()
	sound.stream = ROAR
	sound.bus = &"SFX"
	sound.unit_size = 25.0
	sound.max_distance = 200.0
	add_child(sound)
	sound.global_position = get_aim_point()
	sound.play()
	sound.finished.connect(sound.queue_free)
	CameraShake.add(get_viewport().get_camera_3d(), global_position, 0.7)


## Здоровье приходит всем, поэтому фазу каждый компьютер считает сам.
func _check_phase() -> void:
	var share: float = float(health.current) / health.maximum
	var now: int = 1 + int(share <= PHASES[0]) + int(share <= PHASES[1])
	if now <= _phase or not health.is_alive():
		return
	_phase = now
	_roar()
	Debris.throw_plates(get_parent(), get_aim_point(), 10, 2.4, Color(0.5, 0.2, 0.18), Vector3.UP * 4.0)
	_announce(phase_shouts[_phase - 2])
	if _phase == 3:
		_rest_color = Color(1.0, 0.12, 0.02, 0.22)
		_flash_material.albedo_color = _rest_color
	if Network.is_host():
		walk_speed *= 1.2
		_stun()
		_wave_wait = STUN_TIME + 0.5
		_laser_wait = STUN_TIME + 1.0
		_help_time = STUN_TIME


func _announce(text: String) -> void:
	get_tree().call_group("player_ui", "show_big", text)


## Взрывы по всему корпусу, и только потом последний, самый большой.
func _show_death() -> void:
	_player.play("TurnOff", 0.05, 0.7)
	for i in 6:
		var point: Vector3 = get_aim_point() + Vector3(randf_range(-2.8, 2.8), randf_range(-1.5, 1.5), randf_range(-1.8, 1.8))
		Blast.burst(get_parent(), point, randf_range(0.8, 1.5))
		await get_tree().create_timer(0.2, false).timeout
	_visual.hide()
	Debris.throw_plates(get_parent(), get_aim_point(), 16, 3.0, Color(0.4, 0.2, 0.18), Vector3.UP * 5.0)
	Blast.burst(get_parent(), global_position + Vector3.UP * 2.0, 4.5)
