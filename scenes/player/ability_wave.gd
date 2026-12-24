class_name AbilityWave
extends Node3D
## Цветная вспышка способности: шар быстро растёт и тает.


func play(point: Vector3, color: Color, size: float) -> void:
	global_position = point
	reset_physics_interpolation()
	var material: StandardMaterial3D = $Ball.material_override.duplicate()
	material.albedo_color = Color(color, 0.45)
	$Ball.material_override = material
	$Light.light_color = color
	$Light.omni_range = maxf(size * 1.5, 8.0)
	var tween: Tween = create_tween().set_parallel()
	tween.tween_property($Ball, "scale", Vector3.ONE * size, 0.45).from(Vector3.ONE * 0.2).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tween.tween_property(material, "albedo_color:a", 0.0, 0.45)
	tween.tween_property($Light, "light_energy", 0.0, 0.45)
	tween.chain().tween_callback(queue_free)
