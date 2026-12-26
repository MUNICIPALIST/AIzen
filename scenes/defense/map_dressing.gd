class_name MapDressing
extends Node3D
## Доводит карту до ума при запуске: потёртый металл вместо гладкой краски,
## сугробы у стен, камни, хлам и кабели на земле. Столкновений у этого нет.
## Всё расставляется по зерну: у всех игроков карта одинаковая.

const WORN: Shader = preload("res://scenes/defense/worn.gdshader")
const MASK: Texture2D = preload("res://assets/models/shared/worn_mask.png")
const NORMAL: Texture2D = preload("res://assets/models/shared/worn_normal.png")
const SNOW_NORMAL: Texture2D = preload("res://assets/models/snow_base/textures/snow_02_normal.jpg")
const CLUTTER: PackedScene = preload("res://assets/models/shared/clutter.glb")
const SNOW: Material = preload("res://scenes/defense/snow_drift.tres")
const PROPS: PackedScene = preload("res://assets/models/props/props.glb")
## Скалам и валунам — свой материал: трещины вблизи и снег на уступах.
const ROCKS: Dictionary[String, Material] = {
	"drone_rock_02": preload("res://scenes/defense/rock_cliff.tres"),
	"namaqualand_rocks_02": preload("res://scenes/defense/rock_small.tres"),
	"boulder_02": preload("res://scenes/defense/rock_rocks.tres"),
	"boulder_03": preload("res://scenes/defense/rock_boulder.tres"),
	"rock_stone_a": preload("res://scenes/defense/rock_stone_a.tres"),
	"rock_stone_b": preload("res://scenes/defense/rock_stone_b.tres"),
	"rock_stone_c": preload("res://scenes/defense/rock_stone_c.tres"),
	"rock_ridge": preload("res://scenes/defense/rock_ridge.tres"),
}
const CAP: Material = preload("res://scenes/defense/snow_cap.tres")
const CONCRETE: Material = preload("res://assets/models/snow_base/base_concrete.tres")
## Цвет, металл, шероховатость, потёртость по имени материала модели.
const LOOKS: Dictionary[String, Array] = {
	"t_paint": [Color(0.5, 0.53, 0.55), 0.1, 0.55, 1.0],
	"t_metal": [Color(0.13, 0.14, 0.16), 0.5, 0.55, 0.55],
	"t_steel": [Color(0.4, 0.42, 0.45), 0.9, 0.36, 0.7],
	"t_accent": [Color(0.72, 0.4, 0.06), 0.1, 0.5, 1.2],
	"t_orange": [Color(0.75, 0.28, 0.06), 0.1, 0.5, 1.2],
	# Детали стилей карты (map_style.gd).
	"trim": [Color(0.17, 0.18, 0.21), 0.1, 0.6, 0.6],
	"t_rust": [Color(0.24, 0.12, 0.07), 0.35, 0.8, 1.2],
	"t_green": [Color(0.2, 0.23, 0.13), 0.1, 0.6, 1.0],
	"t_brass": [Color(0.6, 0.42, 0.16), 0.9, 0.35, 0.4],
	# Обшивка огромных вещей: листы на ней крупнее.
	"hull": [Color(0.55, 0.57, 0.59), 0.15, 0.55, 0.9],
	"hull_dark": [Color(0.13, 0.14, 0.16), 0.4, 0.6, 0.6],
	"hull_rust": [Color(0.27, 0.13, 0.07), 0.3, 0.8, 1.1],
	"hull_base": [Color(0.2, 0.21, 0.23), 0.1, 0.7, 0.6],
	"burnt": [Color(0.075, 0.065, 0.06), 0.2, 0.85, 0.7],
	"bark": [Color(0.13, 0.09, 0.06), 0.0, 0.95, 0.4],
	"wood": [Color(0.22, 0.16, 0.11), 0.0, 0.9, 0.2],
	"cloth": [Color(0.42, 0.35, 0.23), 0.0, 0.95, 0.1],
	"cloth_dark": [Color(0.03, 0.03, 0.035), 0.0, 0.4, 0.1],
	"bone": [Color(0.75, 0.66, 0.52), 0.0, 0.8, 0.1],
}
## Краска у разных построек разная, чтобы карта не была одного цвета.
const PAINTS: Array[Color] = [
	Color(0.6, 0.63, 0.65), Color(0.32, 0.42, 0.49), Color(0.53, 0.49, 0.39),
]
## Вещи, которые крутятся: рисунок по миру на них поплыл бы.
const MOVING: Array[String] = ["Ring", "Spin", "Field", "Dish"]
const FAR: float = 55.0

