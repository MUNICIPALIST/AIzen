extends Node3D
## Вид нашей базы: кольца вращаются, пока она цела.

@export var health: Health

const SPEEDS: Array[float] = [0.5, -0.35, 0.7]

@onready var _rings: Array[Node3D] = [$Model.find_child("Ring1"), $Model.find_child("Ring2"), $Model.find_child("Ring3")]


func _process(delta: float) -> void:
	# Чем меньше здоровья, тем медленнее кольца.
	var part: float = float(health.current) / health.maximum
	for i in _rings.size():
		_rings[i].rotation.y += SPEEDS[i] * delta * part
