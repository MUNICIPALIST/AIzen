class_name Building
extends Node3D
## Здание, в которое можно зайти. Стены, пол и вещи внутри собраны скриптом
## в Blender, столкновения — узлы Body. Начало координат — середина пола,
## вход смотрит в сторону +Z. Сам узел раздаёт материалы, включает свет внутри
## и отвечает на вопрос «эта точка под крышей?».

const SHADER: Shader = preload("res://scenes/buildings/building.gdshader")
const GLOW: Shader = preload("res://scenes/buildings/room_glow.gdshader")
const TEXTURES: String = "res://assets/textures/rooms/%s_%s.jpg"
## Снимок поверхности, размер рисунка в метрах и чем отличается от него.
const LOOKS: Dictionary[String, Dictionary] = {
	"clad": {"image": "cladding", "tile": Vector2(2, 3), "tint": Color(0.62, 0.66, 0.7), "repaint": 0.9, "dirt": 0.8, "metal": 0.4},
	"clad2": {"image": "blue_metal_plate", "tile": Vector2(3, 3), "tint": Color(1.5, 1.5, 1.5), "repaint": 0.75, "metal": 0.5},
	"rustclad": {"image": "green_metal_rust", "tile": Vector2(3, 3), "tint": Color(1.5, 1.5, 1.4), "repaint": 0.6, "dirt": 0.9, "metal": 0.5},
	"rustm": {"image": "rusty_metal_02", "tile": Vector2(3, 3), "repaint": 0.4, "metal": 0.6},
	"block": {"image": "concrete_layers_02", "tile": Vector2(3, 3), "tint": Color(1.1, 1.1, 1.12), "own": 0.5, "repaint": 0.6, "dirt": 0.8},
	"white": {"image": "cladding", "tile": Vector2(4, 3), "tint": Color(0.95, 0.97, 1.0), "repaint": 0.65, "metal": 0.2},
	"panel": {"image": "wallpanel", "tile": Vector2(3, 3), "tint": Color(0.62, 0.65, 0.68), "metal": 0.7, "dirt": 0.7},
	"plaster": {"image": "concrete_layers_02", "tile": Vector2(4, 4), "tint": Color(1.5, 1.45, 1.32), "own": 0.3, "band": Color(0.2, 0.42, 0.36, 1.25)},
	"labwall": {"image": "labtile", "tile": Vector2(2, 2), "tint": Color(0.82, 0.86, 0.88), "dirt": 0.35},
	"concrete2": {"image": "concrete_layers_02", "tile": Vector2(3, 3), "tint": Color(0.95, 0.95, 0.97), "own": 0.4, "dirt": 0.8},
	"ceil": {"image": "ceiling", "tile": Vector2(2.4, 2.4), "tint": Color(0.5, 0.52, 0.55), "metal": 0.6},
	"floorc": {"image": "concrete_floor_worn_001", "tile": Vector2(2.5, 2.5), "tint": Color(1.7, 1.68, 1.62), "own": 0.6, "dirt": 0.8},
	"floorstripe": {"image": "concrete_floor_worn_001", "tile": Vector2(2.5, 2.5), "tint": Color(1.25, 1.25, 1.25), "stripes": 1.0},
	"tile": {"image": "labtile", "tile": Vector2(3, 3), "tint": Color(0.42, 0.47, 0.5), "dirt": 0.6},
	"hexfloor": {"image": "ceiling", "tile": Vector2(2.4, 2.4), "tint": Color(0.36, 0.4, 0.46), "metal": 0.8, "dirt": 0.5},
	"tread": {"image": "metal_grate_rusty", "tile": Vector2(1.2, 1.2), "tint": Color(1.1, 1.05, 1.0), "own": 0.25, "metal": 0.8},
	"trim2": {"image": "blue_metal_plate", "tile": Vector2(2.5, 2.5), "tint": Color(0.9, 0.9, 0.9), "own": 0.1, "metal": 0.6, "repaint": 0.3},
}
## Мебель и рамы: ровная краска с царапинами, без больших швов и заклёпок.
const PAINTS: Dictionary[String, Array] = {
	"t_paint": [Color(0.56, 0.6, 0.62), 0.1], "t_metal": [Color(0.27, 0.29, 0.32), 0.5], "t_steel": [Color(0.55, 0.57, 0.6), 0.9],
	"t_accent": [Color(0.8, 0.45, 0.08), 0.1], "t_orange": [Color(0.72, 0.27, 0.08), 0.1], "t_green": [Color(0.3, 0.36, 0.22), 0.1],
	"t_rust": [Color(0.38, 0.22, 0.14), 0.4], "t_brass": [Color(0.72, 0.5, 0.22), 0.9], "trim": [Color(0.16, 0.17, 0.19), 0.2],
}
## Простое свечение: цвет и сила.
const LIGHTS: Dictionary[String, Array] = {
	"lampw": [Color(1.0, 0.93, 0.82), 3.0], "ledg": [Color(0.2, 1.0, 0.45), 2.5], "ledr": [Color(1.0, 0.12, 0.06), 2.5],
	"beacon": [Color(1.0, 0.1, 0.05), 4.0], "t_glow": [Color(0.3, 0.75, 1.0), 2.6],
}
## Живое свечение: вид, цвет, сила.
const SCREENS: Dictionary[String, Array] = {
	"monitor": [0, Color(0.25, 0.8, 1.0), 1.5], "mapscreen": [1, Color(0.2, 0.7, 1.0), 1.7],
	"liquid": [2, Color(0.2, 1.0, 0.45), 1.5], "liquid2": [2, Color(1.0, 0.4, 0.12), 1.5],
}
## С какого расстояния видно вещи внутри.
const PROPS_RANGE: float = 62.0