@export var seed_value: int = 7
## Прямоугольник карты: половина ширины и половина длины.
@export var half_size := Vector2(48, 48)
@export var stones: int = 260
## Что обложить снегом.
@export var snowy: Array[Node3D] = []
## Что перекрасить.
@export var roots: Array[Node3D] = []
## Между чем протянуть кабели: пары точек на земле.
@export var cables: PackedVector2Array = []

var _random := RandomNumberGenerator.new()
var _materials: Dictionary = {}
var _batches: Dictionary = {}
var _meshes: Dictionary = {}


func _ready() -> void:
	if Network.mode == Network.Mode.SERVER:
		return
	if Toaster.is_on:
		add_to_group("toaster_asleep")
		return
	_start()


func wake_up() -> void:
	remove_from_group("toaster_asleep")
	_start()


func _start() -> void:
	add_to_group("graphics_listener")
	add_to_group(LoadingScreen.PART)
	_random.seed = seed_value
	var clutter: Node = CLUTTER.instantiate()
	for mesh: MeshInstance3D in clutter.find_children("*", "MeshInstance3D", true, false):
		_meshes[String(mesh.name)] = mesh.mesh
	clutter.free()
	var props: Node = PROPS.instantiate()
	for mesh: MeshInstance3D in props.find_children("*", "MeshInstance3D", true, false):
		_meshes[String(mesh.name)] = mesh.mesh
	props.free()
	for root in roots:
		for mesh: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
			_wear(mesh)
	# Невидимые стены карты появляются не в первом кадре.
	for i in 3:
		await get_tree().physics_frame
	if not is_inside_tree():
		return
	for root in snowy:
		for child in root.get_children():
			_pile_snow(child as Node3D)
	_place_barriers()
	_scatter_stones()
	_scatter_crumbs()
	for i in range(0, cables.size() - 1, 2):
		_lay_cable(cables[i], cables[i + 1])
	_flush()
	refresh_graphics()
	remove_from_group(LoadingScreen.PART)


## Дальше или ближе видно мелочи: зависит от качества картинки.
func refresh_graphics() -> void:
	var ground: ShaderMaterial = (get_parent().get_node("Geometry/Ground") as CSGBox3D).material as ShaderMaterial
	if ground:
		ground.set_shader_parameter("wet", Graphics.ICE_AMOUNT[Graphics.values.detail])
	var detail: int = Graphics.values.detail
	for thing: GeometryInstance3D in find_children("*", "GeometryInstance3D", false, false):
		thing.visible = detail >= int(thing.get_meta("layer", 0)) and not thing.get_meta("is_gone", false)
		if not thing.has_meta("range"):
			thing.set_meta("range", thing.visibility_range_end)
		thing.visibility_range_end = thing.get_meta("range") * Graphics.get_detail_range()


## Меняет гладкую краску на потёртую.
func _wear(mesh: MeshInstance3D) -> void:
	for word in MOVING:
		if word in String(mesh.name) or word in String(mesh.get_parent().name):
			return
	var place: Vector3 = mesh.global_position
	var paint: int = absi(int(place.x * 7.3 + place.z * 3.1)) % PAINTS.size()
	var is_changed: bool = false
	for i in mesh.mesh.get_surface_count():
		var material: Material = mesh.mesh.surface_get_material(i)
		if material == null:
			continue
		var kind: String = material.resource_name
		if kind.is_empty():
			kind = material.resource_path.get_file().get_basename()
		if ROCKS.has(kind):
			mesh.set_surface_override_material(i, ROCKS[kind])
			is_changed = true
		elif LOOKS.has(kind):
			var own := material as StandardMaterial3D
			var tint: Color = own.albedo_color if own and kind in ["t_accent", "t_orange"] else Color.BLACK
			# Разметка посадочной площадки должна быть видна.
			mesh.set_surface_override_material(i, get_worn(kind, paint, tint, 0.0 if mesh.name == "Pad" else 1.0))
			is_changed = true
	# Снег уже есть в самом материале: второй слой не нужен.
	if is_changed:
		mesh.material_overlay = null


