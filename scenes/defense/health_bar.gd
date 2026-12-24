class_name HealthBar
extends MeshInstance3D
## Полоска здоровья над мобом или башней. Видна, только если тот ранен.

const MATERIAL: ShaderMaterial = preload("res://scenes/defense/health_bar.tres")
## Дальше этого полоски не рисуем: они сливаются в кашу.
const VISIBLE_RANGE: float = 75.0


## Вешает полоску на владельца. Удалится вместе с ним.
static func attach(target: Node3D, health: Health, height: float, width: float, color: Color) -> void:
	var bar := HealthBar.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(width, 0.14 + width * 0.03)
	bar.mesh = quad
	bar.material_override = MATERIAL
	bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bar.visibility_range_end = VISIBLE_RANGE
	bar.position.y = height
	bar.set_instance_shader_parameter("tint", color)
	bar.hide()
	target.add_child(bar)
	health.changed.connect(bar._show)


func _show(current: int, maximum: int) -> void:
	visible = current > 0 and current < maximum
	set_instance_shader_parameter("part", float(current) / maximum)
