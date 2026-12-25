class_name SniperShot
extends Node3D
## Один выстрел снайпера: красный луч ведёт героя, в конце замирает и белеет,
## и через мгновение по этой линии бьёт настоящий выстрел.
## Попал ли в героя, решает его собственный компьютер.

const AIM_TIME: float = 1.9
## Последние доли секунды луч уже не следит за героем: пора уворачиваться.
const LOCK_TIME: float = 0.42
const MAX_RANGE: float = 90.0
const FADE_TIME: float = 0.35
const SOUND: AudioStream = preload("res://assets/audio/weapon_judge.wav")
const RED := Color(1.0, 0.06, 0.03)

## Тип общий, а не Sniper: иначе два скрипта ждали бы друг друга при загрузке.
var _sniper: Robot
var _victim: Player
var _power: int
var _point: Vector3
var _time: float = 0.0
var _is_fired: bool = false
var _beam: MeshInstance3D
var _glint: MeshInstance3D
var _material: StandardMaterial3D


func start(sniper: Robot, victim: Player, power: int) -> void:
	_sniper = sniper
	_victim = victim
	_power = power
	_point = victim.get_aim_point()
	top_level = true
	if victim.is_local:
		victim.feel_threat(sniper.get_aim_point())
		get_tree().call_group("player_ui", "show_news", "СНАЙПЕР ЦЕЛИТСЯ! В УКРЫТИЕ!", Color(1.0, 0.35, 0.25))
	if Network.mode != Network.Mode.SERVER:
		_create_look()


func _create_look() -> void:
	_material = StandardMaterial3D.new()
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_material.disable_fog = true
	var tube := CylinderMesh.new()
	tube.top_radius = 1.0
	tube.bottom_radius = 1.0
	tube.height = 1.0
	tube.radial_segments = 8
	tube.material = _material
	_beam = _add_mesh(tube)
	# Блик оптики: его видно издалека, даже если луч смотрит прямо на нас.
	var gradient := Gradient.new()
	gradient.colors = [Color.WHITE, Color(1.0, 0.25, 0.15, 0.55), Color(1.0, 0.0, 0.0, 0.0)]
	gradient.offsets = [0.0, 0.18, 1.0]
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	var light := StandardMaterial3D.new()
	light.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	light.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	light.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	light.billboard_keep_scale = true
	light.albedo_texture = texture
	light.disable_fog = true
	var quad := QuadMesh.new()
	quad.material = light
	_glint = _add_mesh(quad)


func _add_mesh(mesh: Mesh) -> MeshInstance3D:
	var item := MeshInstance3D.new()
	item.mesh = mesh
	item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	item.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(item)
	return item


func _physics_process(delta: float) -> void:
	_time += delta
	if _is_fired:
		_fade()
		return
	if not is_instance_valid(_sniper) or not _sniper.health.is_alive():
		queue_free()
		return
	var is_locked: bool = _time > AIM_TIME - LOCK_TIME
	if not is_locked and is_instance_valid(_victim) and not _victim.is_hidden:
		_point = _point.lerp(_victim.get_aim_point(), 1.0 - exp(-14.0 * delta))
	var from: Vector3 = _sniper.call("get_barrel_tip")
	var end: Vector3 = from + from.direction_to(_point) * MAX_RANGE
	var hit: Dictionary = Team.cast_ray(get_world_3d(), from, end, 1 | 8, [], _sniper.team)
	if hit:
		end = hit.position
	if _beam:
		var is_white: bool = is_locked and fmod(_time, 0.1) < 0.05
		_material.albedo_color = Color(Color.WHITE if is_white else RED * 2.0, 0.9 if is_locked else 0.25 + 0.4 * _time / AIM_TIME)
		_stretch(from, end, 0.035 if is_locked else 0.018)
		_glint.global_position = from
		var camera: Camera3D = get_viewport().get_camera_3d()
		var size: float = 0.8 + 1.4 * _time / AIM_TIME
		# Вдали блик крупнее, чтобы его было видно с любого расстояния.
		_glint.scale = Vector3.ONE * size * (maxf(camera.global_position.distance_to(from) / 18.0, 0.6) if camera else 1.0)
	if _time >= AIM_TIME:
		_fire(from, end, hit)


func _stretch(from: Vector3, end: Vector3, width: float) -> void:
	var length: float = maxf(from.distance_to(end), 0.1)
	_beam.global_position = from.lerp(end, 0.5)
	_beam.global_basis = Basis(Quaternion(Vector3.UP, from.direction_to(end))) * Basis.from_scale(Vector3(width, length, width))


func _fire(from: Vector3, end: Vector3, hit: Dictionary) -> void:
	_is_fired = true
	_time = 0.0
	_sniper.call("kick")
	if _beam:
		_stretch(from, end, 0.09)
		_glint.scale *= 1.8
		_play_sound(from)
		CameraShake.add(get_viewport().get_camera_3d(), end, 0.45)
		if hit and not hit.collider is Player:
			var impact: Impact = RobotBolt.IMPACT.instantiate()
			get_parent().add_child(impact)
			impact.play(end, hit.normal)
	if hit.is_empty():
		return
	if hit.collider is Player:
		if hit.collider.is_local:
			hit.collider.feel_threat(from)
			hit.collider.take_damage(_power, Player.Source.SHOT, _sniper.get_title())
	elif hit.collider is EnergyDome:
		hit.collider.show_hit(end)
		if Network.is_host():
			hit.collider.absorb(_power)
	elif not Network.is_host():
		return
	elif hit.collider is Cover:
		hit.collider.take_damage(_power * 4)
	elif hit.collider is Structure and hit.collider.team != _sniper.team:
		hit.collider.take_robot_damage(_power)


func _play_sound(from: Vector3) -> void:
	var sound := AudioStreamPlayer3D.new()
	sound.stream = SOUND
	sound.bus = &"SFX"
	sound.unit_size = 22.0
	sound.max_distance = 160.0
	sound.pitch_scale = 0.8
	get_parent().add_child(sound)
	sound.global_position = from
	sound.play()
	sound.finished.connect(sound.queue_free)


## След выстрела гаснет.
func _fade() -> void:
	if _time >= FADE_TIME or _beam == null:
		queue_free()
		return
	var left: float = 1.0 - _time / FADE_TIME
	_material.albedo_color = Color(Color(1.0, 0.5, 0.35) * 2.0, left)
	_glint.scale *= 0.85
