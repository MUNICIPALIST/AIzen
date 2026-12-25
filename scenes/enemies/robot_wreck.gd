class_name RobotWreck
extends Node3D
## Взрыв робота: вспышка, искры, голова и щиты разлетаются в стороны.

## С какой силой разлетаются обломки, в метрах в секунду.
@export var blast_speed: float = 5.0
## Через сколько секунд обломки исчезают.
@export var lifetime: float = 3.0

@onready var _parts: Array[RigidBody3D] = [$Head, $LeftShield, $RightShield]


func _ready() -> void:
	for part in _parts:
		# Каждый обломок летит от центра взрыва и вверх, вращаясь.
		var direction: Vector3 = part.position
		direction.y = 0.0
		direction = direction.normalized() + Vector3.UP * randf_range(0.8, 1.3)
		part.linear_velocity = global_basis * direction * blast_speed * randf_range(0.8, 1.2)
		part.angular_velocity = Vector3(randf_range(-6, 6), randf_range(-6, 6), randf_range(-6, 6))
	_burst.call_deferred()

	var cleanup: Tween = create_tween()
	cleanup.tween_interval(lifetime)
	for part in _parts:
		# Уменьшаем саму модель: физическое тело масштабировать нельзя.
		var model: Node3D = part.get_node("Model")
		cleanup.parallel().tween_property(model, "scale", Vector3.ONE * 0.01, 0.4).set_delay(lifetime)
	cleanup.tween_callback(queue_free)


## Место обломков известно только после того, как их поставили в уровень.
func _burst() -> void:
	Blast.burst(get_parent(), global_position + Vector3.UP * 0.9, 0.9)
