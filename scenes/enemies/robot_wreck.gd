class_name RobotWreck
extends Node3D
## Взрыв робота: вспышка, искры, голова и щиты разлетаются в стороны.

## С какой силой разлетаются обломки, в метрах в секунду.
@export var blast_speed: float = 5.0
## Через сколько секунд обломки исчезают.
@export var lifetime: float = 3.0

@onready var _parts: Array[RigidBody3D] = [$Head, $LeftShield, $RightShield]
@onready var _fireball: MeshInstance3D = $Fireball
@onready var _light: OmniLight3D = $Light


func _ready() -> void:
	for part in _parts:
		# Каждый обломок летит от центра взрыва и вверх, вращаясь.
		var direction: Vector3 = part.position
		direction.y = 0.0
		direction = direction.normalized() + Vector3.UP * randf_range(0.8, 1.3)
		part.linear_velocity = global_basis * direction * blast_speed * randf_range(0.8, 1.2)
		part.angular_velocity = Vector3(randf_range(-6, 6), randf_range(-6, 6), randf_range(-6, 6))
	$Sparks.restart()
	$Sound.play()

	var flash: Tween = create_tween().set_parallel()
	flash.tween_property(_fireball, "scale", Vector3.ONE * 3.0, 0.25).from(Vector3.ONE * 0.5).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	flash.tween_property(_fireball, "transparency", 1.0, 0.25)
	flash.tween_property(_light, "light_energy", 0.0, 0.4)

	var cleanup: Tween = create_tween()
	cleanup.tween_interval(lifetime)
	for part in _parts:
		# Уменьшаем саму модель: физическое тело масштабировать нельзя.
		var model: Node3D = part.get_node("Model")
		cleanup.parallel().tween_property(model, "scale", Vector3.ONE * 0.01, 0.4).set_delay(lifetime)
	cleanup.tween_callback(queue_free)
