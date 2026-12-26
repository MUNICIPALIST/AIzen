class_name CabinLift
extends Node3D
## Луч у стены базы: поднимает героя в рубку через окно. Кнопок не нужно,
## достаточно встать на площадку. Каждый двигает своего героя сам, поэтому
## сети здесь нет. Спуститься можно, выпрыгнув в любое окно.

const MODEL: PackedScene = preload("res://assets/models/gadgets/jump_pad.glb")
const RADIUS: float = 1.0
## Насколько далеко от середины базы: дальше самой широкой стены.
const AWAY: float = 8.05

var bridge: Node3D
var team: int = 0

var _beam := MeshInstance3D.new()
var _has_left: bool = true


## turn — напротив какого окна стоит луч, в радианах.
static func create(owner_bridge: Node3D, turn: float) -> CabinLift:
	var lift := CabinLift.new()
	lift.bridge = owner_bridge
	lift.team = owner_bridge.get_team()
	lift.rotation.y = turn
	return lift


func _ready() -> void:
	add_to_group("gadgets")
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var size: float = bridge.town.get_scale_factor()
	position = basis * Vector3(0.0, 0.0, -AWAY * size)
	var pad: Node3D = MODEL.instantiate()
	pad.scale = Vector3.ONE * size
	add_child(pad)
	var ramp := GradientTexture2D.new()
	ramp.gradient = Gradient.new()
	ramp.gradient.set_color(0, Color(1, 1, 1, 0.0))
	ramp.gradient.set_color(1, Color(1, 1, 1, 0.5))
	ramp.fill_to = Vector2(0, 1)
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow.cull_mode = BaseMaterial3D.CULL_DISABLED
	glow.albedo_texture = ramp
	glow.albedo_color = Color(Team.COLORS[team], 0.34)
	var tube := CylinderMesh.new()
	tube.top_radius = 0.75 * size
	tube.bottom_radius = 0.75 * size
	tube.height = 1.0
	tube.cap_top = false
	tube.cap_bottom = false
	tube.material = glow
	_beam.mesh = tube
	_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_beam)
	fit()


## Луч тянется до пола рубки. Нет рубки — нет и луча.
func fit() -> void:
	visible = bridge.is_open()
	var height: float = bridge.get_place().origin.y
	_beam.scale.y = maxf(height, 0.1)
	_beam.position.y = height * 0.5


func _physics_process(_delta: float) -> void:
	if not visible:
		return
	var hero: Player = Player.find_local(get_tree())
	if hero == null or hero.team != team or not hero.health.is_alive() or hero.vehicle or hero.is_inside:
		return
	var offset: Vector3 = hero.global_position - global_position
	if Vector2(offset.x, offset.z).length() > RADIUS or absf(offset.y) > 0.6:
		_has_left = true
	elif _has_left and hero.is_on_floor():
		_has_left = false
		hero.ride(_get_path(hero.global_position))


## Вверх вдоль стены, потом внутрь через окно.
func _get_path(from: Vector3) -> Curve3D:
	var cabin: Transform3D = bridge.get_parent().global_transform * bridge.get_place()
	var size: float = bridge.get_place().basis.get_scale().x
	var way: Vector3 = -global_basis.z.normalized()
	var over: Vector3 = cabin.origin + way * 5.6 * size + Vector3.UP * 0.86 * size
	var path := Curve3D.new()
	path.add_point(from, Vector3.ZERO, Vector3.UP * 2.0)
	path.add_point(over, Vector3.DOWN * 2.0, Vector3.UP * 0.2 - way * 0.5)
	path.add_point(cabin.origin + way * 3.7 * size + Vector3.UP * 0.84 * size, way * 0.5, -way * 0.4)
	path.add_point(cabin.origin + way * 2.4 * size + Vector3.UP * 0.12, (way + Vector3.UP) * 0.4)
	return path