@export var title: String = ""
## Ширина, высота до крыши и глубина в метрах.
@export var size := Vector3(20, 6, 16)
## Свет, который внутри отражается от стен, когда лампы далеко.
@export var inner_light := Color(0.3, 0.33, 0.38)

static var _materials: Dictionary[String, Material] = {}
static var _faces: Dictionary[Mesh, Shape3D] = {}

## Столкновения на крыше: рухнуло здание — нет и их.
var tops: Array[CollisionShape3D] = []
var _is_alarm: bool = false
var _alarm_tween: Tween


func _ready() -> void:
	if Network.mode == Network.Mode.SERVER:
		$Model.queue_free()
		$Lights.queue_free()
		return
	for mesh: MeshInstance3D in $Model.find_children("*", "MeshInstance3D", true, false):
		var is_shell: bool = mesh.name.begins_with("Shell")
		for i in mesh.mesh.get_surface_count():
			mesh.set_surface_override_material(i, get_paint(mesh, i))
		if is_shell:
			_make_top_solid(mesh)
		if is_shell or mesh.name.begins_with("Props"):
			Team.add_exact($Body, _get_faces(mesh.mesh), global_transform.affine_inverse() * mesh.global_transform)
		if not is_shell:
			mesh.visibility_range_end = PROPS_RANGE
			mesh.visibility_range_end_margin = 4.0
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if mesh.name.begins_with("Props"):
				_make_solid(mesh)
	for lamp: OmniLight3D in $Lights.get_children():
		lamp.distance_fade_enabled = true
		lamp.distance_fade_begin = 34.0
		lamp.distance_fade_length = 14.0
		lamp.light_specular = 0.6
	# Отражениям отведено мало места: сторожкам на краю карты они не нужны.
	if not String(name).begins_with("Far"):
		_add_probe()


## Одинаковые здания делят одну форму: считать её заново долго.
func _get_faces(mesh: Mesh) -> Shape3D:
	if not _faces.has(mesh):
		_faces[mesh] = mesh.create_trimesh_shape()
	return _faces[mesh]


## Всё, что стоит на крыше: вентиляция, будки, антенны. Стены сюда не входят,
## они ломаются по кускам.
func _make_top_solid(mesh: MeshInstance3D) -> void:
	var source: PackedVector3Array = mesh.transform * mesh.mesh.get_faces()
	var faces := PackedVector3Array()
	for i in range(0, source.size(), 3):
		if minf(source[i].y, minf(source[i + 1].y, source[i + 2].y)) > size.y + 0.02:
			faces.append_array(source.slice(i, i + 3))
	if faces.is_empty():
		return
	var solid := ConcavePolygonShape3D.new()
	solid.set_faces(faces)
	var body := StaticBody3D.new()
	body.name = "TopBody"
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	shape.shape = solid
	body.add_child(shape)
	add_child(body)
	tops.append(shape)


## Мебель и станки: столкновение точно по модели. Его замечает только герой,
## враги ходят по своей карте проходов.
func _make_solid(mesh: MeshInstance3D) -> void:
	var body := StaticBody3D.new()
	body.name = "PropsBody"
	body.collision_layer = 16
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	shape.name = "Shape"
	shape.shape = _get_faces(mesh.mesh)
	body.add_child(shape)
	add_child(body)
	body.global_transform = mesh.global_transform


## Внутри не светит небо: у комнаты свой слабый свет и свои отражения.
func _add_probe() -> void:
	var probe := ReflectionProbe.new()
	probe.size = Vector3(size.x - 0.1, size.y, size.z - 0.1)
	probe.position.y = size.y * 0.5 - 0.1
	probe.interior = true
	probe.box_projection = true
	probe.blend_distance = 0.2
	probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	probe.ambient_color = inner_light
	probe.ambient_color_energy = 1.15
	probe.max_distance = 40.0
	probe.intensity = 0.8
	add_child(probe)


