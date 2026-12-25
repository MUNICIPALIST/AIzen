extends SceneTree
## Режет гибкие модели на жёсткие куски, см. RigidParts.
## Запуск после замены модели:
##   godot_console --headless --path . --script deploy/bake_rigid.gd

## Модель, куда сохранить и со скольки вершин кость получает свой кусок.
const JOBS: Array[Array] = [
	["res://assets/models/robot/robot.glb", "res://assets/models/robot/robot_parts.res", 0],
	["res://assets/models/monsters/spider.gltf", "res://assets/models/monsters/spider_parts.res", 0],
	["res://assets/models/monsters/drone.gltf", "res://assets/models/monsters/drone_parts.res", 0],
	["res://assets/models/monsters/strider.gltf", "res://assets/models/monsters/strider_parts.res", 0],
	["res://assets/models/hero/hero.glb", "res://assets/models/hero/hero_parts.res", 300],
]
## Кость, которая сдвигает свой кусок меньше чем на столько, отдельного не получает.
const STILL: float = 0.012
## Мелочь вроде когтей присоединяем охотнее: каждый кусок — лишняя работа процессору.
const SMALL: int = 120
const STILL_SMALL: float = 0.06


func _initialize() -> void:
	# Модели должны стоять на сцене, иначе анимации не двигают кости.
	await process_frame
	for job: Array in JOBS:
		_bake(job[0], job[1], job[2])
	quit()


func _bake(source: String, target: String, minimum: int) -> void:
	var model: Node3D = load(source).instantiate()
	root.add_child(model)
	var skeleton: Skeleton3D = model.find_children("*", "Skeleton3D", true, false)[0]
	var used: Dictionary = {}
	for mesh: MeshInstance3D in skeleton.find_children("*", "MeshInstance3D", true, false):
		if mesh.skin:
			_collect(mesh, skeleton, used)
	var joined: Dictionary = {} if minimum > 0 else _join_still(model, skeleton, used)
	var result := RigidParts.new()
	for mesh: MeshInstance3D in skeleton.find_children("*", "MeshInstance3D", true, false):
		if mesh.skin:
			assert(mesh.transform.is_equal_approx(Transform3D.IDENTITY))
			_split(mesh, skeleton, used, joined, minimum, result)
	print("PARTS %s: %d, вершин по кускам %s" % [target.get_file(), result.meshes.size(), result.meshes.map(func(m: ArrayMesh) -> int: return m.surface_get_array_len(0))])
	ResourceSaver.save(result, target, ResourceSaver.FLAG_COMPRESS)
	model.free()


func _get_bind_bone(mesh: MeshInstance3D, skeleton: Skeleton3D, bind: int) -> int:
	var title: StringName = mesh.skin.get_bind_name(bind)
	return skeleton.find_bone(title) if title else mesh.skin.get_bind_bone(bind)


## Какая кость держит вершину. Минус один — несколько сразу.
func _get_owner(arrays: Array, vertex: int, count: int) -> int:
	var best: float = 0.0
	var bind: int = -1
	for i in count:
		if arrays[Mesh.ARRAY_WEIGHTS][vertex * count + i] > best:
			best = arrays[Mesh.ARRAY_WEIGHTS][vertex * count + i]
			bind = arrays[Mesh.ARRAY_BONES][vertex * count + i]
	return bind


func _get_share(arrays: Array, vertex: int, count: int) -> float:
	var best: float = 0.0
	for i in count:
		best = maxf(best, arrays[Mesh.ARRAY_WEIGHTS][vertex * count + i])
	return best


## Кость -> сколько вершин и какой коробкой они заняты (в координатах кости).
func _collect(mesh: MeshInstance3D, skeleton: Skeleton3D, used: Dictionary) -> void:
	for surface in mesh.mesh.get_surface_count():
		var arrays: Array = mesh.mesh.surface_get_arrays(surface)
		var total: int = arrays[Mesh.ARRAY_VERTEX].size()
		var count: int = arrays[Mesh.ARRAY_WEIGHTS].size() / total
		for i in total:
			var bind: int = _get_owner(arrays, i, count)
			var bone: int = _get_bind_bone(mesh, skeleton, bind)
			var point: Vector3 = mesh.skin.get_bind_pose(bind) * arrays[Mesh.ARRAY_VERTEX][i]
			if used.has(bone):
				used[bone].box = used[bone].box.expand(point)
				used[bone].count += 1
			else:
				used[bone] = {"box": AABB(point, Vector3.ZERO), "count": 1}


## Проигрывает все анимации и находит кости, которые относительно
## родительского куска почти не двигаются.
func _join_still(model: Node3D, skeleton: Skeleton3D, used: Dictionary) -> Dictionary:
	var poses: Array[Dictionary] = []
	var player: AnimationPlayer = model.find_children("*", "AnimationPlayer", true, false)[0]
	var list: PackedStringArray = player.get_animation_list()
	for clip: String in list:
		player.play(clip)
		for i in 12:
			player.seek(player.current_animation_length * i / 12.0, true)
			var pose: Dictionary = {}
			for bone: int in used:
				pose[bone] = skeleton.get_bone_global_pose(bone)
			poses.append(pose)
	var scale: float = skeleton.global_basis.get_scale().x
	var joined: Dictionary = {}
	for bone: int in used:
		var parent: int = skeleton.get_bone_parent(bone)
		while parent >= 0 and not used.has(parent):
			parent = skeleton.get_bone_parent(parent)
		if parent < 0:
			continue
		var worst: float = 0.0
		var first: Transform3D = poses[0][parent].affine_inverse() * poses[0][bone]
		for pose: Dictionary in poses:
			var now: Transform3D = pose[parent].affine_inverse() * pose[bone]
			for corner in 8:
				var point: Vector3 = used[bone].box.get_endpoint(corner)
				worst = maxf(worst, (pose[parent].basis * (now * point - first * point)).length() * scale)
		if worst < (STILL_SMALL if used[bone].count < SMALL else STILL):
			joined[bone] = [parent, first]
	return joined


