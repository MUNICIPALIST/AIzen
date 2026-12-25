class_name HomingRocket
extends Node3D
## Ракета с наведением: взлетает, разворачивается к цели и догоняет её.
## Ею стреляют и ракетная башня, и летающий босс.

const RADIUS: float = 2.6
const LIFE_TIME: float = 6.0
const START_SPEED: float = 9.0
const MAX_SPEED: float = 30.0

## Ранит ли взрыв. У остальных игроков та же ракета летит только для вида.
var is_real: bool = true
var team: int = Team.BLUE
var damage: int = 5
var radius: float = RADIUS
## Больше нуля — ракета врага: ранит героев и башни.
var hero_damage: int = 0
var shooter_title: String = "Ракета"
## За кем гонимся. Если цели нет — летим в точку.
var target: Node3D
var point: Vector3
## Как быстро ракета поворачивает, радиан в секунду. От медленной можно увернуться.
var agility: float = 5.0
var top_speed: float = MAX_SPEED

static var _body: Mesh
static var _fire: Mesh

var _way: Vector3 = Vector3.UP
var _speed: float = START_SPEED
var _time: float = 0.0
var _wait: float = 0.0


func _ready() -> void:
	if Network.mode == Network.Mode.SERVER:
		return
	if _body == null:
		_make_meshes()
	for item: Array in [[_body, Vector3.ZERO], [_fire, Vector3(0, 0, 0.42)]]:
		var mesh := MeshInstance3D.new()
		mesh.mesh = item[0]
		mesh.position = item[1]
		mesh.rotation.x = -PI / 2
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mesh)
	hide()


static func _make_meshes() -> void:
	var skin := StandardMaterial3D.new()
	skin.albedo_color = Color(0.75, 0.76, 0.78)
	skin.metallic = 0.4
	skin.roughness = 0.5
	var body := CylinderMesh.new()
	body.top_radius = 0.02
	body.bottom_radius = 0.075
	body.height = 0.62
	body.radial_segments = 10
	body.material = skin
	_body = body
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow.albedo_color = Color(5.0, 2.2, 0.6)
	var fire := CylinderMesh.new()
	fire.top_radius = 0.07
	fire.bottom_radius = 0.0
	fire.height = 0.7
	fire.radial_segments = 8
	fire.material = glow
	_fire = fire


func launch(from: Vector3, way: Vector3, wait: float = 0.0) -> void:
	global_position = from
	_way = way
	_wait = wait
	reset_physics_interpolation()


func _physics_process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	if not visible:
		show()
	_time += delta
	if is_instance_valid(target) and target.health.is_alive():
		point = target.get_aim_point()
	_speed = minf(_speed + 26.0 * delta, top_speed)
	var to: Vector3 = point - global_position
	# Сначала летим куда вытолкнули, потом всё круче поворачиваем к цели.
	if _time > 0.22 and to.length() > 0.05:
		var angle: float = _way.angle_to(to)
		if angle > 0.001:
			var turn: float = minf(agility * (1.0 + _time * 1.2) * delta / angle, 1.0)
			var next: Vector3 = _way.slerp(to.normalized(), turn) if angle < PI - 0.01 else (_way + Vector3(0.1, 0, 0.1)).normalized()
			_way = next.normalized()
	var step: Vector3 = _way * _speed * delta
	var hit: Dictionary = Team.cast_ray(get_world_3d(), global_position, global_position + step, 1 if _time < 0.35 else 5 | (8 if hero_damage > 0 or Network.is_bases else 0), [], team)
	if hit and _time < 0.35 and hit.collider is Structure:
		hit = {}
	global_position += step
	if _way.length() > 0.1:
		look_at(global_position + _way, Vector3.RIGHT if absf(_way.y) > 0.99 else Vector3.UP)
	if hit or to.length() < _speed * delta + 0.6 or _time > LIFE_TIME:
		if hit and hit.collider is EnergyDome:
			hit.collider.show_hit(hit.position)
			hit.position += hit.normal * 0.2
		_explode(hit.position if hit else global_position)


func _explode(place: Vector3) -> void:
	set_physics_process(false)
	if is_real:
		for node: Node in get_tree().get_nodes_in_group("enemies"):
			var robot := node as Robot
			if robot and robot.team != team and robot.health.is_alive() and not EnergyDome.is_covered(get_tree(), place, robot.get_aim_point(), team) and robot.get_aim_point().distance_to(place) < radius + (1.5 if not robot.is_head_deadly else 0.0):
				robot.take_damage(damage)
		if hero_damage > 0:
			Team.hurt_by_mob(get_tree(), place, radius, team, hero_damage, shooter_title)
		else:
			Team.hurt_others(get_tree(), place, radius, team, 2, damage, damage)
		Cover.hurt_all(get_tree(), place, radius * 0.7, maxi(damage, hero_damage * 5))
	Blast.burst(get_parent(), place, 0.55)
	queue_free()