## Тревога: каждая вторая лампа мигает красным, остальные притушены.
func set_alarm(is_on: bool) -> void:
	if Network.mode == Network.Mode.SERVER or is_on == _is_alarm:
		return
	_is_alarm = is_on
	if _alarm_tween:
		_alarm_tween.kill()
	var lamps: Array[Node] = $Lights.get_children()
	for i in lamps.size():
		var lamp: OmniLight3D = lamps[i]
		if is_on:
			lamp.set_meta("color", lamp.light_color)
			lamp.set_meta("energy", lamp.light_energy)
			if i % 2 == 0:
				lamp.light_color = Color(1.0, 0.14, 0.07)
			else:
				lamp.light_energy *= 0.55
		else:
			lamp.light_color = lamp.get_meta("color")
			lamp.light_energy = lamp.get_meta("energy")
	if is_on:
		_alarm_tween = create_tween().set_loops()
		_alarm_tween.tween_method(_pulse_lamps, 1.1, 0.15, 0.6)
		_alarm_tween.tween_method(_pulse_lamps, 0.15, 1.1, 0.25)


func _pulse_lamps(factor: float) -> void:
	var lamps: Array[Node] = $Lights.get_children()
	for i in range(0, lamps.size(), 2):
		lamps[i].light_energy = lamps[i].get_meta("energy") * factor


## Под крышей ли точка. margin — насколько шире самого здания смотреть.
func has_inside(point: Vector3, margin: float = 0.0) -> bool:
	var own: Vector3 = to_local(point)
	return absf(own.x) < size.x * 0.5 + margin and absf(own.z) < size.z * 0.5 + margin and own.y < size.y and own.y > -1.0


## Есть ли здание над этой точкой.
static func covers(tree: SceneTree, point: Vector3, margin: float = 0.0) -> bool:
	for building: Building in tree.get_nodes_in_group("buildings"):
		if building.has_inside(point, margin):
			return true
	return false


## Обычная краска этой детали, без дыр и без упрощений.
func get_paint(mesh: MeshInstance3D, surface: int) -> Material:
	return _get_material(mesh.mesh.surface_get_material(surface).resource_name)


func _get_material(id: String) -> Material:
	# Размер комнаты нужен шейдеру, поэтому стены у каждого здания свои.
	var key: String = "%s %s" % [id, size] if LOOKS.has(id) else id
	if _materials.has(key):
		return _materials[key]
	var material: Material
	if LOOKS.has(id):
		material = _make_wall(LOOKS[id])
	elif PAINTS.has(id):
		# Снимок темнее, чем нужно: множитель 3.4 возвращает краске её яркость.
		var paint: Color = PAINTS[id][0] * 3.4
		material = _make_wall({"image": "green_metal_rust", "tile": Vector2(1.7, 1.7), "tint": paint, "own": 0.0, "metal": 0.0, "shine": PAINTS[id][1], "dirt": 0.45})
	elif SCREENS.has(id):
		material = ShaderMaterial.new()
		material.shader = GLOW
		material.set_shader_parameter("kind", SCREENS[id][0])
		material.set_shader_parameter("color", SCREENS[id][1])
		material.set_shader_parameter("power", SCREENS[id][2])
	elif LIGHTS.has(id):
		material = StandardMaterial3D.new()
		material.albedo_color = Color.BLACK
		material.emission_enabled = true
		material.emission = LIGHTS[id][0]
		material.emission_energy_multiplier = LIGHTS[id][1]
	elif id == "holo":
		material = StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		material.albedo_color = Color(0.2, 0.7, 1.0, 0.16)
	else:
		material = MapDressing.make_worn(id if MapDressing.LOOKS.has(id) else "t_metal", 0, Color.BLACK, 0.0)
	_materials[key] = material
	return material


func _make_wall(look: Dictionary) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = SHADER
	for kind: String in ["albedo", "normal", "orm"]:
		material.set_shader_parameter(kind + "_texture", load(TEXTURES % [look.image, kind]))
	material.set_shader_parameter("mask_texture", MapDressing.MASK)
	material.set_shader_parameter("snow_normal", MapDressing.SNOW_NORMAL)
	material.set_shader_parameter("tile_size", look.tile)
	material.set_shader_parameter("tint", look.get("tint", Color.WHITE))
	material.set_shader_parameter("own_color", look.get("own", 1.0))
	material.set_shader_parameter("metal", look.get("metal", 1.0))
	material.set_shader_parameter("shine", look.get("shine", 0.0))
	material.set_shader_parameter("dirt", look.get("dirt", 0.6))
	material.set_shader_parameter("repaint_share", look.get("repaint", 0.0))
	material.set_shader_parameter("stripes", look.get("stripes", 0.0))
	var band: Color = look.get("band", Color(0, 0, 0, 0))
	material.set_shader_parameter("band", Vector4(band.r, band.g, band.b, band.a))
	material.set_shader_parameter("room", Vector3(size.x * 0.5 - 0.02, size.y - 0.3, size.z * 0.5 - 0.02))
	return material
