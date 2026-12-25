class_name BossLaser
extends Node3D
## Лазер титана: сначала тонкая линия-предупреждение, потом толстый луч
## медленно идёт через то место, где стоял герой. Стены и укрытия его держат.

const WARNING: float = 1.1
const SWEEP: float = 2.6
## Насколько широко водит, в радианах в каждую сторону.
const SPREAD: float = 0.6
const MAX_RANGE: float = 60.0
## Как близко к лучу уже больно и как часто.
const RADIUS: float = 0.7
const TICK: float = 0.35

var _boss: Boss
var _point: Vector3
var _side: float
var _power: int
var _time: float = 0.0
var _tick: float = 0.0
var _hero_wait: float = 0.0
var _beam: MeshInstance3D
var _core: MeshInstance3D


func start(boss: Boss, point: Vector3, side: float, power: int) -> void:
	_boss = boss
	# Целимся чуть ниже груди: пригнувшись, от луча не уйти.
	_point = point + Vector3.UP * 0.7
	_side = side
	_power = power
	top_level = true
	if Network.mode != Network.Mode.SERVER:
		_beam = _create_beam(0.32, Color(1.0, 0.12, 0.05), 0.55)
		_core = _create_beam(0.12, Color(1.0, 0.8, 0.6), 1.0)


func _create_beam(radius: float, color: Color, alpha: float) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = 1.0
	mesh.radial_segments = 10
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.albedo_color = Color(color * 2.5, alpha)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mesh.material = material
	var item := MeshInstance3D.new()
	item.mesh = mesh
	item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	item.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(item)
	return item


func _physics_process(delta: float) -> void:
	_time += delta
	if _time > WARNING + SWEEP or not _boss.health.is_alive():
		queue_free()
		return
	var from: Vector3 = get_parent().global_position
	var is_hot: bool = _time > WARNING
	var turn: float = lerpf(-SPREAD, SPREAD, clampf((_time - WARNING) / SWEEP, 0.0, 1.0)) * _side
	var way: Vector3 = from.direction_to(_point).rotated(Vector3.UP, turn)
	var hit: Dictionary = Team.cast_ray(get_world_3d(), from, from + way * MAX_RANGE, 1, [], _boss.team)
	var end: Vector3 = hit.position if hit else from + way * MAX_RANGE
	# Луч упирается в землю у ног героя, но метёт и дальше неё: иначе его легко переждать.
	if _beam:
		_beam.visible = is_hot
		var width: float = randf_range(0.85, 1.15) if is_hot else 0.25
		for item: MeshInstance3D in [_beam, _core]:
			var length: float = maxf(from.distance_to(end), 0.1)
			item.global_position = from.lerp(end, 0.5)
			item.global_basis = Basis(Quaternion(Vector3.UP, from.direction_to(end))) * Basis.from_scale(Vector3(width, length, width))
	if not is_hot:
		return
	_burn_hero(from, end, delta)
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = TICK
	if Impact.is_visible_here() and hit and not hit.collider is EnergyDome:
		Impact.leave_mark(get_tree().current_scene, end, hit.normal, 2.2)
		CameraShake.add(get_viewport().get_camera_3d(), end, 0.15)
	if hit and hit.collider is EnergyDome:
		hit.collider.show_hit(end)
	if hit and Network.is_host():
		if hit.collider is EnergyDome:
			hit.collider.absorb(_power)
		elif hit.collider is Cover:
			hit.collider.take_damage(_power * 4)
		elif hit.collider is Structure and hit.collider.team != _boss.team:
			hit.collider.take_robot_damage(_power)
		else:
			# Луч режет стены.
			get_tree().call_group("map_ruin", "hurt_at", end, 1.4, 40)


## Героя проверяем каждый кадр: луч метёт быстро и мог бы проскочить.
func _burn_hero(from: Vector3, end: Vector3, delta: float) -> void:
	_hero_wait -= delta
	var hero: Player = Player.find_local(get_tree())
	if hero == null or _hero_wait > 0.0 or hero.team == _boss.team or not hero.health.is_alive():
		return
	var chest: Vector3 = hero.get_aim_point()
	if Geometry3D.get_closest_point_to_segment(chest, from, end).distance_to(chest) < RADIUS and not EnergyDome.is_covered(get_tree(), from, chest, _boss.team):
		hero.take_damage(_power, Player.Source.SHOT, _boss.get_title())
		_hero_wait = TICK * 2.0
