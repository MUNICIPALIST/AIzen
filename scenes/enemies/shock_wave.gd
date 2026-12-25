class_name ShockWave
extends MeshInstance3D
## Волна по земле от удара титана. Ранит тех, кто на земле: надо подпрыгнуть.
## Попал ли в героя, решает его собственный компьютер, как и с зарядами.

const SPEED: float = 13.0
## Толщина опасной полосы и высота, на которой волна уже не достаёт.
const WIDTH: float = 0.7
const SAFE_HEIGHT: float = 0.45
const SHADER: Shader = preload("res://scenes/enemies/shock_wave.gdshader")

var _radius: float = 1.0
var _range: float
var _power: int
var _team: int
var _title: String
var _has_hit: bool = false


static func start(parent: Node, point: Vector3, distance: float, power: int, team: int, title: String) -> void:
	if Network.mode == Network.Mode.SERVER:
		return
	var wave := ShockWave.new()
	wave._range = distance
	wave._power = power
	wave._team = team
	wave._title = title
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = 1.0
	cylinder.bottom_radius = 1.0
	cylinder.height = 0.9
	cylinder.cap_top = false
	cylinder.cap_bottom = false
	cylinder.radial_segments = 64
	wave.mesh = cylinder
	var material := ShaderMaterial.new()
	material.shader = SHADER
	wave.material_override = material
	wave.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(wave)
	wave.global_position = point + Vector3.UP * 0.45
	wave.reset_physics_interpolation()
	CameraShake.add(wave.get_viewport().get_camera_3d(), point, 0.8)
	Blast.burst(parent, point, 1.3)


func _physics_process(delta: float) -> void:
	_radius += SPEED * delta
	scale = Vector3(_radius, 1.0, _radius)
	material_override.set_shader_parameter("fade", 1.0 - smoothstep(_range * 0.7, _range, _radius))
	if _radius >= _range:
		queue_free()
	var hero: Player = Player.find_local(get_tree())
	if _has_hit or hero == null or hero.team == _team or not hero.health.is_alive():
		return
	var way: Vector3 = hero.global_position - global_position
	var height: float = way.y + 0.45
	if absf(Vector2(way.x, way.z).length() - _radius) < WIDTH and height > -1.0 and height < SAFE_HEIGHT and not EnergyDome.is_covered(get_tree(), global_position, hero.get_aim_point(), _team):
		_has_hit = true
		hero.take_damage(_power, Player.Source.OTHER, _title)
