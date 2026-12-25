class_name DangerZone
extends MeshInstance3D
## Красный круг на земле: сюда сейчас упадёт снаряд. Растёт и исчезает.

const SHADER: Shader = preload("res://scenes/defense/danger_zone.gdshader")


static func show_at(parent: Node, point: Vector3, radius: float, time: float) -> void:
	if Network.mode == Network.Mode.SERVER:
		return
	var zone := DangerZone.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * radius * 2.0
	zone.mesh = plane
	var material := ShaderMaterial.new()
	material.shader = SHADER
	zone.material_override = material
	zone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(zone)
	zone.global_position = point + Vector3.UP * 0.12
	zone.reset_physics_interpolation()
	var tween: Tween = zone.create_tween()
	tween.tween_method(func(value: float) -> void: material.set_shader_parameter("fill", value), 0.0, 1.0, time)
	tween.tween_callback(zone.queue_free)
