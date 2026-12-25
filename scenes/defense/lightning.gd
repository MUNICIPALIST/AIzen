class_name Lightning
extends MeshInstance3D
## Короткая молния между двумя точками: ломаная лента, которая сразу гаснет.

const FADE_TIME: float = 0.35
const WIDTH: float = 0.05


static func strike(parent: Node, from: Vector3, to: Vector3, color: Color) -> void:
	if Network.mode == Network.Mode.SERVER or from.distance_to(to) < 0.1:
		return
	var bolt := Lightning.new()
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.albedo_color = Color(color.r * 5.0, color.g * 5.0, color.b * 5.0)
	var shape := ImmediateMesh.new()
	var side: Vector3 = from.direction_to(to).cross(Vector3.UP).normalized()
	if side.is_zero_approx():
		side = Vector3.RIGHT
	var up: Vector3 = side.cross(from.direction_to(to))
	var count: int = clampi(roundi(from.distance_to(to) * 1.2), 4, 24)
	var points: Array[Vector3] = []
	for i in count + 1:
		var part: float = float(i) / count
		var bend: float = 0.45 if i > 0 and i < count else 0.0
		bend *= minf(from.distance_to(to) / 8.0, 1.0)
		points.append(from.lerp(to, part) + (side * randf_range(-1, 1) + up * randf_range(-1, 1)) * bend)
	# Две ленты крест-накрест: молнию видно с любой стороны.
	for axis: Vector3 in [side, up]:
		shape.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP, material)
		for point: Vector3 in points:
			shape.surface_add_vertex(point - axis * WIDTH)
			shape.surface_add_vertex(point + axis * WIDTH)
		shape.surface_end()
	bolt.mesh = shape
	bolt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bolt.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	parent.add_child(bolt)
	bolt.global_transform = Transform3D.IDENTITY
	var tween: Tween = bolt.create_tween()
	tween.tween_property(material, "albedo_color", Color.BLACK, FADE_TIME)
	tween.tween_callback(bolt.queue_free)
