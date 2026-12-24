@tool
extends Node3D
## Припорашивает снегом все модели внутри себя. Работает и в редакторе.

@export var snow: Material


func _ready() -> void:
	for mesh: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		mesh.material_overlay = snow
