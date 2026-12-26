class_name ExactShapes
extends RefCounted
## Точные столкновения. Простые короба (блоки в Geometry) остаются врагам:
## по ним строится карта проходов. А герой, пули и взгляд встречают настоящую
## форму модели: под вышкой можно пройти, на скалу встать, в пустоту не попасть.
## На сервере моделей нет, поэтому там всё по-прежнему решают короба.

## Слой коробов: его замечают только наземные враги и карта проходов.
const COARSE_LAYER: int = 32
const WORLD_LAYER: int = 1
## Для каких вещей нужна точная форма: слово в названии блока.
const KINDS: Array[String] = ["Ridge", "Watch", "Drill", "Dish", "Habitat", "Truck", "Train"]
const FORT: PackedScene = preload("res://assets/models/center_base/fort.glb")

static var _shapes: Dictionary[Mesh, Shape3D] = {}
static var _forts: Dictionary[String, Shape3D] = {}


## Проходит по карте один раз, в начале боя.
static func fit(level: Node) -> void:
	var decor: Node = level.get_node_or_null("Decor")
	if Network.mode == Network.Mode.SERVER or decor == null:
		return
	_open_bunkers(level.get_tree())
	for body: Node in level.get_node("Geometry").get_children():
		if not body is CSGBox3D or body.visible or not body.use_collision or not KINDS.any(func(word: String) -> bool: return word in body.name):
			continue
		var solids: Array[StaticBody3D] = []
		for thing: Node3D in _find_things(decor, body):
			for mesh: MeshInstance3D in ([thing] if thing is MeshInstance3D else []) + thing.find_children("*", "MeshInstance3D", true, false):
				if mesh.mesh:
					solids.append(add_solid(mesh))
		if solids:
			body.collision_layer = COARSE_LAYER
			body.set_meta("exact", solids)
	var field: Node = level.get_node_or_null("Field")
	for thing: Node in field.get_children() if field else []:
		if thing is StaticBody3D and thing.has_node("Model"):
			refine(thing)


## Доты не ломаются, поэтому скрипта у них нет. Амбразуру видят только лучи.
static func _open_bunkers(tree: SceneTree) -> void:
	for bunker: Node in tree.get_nodes_in_group("covers"):
		if bunker is StaticBody3D and not bunker.has_meta(Team.COARSE) and bunker.has_node("Model"):
			for mesh: MeshInstance3D in bunker.get_node("Model").find_children("*", "MeshInstance3D", true, false):
				if not _shapes.has(mesh.mesh):
					_shapes[mesh.mesh] = mesh.mesh.create_trimesh_shape()
				Team.add_exact(bunker, _shapes[mesh.mesh], bunker.global_transform.affine_inverse() * mesh.global_transform)


## Вещь сломали или починили.
static func switch(body: Node, is_on: bool) -> void:
	for solid: Variant in body.get_meta("exact", []):
		if is_instance_valid(solid):
			solid.collision_layer = WORLD_LAYER if is_on else 0


## Постройка с одним телом (бак, дот): враги обходят короба, пули и герой
## встречают модель. Само тело остаётся прежним, чтобы урон доходил до него.
static func refine(body: CollisionObject3D) -> void:
	if Network.mode == Network.Mode.SERVER:
		return
	var model: Node = body.get_node("Model")
	var coarse := StaticBody3D.new()
	coarse.name = "Coarse"
	coarse.collision_layer = COARSE_LAYER
	coarse.collision_mask = 0
	var own: Array[Node] = body.get_children().filter(func(node: Node) -> bool: return node is CollisionShape3D)
	body.add_child(coarse)
	for shape: CollisionShape3D in own:
		var copy := CollisionShape3D.new()
		copy.shape = shape.shape
		copy.transform = shape.transform
		coarse.add_child(copy)
	var faces := PackedVector3Array()
	var first: MeshInstance3D = null
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if first == null:
			first = mesh
		if not _shapes.has(first.mesh):
			faces.append_array(body.global_transform.affine_inverse() * mesh.global_transform * mesh.mesh.get_faces())
	if first == null:
		return
	if not _shapes.has(first.mesh):
		var solid := ConcavePolygonShape3D.new()
		solid.set_faces(faces)
		_shapes[first.mesh] = solid
	for i in own.size():
		if i == 0:
			own[i].transform = Transform3D.IDENTITY
			own[i].shape = _shapes[first.mesh]
		else:
			own[i].disabled = true


