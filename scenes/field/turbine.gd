extends StaticBody3D
## Ветряк: лопасти крутятся, пока на него есть кому смотреть.

@export var speed: float = 0.7

var _blades: Node3D


func _ready() -> void:
	set_process(Network.mode != Network.Mode.SERVER)
	if is_processing():
		_blades = $Model.find_child("TurbineSpin", true, false)
		(_blades as MeshInstance3D).material_override = preload("res://assets/models/turrets/t_paint.tres")
		_blades.rotation.z = global_position.x


func _process(delta: float) -> void:
	_blades.rotate_object_local(Vector3.BACK, speed * delta)