func get_worn(kind: String, paint: int, own := Color.BLACK, snow: float = 1.0) -> ShaderMaterial:
	var key: String = "%s %d %s %.1f" % [kind, paint if kind == "t_paint" else 0, own, snow]
	if not _materials.has(key):
		_materials[key] = make_worn(kind, paint, own, snow)
	return _materials[key]


static func make_worn(kind: String, paint: int, own := Color.BLACK, snow: float = 1.0) -> ShaderMaterial:
	var look: Array = LOOKS[kind]
	var material := ShaderMaterial.new()
	material.shader = WORN
	material.set_shader_parameter("tint", PAINTS[paint] if kind == "t_paint" else look[0] if own == Color.BLACK else own.darkened(0.25))
	material.set_shader_parameter("snow", snow)
	# Стиль карты перекрашивает постройки, а мелочь почти не трогает.
	material.set_shader_parameter("repaint_share", 1.0 if kind in ["t_paint", "hull"] else 0.25 if kind.begins_with("t_") else 0.0)
	material.set_shader_parameter("metal", look[1])
	material.set_shader_parameter("roughness", look[2])
	material.set_shader_parameter("wear", look[3])
	material.set_shader_parameter("mask_texture", MASK)
	material.set_shader_parameter("normal_texture", NORMAL)
	material.set_shader_parameter("snow_normal", SNOW_NORMAL)
	# На ткани, кости и обгоревшей броне мелкие швы листов ни к чему.
	material.set_shader_parameter("tile_size", 8.0 if kind.begins_with("hull") else 9.0 if kind in ["burnt", "bone", "wood", "cloth", "cloth_dark"] else 2.4)
	return material


## Наметает снег у подножия вещи: без него она будто висит над землёй.
func _pile_snow(thing: Node3D) -> void:
	if thing == null or not thing.visible:
		return
	var box := AABB()
	var has_box: bool = false
	var meshes: Array[Node] = thing.find_children("*", "MeshInstance3D", true, false)
	if thing is MeshInstance3D:
		meshes.append(thing)
	var to_thing: Transform3D = thing.global_transform.affine_inverse()
	for mesh: MeshInstance3D in meshes:
		if mesh.mesh == null:
			continue
		var part: AABB = to_thing * mesh.global_transform * mesh.mesh.get_aabb()
		box = box.merge(part) if has_box else part
		has_box = true
	if not has_box:
		return
	var bottom: Vector3 = thing.global_transform * Vector3(box.get_center().x, box.position.y, box.get_center().z)
	var size: Vector3 = box.size * thing.global_transform.basis.get_scale()
	if bottom.y > 0.35 or size.y < 0.3 or maxf(size.x, size.z) < 0.4 or maxf(size.x, size.z) > 22.0:
		return
	var basis: Basis = thing.global_transform.basis.orthonormalized()
	var count: int = clampi(int((size.x + size.z) * 0.7), 1, 9)
	for i in count:
		# Точка на краю основания.
		var along: float = _random.randf_range(-0.5, 0.5)
		var side: float = signf(_random.randf() - 0.5)
		var edge := Vector3(along * size.x, 0, side * size.z * 0.5)
		if _random.randf() < size.z / (size.x + size.z):
			edge = Vector3(side * size.x * 0.5, 0, along * size.z)
		var spot: Vector3 = bottom + basis * edge
		spot.y = 0.0
		var wide: float = _random.randf_range(0.5, 1.0) * clampf(size.y * 0.6, 0.4, 1.9)
		_add("Drift%d" % _random.randi_range(0, 2), spot, _random.randf() * TAU, Vector3(wide * 1.3, wide * _random.randf_range(0.1, 0.24), wide))
	# Рядом с крупными вещами лежит всякий хлам.
	if thing.is_in_group("covers") or size.x > 5.0:
		for i in _random.randi_range(0, 2):
			var out: Vector3 = basis * Vector3(_random.randf_range(-0.6, 0.6) * size.x, 0, signf(_random.randf() - 0.5) * (size.z * 0.5 + _random.randf_range(0.4, 1.0)))
			var spot: Vector3 = Vector3(bottom.x, 0, bottom.z) + out
			if is_free(spot, 0.5):
				var kind: String = ["Pallet", "Barrel", "Crate", "Scrap", "Jerrycan", "Barrel", "Crate", "Pipes", "Toolbox", "Compressor"][_random.randi_range(0, 9)]
				_add(kind, spot, _random.randf() * TAU, Vector3.ONE)


