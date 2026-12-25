class_name BridgeRadar
extends RefCounted
## Голограмма над пультом: точки врагов вокруг базы. Рисует её шейдер,
## сюда приходят только места врагов.

const SHADER: Shader = preload("res://scenes/defense/bridge_radar.gdshader")
const MAX_POINTS: int = 40
const RANGE: float = 90.0


static func create_material() -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = SHADER
	return material


static func update(mesh: MeshInstance3D, tree: SceneTree, center: Vector3, yaw: float, team: int) -> void:
	var points := PackedVector3Array()
	points.resize(MAX_POINTS)
	var count: int = 0
	for robot: Robot in tree.get_nodes_in_group("enemies"):
		if count == MAX_POINTS or robot.team == team or robot.is_cloaked or not robot.health.is_alive():
			continue
		var offset: Vector3 = (robot.global_position - center).rotated(Vector3.UP, -yaw) / RANGE
		# Третье число — размер точки.
		points[count] = Vector3(offset.x, offset.z, 1.0 if robot.is_head_deadly else 2.0)
		count += 1
	var material: ShaderMaterial = mesh.material_override
	material.set_shader_parameter("points", points)
	material.set_shader_parameter("count", count)
