class_name LaserBeam
extends Node3D
## Светящийся след выстрела. Сам тает и удаляет себя.

@export var fade_time: float = 0.12


## Другой цвет и толщина, например для рельсы.
func set_look(material: Material, width: float) -> void:
	$Mesh.material_override = material
	$Mesh.scale = Vector3(width, 1.0, width)


func show_between(from: Vector3, to: Vector3) -> void:
	var length: float = from.distance_to(to)
	if length < 0.01:
		queue_free()
		return
	var direction: Vector3 = (to - from) / length
	# look_at не работает, если смотреть ровно вдоль «верха», берём другую ось.
	var up: Vector3 = Vector3.RIGHT if absf(direction.y) > 0.99 else Vector3.UP
	look_at_from_position(from, to, up)
	# Модель луча длиной 1 метр, растягиваем её до цели.
	scale = Vector3(1.0, 1.0, length)

	var tween: Tween = create_tween()
	tween.tween_property(self, "scale", Vector3(0.05, 0.05, length), fade_time)
	tween.tween_callback(queue_free)