## Вместо гладких бетонных кубиков на дорогах ставит побитые блоки.
## Столкновения остаются от кубика: его только перестают рисовать.
func _place_barriers() -> void:
	for block: CSGBox3D in get_parent().get_node("Geometry").find_children("*", "CSGBox3D", false):
		if not block.visible or block.material != CONCRETE or block.position.y > 0.8 or block.size.y > 1.35 or minf(block.size.x, block.size.z) > 1.1:
			continue
		var is_turned: bool = block.size.z > block.size.x
		var length: float = maxf(block.size.x, block.size.z)
		var count: int = maxi(roundi(length / 1.8), 1)
		var stretch := Vector3(length / count / 1.55, block.size.y / 0.83, minf(block.size.x, block.size.z) / 0.64)
		var along: Vector3 = block.global_basis * (Vector3.BACK if is_turned else Vector3.RIGHT)
		var bottom: Vector3 = block.global_position - Vector3.UP * block.size.y * 0.5
		for i in count:
			var turn: float = block.global_rotation.y + (PI / 2.0 if is_turned else 0.0) + (PI if _random.randf() < 0.5 else 0.0) + _random.randf_range(-0.03, 0.03)
			_add("Barrier", bottom + along * (i + 0.5 - count * 0.5) * length / count, turn, stretch)
		block.visible = false


func _scatter_stones() -> void:
	for i in stones:
		var spot := Vector3(_random.randf_range(-1, 1) * half_size.x, 0, _random.randf_range(-1, 1) * half_size.y)
		# У базы чисто: там ходят и строят.
		if spot.length() < 15.0 or not is_free(spot, 0.3):
			continue
		# Камни лежат кучками: один побольше и крошка вокруг.
		var big: float = _random.randf_range(0.25, 0.8)
		for k in _random.randi_range(1, 4):
			var away := Vector3(_random.randfn(0, 0.5), 0, _random.randfn(0, 0.5)) * float(k > 0)
			var size: float = big if k == 0 else big * _random.randf_range(0.25, 0.8)
			_add("Rock%d" % _random.randi_range(0, 3), spot + away, _random.randf() * TAU, Vector3.ONE * size * 1.4)
		if _random.randf() < 0.35:
			_add("Drift%d" % _random.randi_range(0, 2), spot, _random.randf() * TAU, Vector3(big * 3.4, big * 0.32, big * 2.6))


## Каменная крошка и снежные кочки: их видно только на высоком качестве.
func _scatter_crumbs() -> void:
	for i in stones * 6:
		var spot := Vector3(_random.randf_range(-1, 1) * half_size.x, 0, _random.randf_range(-1, 1) * half_size.y)
		if spot.length() < 12.0 or not is_free(spot, 0.15):
			continue
		var layer: int = 2 if i % 3 == 0 else 3
		if _random.randf() < 0.3:
			var wide: float = _random.randf_range(0.5, 1.3)
			_add("Drift%d" % _random.randi_range(0, 2), spot, _random.randf() * TAU, Vector3(wide * 1.5, wide * 0.16, wide), layer)
			continue
		for k in _random.randi_range(2, 6):
			var away := Vector3(_random.randfn(0, 0.45), 0, _random.randfn(0, 0.45))
			_add("Rock%d" % _random.randi_range(0, 3), spot + away, _random.randf() * TAU, Vector3.ONE * _random.randf_range(0.07, 0.26), layer)


