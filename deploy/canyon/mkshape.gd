extends SceneTree
## Готовит столкновения и сетки каньона из файлов rock.py и pack.py:
## godot_console --headless --path . --script deploy/canyon/mkshape.gd -- папка_out
const TO: String = "res://scenes/canyon/"
func _initialize() -> void:
	var from: String = OS.get_cmdline_user_args()[0]
	var rock := PackedVector3Array()
	for part: MeshInstance3D in load("res://assets/models/canyon/canyon_rock.glb").instantiate().find_children("*", "MeshInstance3D", true, false):
		rock.append_array(part.mesh.get_faces())
	_save(rock, "rock_shape.res")
	var works: Node = load("res://assets/models/canyon/canyon_works.glb").instantiate()
	_save((works.find_child("Dam") as MeshInstance3D).mesh.get_faces(), "dam_shape.res")
	var raw: PackedFloat32Array = FileAccess.get_file_as_bytes(from + "/walk.bin").to_float32_array()
	var walk := PackedVector3Array()
	walk.resize(raw.size() / 3)
	for i in walk.size():
		walk[i] = Vector3(raw[i * 3], raw[i * 3 + 1], raw[i * 3 + 2])
	_save(walk, "walk_shape.res")
	for grid: String in ["room", "roof", "flow"]:
		ResourceSaver.save(Image.create_from_data(256, 256, false, Image.FORMAT_L8, FileAccess.get_file_as_bytes(from + "/" + grid + ".bin")), TO + grid + ".res", ResourceSaver.FLAG_COMPRESS)
	quit()
func _save(faces: PackedVector3Array, file: String) -> void:
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(faces)
	ResourceSaver.save(shape, TO + file, ResourceSaver.FLAG_COMPRESS)
	print("ФОРМА ", file, " ", faces.size() / 3)
