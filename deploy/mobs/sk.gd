extends SceneTree
func _initialize() -> void:
	for n: String in ["spider", "drone", "strider"]:
		var m: Node3D = load("res://assets/models/monsters/%s.gltf" % n).instantiate(); root.add_child(m)
		var s: Skeleton3D = m.find_children("*", "Skeleton3D", true, false)[0]
		print(n, " скелет ", s.global_transform, " ", s.get_children(), " rest ", s.global_transform * s.get_bone_global_rest(s.find_bone("Body")))
		for q: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false): print("  ", q.name, " ", q.get_parent().name, " ", q.skin != null, q.mesh.get_surface_count(), " ", q.mesh.surface_get_material(0).resource_path)
	quit()