## Свободно ли место: стен и построек рядом нет.
func is_free(spot: Vector3, radius: float) -> bool:
	if Building.covers(get_tree(), spot, radius + 0.6) or not Canyon.is_open(spot, radius):
		return false
	var query := PhysicsShapeQueryParameters3D.new()
	var ball := SphereShape3D.new()
	ball.radius = radius
	query.shape = ball
	query.transform.origin = spot + Vector3.UP * (radius + 0.15)
	query.collision_mask = 1 | ExactShapes.COARSE_LAYER
	return get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


## Кабель по земле: лежит неровно, как брошенный.
func _lay_cable(from: Vector2, to: Vector2) -> void:
	var length: float = from.distance_to(to)
	var steps: int = maxi(int(length / 0.45), 4)
	var side: Vector2 = (to - from).normalized().orthogonal()
	var phase: float = _random.randf() * TAU
	var points: Array[Vector3] = []
	for i in steps + 1:
		var part: float = float(i) / steps
		var bend: float = sin(part * PI) * (sin(part * length * 0.45 + phase) * 0.7 + sin(part * length * 1.3 + phase * 2.0) * 0.22)
		var flat: Vector2 = from.lerp(to, part) + side * bend
		points.append(Vector3(flat.x, 0.03, flat.y))
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	const SIDES: int = 6
	for i in points.size():
		var ahead: Vector3 = (points[mini(i + 1, steps)] - points[maxi(i - 1, 0)]).normalized()
		var right: Vector3 = ahead.cross(Vector3.UP).normalized()
		for k in SIDES:
			var angle: float = TAU * k / SIDES
			var out: Vector3 = right * cos(angle) + Vector3.UP * sin(angle)
			tool.set_normal(out)
			tool.add_vertex(points[i] + out * 0.05)
		if i > 0:
			for k in SIDES:
				var a: int = (i - 1) * SIDES + k
				var b: int = (i - 1) * SIDES + (k + 1) % SIDES
				for index: int in [a, a + SIDES, b, b, a + SIDES, b + SIDES]:
					tool.add_index(index)
	var mesh := MeshInstance3D.new()
	mesh.mesh = tool.commit()
	mesh.material_override = get_worn("t_metal", 0, Color.BLACK, 0.0)
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh.visibility_range_end = FAR
	add_child(mesh)


## Записывает вещь в очередь: одинаковые рисуются одним махом.
func _add(kind: String, spot: Vector3, turn: float, size: Vector3, layer: int = 0) -> void:
	# Карта разбита на квадраты, чтобы не рисовать то, что за спиной.
	var key := [kind, floori(spot.x / 24.0), floori(spot.z / 24.0), layer]
	if not _batches.has(key):
		_batches[key] = [] as Array[Transform3D]
	_batches[key].append(Transform3D(Basis(Vector3.UP, turn) * Basis.from_scale(size), spot))


func _flush() -> void:
	for key: Array in _batches:
		var places: Array[Transform3D] = _batches[key]
		var kind: String = key[0]
		var multi := MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.mesh = _dress_mesh(kind)
		multi.instance_count = places.size()
		for i in places.size():
			multi.set_instance_transform(i, places[i])
		var instance := MultiMeshInstance3D.new()
		instance.multimesh = multi
		instance.set_meta("layer", key[3])
		if kind == "Barrier":
			instance.material_overlay = CAP
		instance.visibility_range_end = 90.0 if kind.begins_with("Drift") or kind == "Barrier" else FAR if key[3] == 0 else 32.0
		if kind.begins_with("Drift") or kind.begins_with("Rock"):
			instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			instance.set_meta("center", Vector2(key[1] + 0.5, key[2] + 0.5) * 24.0)
		add_child(instance)
	_batches.clear()


func _dress_mesh(kind: String) -> Mesh:
	var mesh: Mesh = _meshes[kind]
	if kind.begins_with("Drift"):
		mesh.surface_set_material(0, SNOW)
	else:
		for i in mesh.get_surface_count():
			var name_of: String = mesh.surface_get_material(i).resource_name
			if ROCKS.has(name_of):
				mesh.surface_set_material(i, ROCKS[name_of])
			elif LOOKS.has(name_of):
				mesh.surface_set_material(i, get_worn(name_of, i % PAINTS.size(), Color.BLACK, 0.0))
	return mesh
