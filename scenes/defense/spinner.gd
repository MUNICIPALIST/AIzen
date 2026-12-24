extends Node3D
## Крутит часть модели внутри себя: антенну радара или бур.

@export var part_name: String = "Yaw"
@export var speed: float = 0.3

@onready var _part: Node3D = find_child(part_name, true, false)


func _process(delta: float) -> void:
	_part.rotation.y += speed * delta