func _split(mesh: MeshInstance3D, skeleton: Skeleton3D, used: Dictionary, joined: Dictionary, minimum: int, result: RigidParts) -> void:
	# Кость -> список [поверхность, треугольники]. Минус один — гибкий остаток.
	var groups: Dictionary = {}
	for surface in mesh.mesh.get_surface_count():
		var arrays: Array = mesh.mesh.surface_get_arrays(surface)
		var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var total: int = arrays[Mesh.ARRAY_VERTEX].size()
		var count: int = arrays[Mesh.ARRAY_WEIGHTS].size() / total
		for i in range(0, index.size(), 3):
			var bone: int = -2
			for k in 3:
				var vertex: int = index[i + k]
				var own: int = _get_bind_bone(mesh, skeleton, _get_owner(arrays, vertex, count))
				if minimum > 0 and (_get_share(arrays, vertex, count) < 0.98 or used[own].count < minimum or (bone != -2 and bone != own)):
					bone = -1
					break
				if bone == -2:
					bone = own
			while joined.has(bone):
				bone = joined[bone][0]
			if not groups.has(bone):
				groups[bone] = {}
			if not groups[bone].has(surface):
				groups[bone][surface] = PackedInt32Array()
			for k in 3:
				groups[bone][surface].append(index[i + k])
	for bone: int in groups:
		var made := ImporterMesh.new()
		for surface: int in groups[bone]:
			made.add_surface(Mesh.PRIMITIVE_TRIANGLES, _take(mesh, skeleton, surface, groups[bone][surface], bone, joined), [], {}, mesh.get_active_material(surface), mesh.mesh.surface_get_name(surface))
		made.generate_lods(60.0, 25.0, [])
		result.nodes.append(mesh.name)
		result.bones.append("" if bone < 0 else skeleton.get_bone_name(bone))
		result.meshes.append(made.get_mesh())


## Вырезает треугольники. Жёсткие куски сразу переносит в координаты кости.
func _take(mesh: MeshInstance3D, skeleton: Skeleton3D, surface: int, index: PackedInt32Array, bone: int, joined: Dictionary) -> Array:
	var arrays: Array = mesh.mesh.surface_get_arrays(surface)
	var total: int = arrays[Mesh.ARRAY_VERTEX].size()
	var count: int = arrays[Mesh.ARRAY_WEIGHTS].size() / total
	var places: Dictionary = {}
	var old: PackedInt32Array = []
	var fresh: PackedInt32Array = []
	for vertex: int in index:
		if not places.has(vertex):
			places[vertex] = old.size()
			old.append(vertex)
		fresh.append(places[vertex])
	var taken: Array = []
	taken.resize(Mesh.ARRAY_MAX)
	for kind in Mesh.ARRAY_MAX:
		if arrays[kind] == null or kind == Mesh.ARRAY_INDEX or (bone >= 0 and kind in [Mesh.ARRAY_BONES, Mesh.ARRAY_WEIGHTS]):
			continue
		var size: int = arrays[kind].size() / total
		var part: Variant = arrays[kind].duplicate()
		part.resize(old.size() * size)
		for i in old.size():
			for k in size:
				part[i * size + k] = arrays[kind][old[i] * size + k]
		taken[kind] = part
	taken[Mesh.ARRAY_INDEX] = fresh
	if bone < 0:
		return taken
	var moves: Dictionary = {}
	for i in old.size():
		var bind: int = _get_owner(arrays, old[i], count)
		if not moves.has(bind):
			var move: Transform3D = mesh.skin.get_bind_pose(bind)
			var own: int = _get_bind_bone(mesh, skeleton, bind)
			while own != bone and joined.has(own):
				move = joined[own][1] * move
				own = joined[own][0]
			moves[bind] = move
		var move: Transform3D = moves[bind]
		taken[Mesh.ARRAY_VERTEX][i] = move * taken[Mesh.ARRAY_VERTEX][i]
		taken[Mesh.ARRAY_NORMAL][i] = (move.basis * taken[Mesh.ARRAY_NORMAL][i]).normalized()
		if taken[Mesh.ARRAY_TANGENT] != null:
			var t := Vector3(taken[Mesh.ARRAY_TANGENT][i * 4], taken[Mesh.ARRAY_TANGENT][i * 4 + 1], taken[Mesh.ARRAY_TANGENT][i * 4 + 2])
			t = (move.basis * t).normalized()
			taken[Mesh.ARRAY_TANGENT][i * 4] = t.x
			taken[Mesh.ARRAY_TANGENT][i * 4 + 1] = t.y
			taken[Mesh.ARRAY_TANGENT][i * 4 + 2] = t.z
	return taken
