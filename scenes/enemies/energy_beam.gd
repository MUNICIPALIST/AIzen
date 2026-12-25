class_name EnergyBeam
extends MeshInstance3D
## Светящийся луч между двумя точками: лечение ремонтника, захват жнеца.

var _material: StandardMaterial3D
var _color: Color
var _age: float = 0.0


static func create(parent: Node, color: Color, radius: float) -> EnergyBeam:
	var beam := EnergyBeam.new()
	var tube := CylinderMesh.new()
	tube.top_radius = radius
	tube.bottom_radius = radius
	tube.height = 1.0
	tube.radial_segments = 8
	beam._color = color
	beam._material = StandardMaterial3D.new()
	beam._material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	beam._material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	beam._material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	beam._material.albedo_color = color
	tube.material = beam._material
	beam.mesh = tube
	beam.top_level = true
	beam.visible = false
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	parent.add_child(beam)
	return beam


## Луч дрожит: ровная трубка выглядит мёртвой.
func stretch(from: Vector3, to: Vector3, power: float = 1.0) -> void:
	visible = from.distance_to(to) > 0.05
	if not visible:
		return
	_age += get_physics_process_delta_time()
	var width: float = power * (0.85 + 0.25 * sin(_age * 37.0) + 0.12 * sin(_age * 91.0))
	_material.albedo_color.a = _color.a * clampf(power, 0.0, 1.0)
	global_position = from.lerp(to, 0.5)
	global_basis = Basis(Quaternion(Vector3.UP, from.direction_to(to))) * Basis.from_scale(Vector3(width, from.distance_to(to), width))
