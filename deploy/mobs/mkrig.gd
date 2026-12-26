extends SceneTree
## Собирает RigidParts и материалы для паука, дрона и шагателя из out/<имя>_rig.bin.
## Запуск: godot_console --headless --path . --script mkrig.gd -- папка_out имена...
const DIR := "res://assets/models/monsters/"
const GLOWS := {"spider": Color(1, 0.16, 0.04), "drone": Color(1, 0.12, 0.04), "strider": Color(1, 0.4, 0.06)}

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	for n: String in args.slice(1):
		_make(args[0], n)
	quit()

func _make(folder: String, n: String) -> void:
	var metal := ORMMaterial3D.new()
	metal.albedo_texture = load(DIR + n + "_albedo.jpg"); metal.orm_texture = load(DIR + n + "_orm.jpg")
	metal.normal_enabled = true; metal.normal_texture = load(DIR + n + "_normal.jpg"); metal.ao_enabled = true
	metal.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	ResourceSaver.save(metal, DIR + n + "_metal.tres"); metal = load(DIR + n + "_metal.tres")
	var lamp := StandardMaterial3D.new()
	lamp.albedo_color = GLOWS[n] * 0.3; lamp.emission_enabled = true; lamp.emission = GLOWS[n]; lamp.emission_energy_multiplier = 4.0
	ResourceSaver.save(lamp, DIR + n + "_glow.tres"); lamp = load(DIR + n + "_glow.tres")
	var model: Node3D = load(DIR + n + ".gltf").instantiate()
	var titles: Array[String] = []
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		titles.append(mesh.name)
	var file := FileAccess.open(folder + "/" + n + "_rig.bin", FileAccess.READ)
	var made := RigidParts.new(); var sum := 0
	for i in file.get_32():
		var bone := file.get_buffer(file.get_32()).get_string_from_utf8()
		var mesh := ImporterMesh.new()
		for k in 2:
			var points := file.get_32()
			if points == 0:
				continue
			var tris := file.get_32(); sum += tris
			var arrays := []; arrays.resize(Mesh.ARRAY_MAX)
			var v := file.get_buffer(points * 12).to_float32_array(); var m := file.get_buffer(points * 12).to_float32_array(); var u := file.get_buffer(points * 8).to_float32_array()
			var a := PackedVector3Array(); var b := PackedVector3Array(); var c := PackedVector2Array()
			for q in points:
				a.append(Vector3(v[q * 3], v[q * 3 + 1], v[q * 3 + 2])); b.append(Vector3(m[q * 3], m[q * 3 + 1], m[q * 3 + 2])); c.append(Vector2(u[q * 2], u[q * 2 + 1]))
			arrays[Mesh.ARRAY_VERTEX] = a; arrays[Mesh.ARRAY_NORMAL] = b; arrays[Mesh.ARRAY_TEX_UV] = c; arrays[Mesh.ARRAY_INDEX] = file.get_buffer(tris * 12).to_int32_array()
			var tool := SurfaceTool.new(); tool.create_from_arrays(arrays); tool.generate_tangents()
			mesh.add_surface(Mesh.PRIMITIVE_TRIANGLES, tool.commit_to_arrays(), [], {}, metal if k == 0 else lamp, "metal" if k == 0 else "glow")
		mesh.generate_lods(60.0, 25.0, [])
		made.nodes.append(titles[0] if titles.size() == 1 or bone in ["Body", "Gun.L", "Gun.R"] else titles[1])
		made.bones.append(bone); made.meshes.append(mesh.get_mesh())
	ResourceSaver.save(made, DIR + n + "_parts.res", ResourceSaver.FLAG_COMPRESS)
	print("СОБРАНО ", n, " кусков ", made.meshes.size(), " треугольников ", sum, " узлы ", made.nodes_once())
	model.free()