## Модели блока: у «Ridge1Body» это «Ridge1Cliff1» и «Ridge1Cliff3».
static func _find_things(decor: Node, body: CSGBox3D) -> Array[Node3D]:
	var found: Array[Node3D] = []
	var parts: PackedStringArray = String(body.name).split("Body")
	for thing: Node in decor.get_children():
		if not thing is Node3D or thing is Light3D or not String(thing.name).begins_with(parts[0]) or not String(thing.name).ends_with(parts[1]):
			continue
		var rest: String = String(thing.name).trim_prefix(parts[0]).trim_suffix(parts[1])
		if rest.is_empty() or not (rest[0].is_valid_int() or "Head" in rest or "Light" in rest or "Lamp" in rest):
			found.append(thing)
	if found.is_empty():
		# Название не совпало: берём ближайшую модель внутри блока.
		var room := AABB(-body.size * 0.5, body.size).grow(0.6)
		var best: Node3D = null
		for thing: Node in decor.get_children():
			if thing is Node3D and thing.scene_file_path and room.has_point(body.to_local(thing.global_position + Vector3.UP * 0.8)):
				if best == null or thing.global_position.distance_to(body.global_position) < best.global_position.distance_to(body.global_position):
					best = thing
		if best:
			found.append(best)
	return found


## Тело висит на самой модели, поэтому поворачивается вместе с ней.
static func add_solid(mesh: MeshInstance3D, layer: int = WORLD_LAYER) -> StaticBody3D:
	if not _shapes.has(mesh.mesh):
		_shapes[mesh.mesh] = mesh.mesh.create_trimesh_shape()
	var solid := StaticBody3D.new()
	solid.collision_layer = layer
	solid.collision_mask = 0
	var shape := CollisionShape3D.new()
	shape.shape = _shapes[mesh.mesh]
	solid.add_child(shape)
	mesh.add_child(solid)
	return solid


## База целиком: крепость этого уровня, рубка на вершине и гнёзда на стенах.
static func get_fort(town: Node) -> Shape3D:
	var key: String = "%d %.2f" % [town.level, town.get_scale_factor()]
	if not _forts.has(key):
		var faces := PackedVector3Array()
		var size := Basis.from_scale(Vector3.ONE * town.get_scale_factor())
		var fort: Node = FORT.instantiate()
		for mesh: MeshInstance3D in fort.find_children("*", "MeshInstance3D", true, false):
			var part: String = mesh.name
			if part.begins_with("L") and int(part.substr(1)) > town.level or part == "Halo" and town.level < 5:
				continue
			faces.append_array(Transform3D(size) * mesh.transform * mesh.mesh.get_faces())
		fort.free()
		# load, а не BaseBridge.MODEL: прямая ссылка замкнула бы скрипты в круг.
		var top: Node = load("res://assets/models/center_base/bridge.glb").instantiate()
		if town.bridge.is_open():
			faces.append_array(town.bridge.get_place() * (top.find_child("Shell") as MeshInstance3D).mesh.get_faces())
		var nest: PackedVector3Array = (top.find_child("Nest") as MeshInstance3D).mesh.get_faces()
		for place: Transform3D in town.get_nest_places():
			faces.append_array(place * nest)
		top.free()
		var solid := ConcavePolygonShape3D.new()
		solid.set_faces(faces)
		_forts[key] = solid
	return _forts[key]
