extends Node3D
## Вид нашей базы: кольца вращаются, пока она цела.

@export var health: Health
## У красных светится красным.
@export var structure: Structure

const SPEEDS: Array[float] = [0.5, -0.35, 0.7]

@onready var _rings: Array[Node3D] = [$Model.find_child("Ring1"), $Model.find_child("Ring2"), $Model.find_child("Ring3")]


func _ready() -> void:
	if structure.team == Team.BLUE:
		return
	for mesh: MeshInstance3D in $Model.find_children("*", "MeshInstance3D"):
		for i in mesh.mesh.get_surface_count():
			var material := mesh.mesh.surface_get_material(i) as StandardMaterial3D
			if material and material.emission_enabled:
				material = material.duplicate()
				material.emission = Color(1.0, 0.2, 0.08)
				material.albedo_color = Color(1.0, 0.3, 0.2)
				mesh.set_surface_override_material(i, material)
	(structure.get_node("Light") as OmniLight3D).light_color = Color(1.0, 0.3, 0.15)


func _process(delta: float) -> void:
	# Чем меньше здоровья, тем медленнее кольца.
	var part: float = float(health.current) / health.maximum
	for i in _rings.size():
		_rings[i].rotation.y += SPEEDS[i] * delta * part
