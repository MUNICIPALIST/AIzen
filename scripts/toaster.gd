class_name Toaster
extends RefCounted
## Режим «Тостер»: игра идёт даже без видеокарты, картинку рисует процессор.
## Всё красится ровными цветами, нет теней, ламп, снега, мелочей и частиц.
## Правила боя те же. Overlay зовёт simplify для каждого нового узла.

const PAINT: Shader = preload("res://scripts/toaster.gdshader")
const GROUND: Shader = preload("res://scripts/toaster_ground.gdshader")
## С этим ключом игра уже перезапущена, второй раз не нужно.
const RESTARTED_ARGUMENT: String = "--toaster"
## Сколько строк в трёхмерной картинке. Надписи остаются чёткими.
const LINES: float = 300.0
## Дальше этого мелкие вещи не рисуем: доля от их размера.
const FAR_PER_METER: float = 26.0
## Какой параметр материала считать его цветом.
const COLOR_NAMES: Array[String] = ["light", "tint", "color", "color_a", "pale", "main_color"]
## Земля и небо для каждого стиля карты.
const GROUNDS: Array[Color] = [Color(0.8, 0.85, 0.92), Color(0.36, 0.35, 0.31), Color(0.72, 0.45, 0.27), Color(0.27, 0.4, 0.16), Color(0.14, 0.12, 0.12), Color(0.24, 0.4, 0.42)]
const ROADS: Array[Color] = [Color(0.38, 0.4, 0.44), Color(0.22, 0.22, 0.22), Color(0.5, 0.33, 0.22), Color(0.34, 0.31, 0.26), Color(0.25, 0.23, 0.23), Color(0.36, 0.32, 0.46)]
const SKIES: Array[Color] = [Color(0.55, 0.68, 0.85), Color(0.42, 0.46, 0.5), Color(0.85, 0.6, 0.42), Color(0.5, 0.68, 0.85), Color(0.35, 0.16, 0.12), Color(0.45, 0.4, 0.72)]

## Врагов и героев видно издалека: у каждого свой цвет.
const HERO_COLOR := Color(0.88, 0.9, 0.95)
const FOE_COLOR := Color(0.95, 0.3, 0.18)
const FRIEND_COLOR := Color(0.25, 0.55, 1.0)
## Насколько грубее брать модели вдали, в точках экрана.
const COARSE: float = 5.0

static var is_on: bool = false

static var _paints: Dictionary = {}
static var _averages: Dictionary = {}
static var _ground: ShaderMaterial
static var _boulder: SphereMesh


## Без видеокарты упрощённый способ рисования быстрее на четверть, но выбрать
## его можно только при запуске. Поэтому готовая игра один раз перезапускается.
static func needs_restart() -> bool:
	return is_on and is_needed() and not OS.has_feature("editor") \
			and RenderingServer.get_current_rendering_method() == "forward_plus" \
			and not RESTARTED_ARGUMENT in OS.get_cmdline_user_args()


static func restart(tree: SceneTree) -> void:
	var arguments: PackedStringArray = ["--rendering-method", "mobile", "--"]
	arguments.append_array(OS.get_cmdline_user_args())
	arguments.append(RESTARTED_ARGUMENT)
	if OS.create_process(OS.get_executable_path(), arguments) > 0:
		tree.quit()


## Есть ли у компьютера видеокарта. Без неё Windows рисует процессором.
static func is_needed() -> bool:
	return RenderingServer.get_video_adapter_type() == RenderingDevice.DEVICE_TYPE_CPU


## Под этим именем узел помнит, каким был до упрощения.
const WAS: String = "toaster_was"
const WORLD_SETTINGS: Array[String] = ["background_mode", "background_color", "ambient_light_source", "reflected_light_source", "tonemap_mode", "tonemap_exposure", "adjustment_enabled", "fog_enabled"]
const LOOK: Array[String] = ["cast_shadow", "gi_mode", "lod_bias", "material_overlay", "visibility_range_end", "visibility_range_end_margin", "layers"]


## Запоминает узел перед упрощением. Второй раз не пишем: он уже упрощён.
static func _remember(node: Node, names: Array[String]) -> void:
	if node.has_meta(WAS):
		return
	var was: Dictionary = {}
	for id: String in names:
		was[id] = node.get(id)
	if node is GeometryInstance3D:
		was.override = node.material_override
	if node is MeshInstance3D and node.mesh:
		was.surfaces = range(node.get_surface_override_material_count()).map(func(i: int) -> Material: return node.get_surface_override_material(i))
	node.set_meta(WAS, was)


## Возвращает узлу прежний вид. Чужую краску не трогаем: её надели уже в бою.
static func restore(node: Node) -> void:
	if not node.has_meta(WAS):
		return
	var was: Dictionary = node.get_meta(WAS)
	node.remove_meta(WAS)
	if node is WorldEnvironment:
		for id: String in WORLD_SETTINGS:
			node.environment.set(id, was[id])
		return
	if was.has("mesh"):
		node.mesh = was.mesh
		node.transform = was.transform
	if was.has("override") and (_is_paint(node.material_override) or node.material_override == null):
		node.material_override = was.override
	if was.has("surfaces"):
		for i in mini(was.surfaces.size(), node.get_surface_override_material_count()):
			if _is_paint(node.get_surface_override_material(i)):
				node.set_surface_override_material(i, was.surfaces[i])
	for id: String in was:
		if id in ["mesh", "transform", "override", "surfaces"]:
			continue
		# Плёнку вспышки мог уже надеть сам враг.
		if id == "material_overlay" and node.material_overlay:
			continue
		node.set(id, was[id])


static func _is_paint(material: Material) -> bool:
	return material is ShaderMaterial and material.shader in [PAINT, GROUND]


## Игрок сменил качество прямо в бою: приводим к нему всё, что уже есть на карте.
static func refresh(tree: SceneTree) -> void:
	var scene: Node = tree.current_scene
	if scene == null:
		return
	if is_on:
		simplify_all(scene)
	else:
		for kind: String in ["Node3D", "WorldEnvironment"]:
			for node: Node in tree.root.find_children("*", kind, true, false):
				restore(node)
		_paints.clear()
		# Кто при «Тостере» не включался вовсе, начинает работать сейчас.
		tree.call_group("toaster_asleep", "wake_up")
	tree.call_group("map_ruin", "redress")


## Краска для материала: нужна зданиям, у которых рисунок дыр свой.
static func get_paint(source: Material) -> Material:
	return source if _is_simple(source) else _paint_for(source, false)


## Упрощает всё, что уже стоит в уровне.
static func simplify_all(root: Node) -> void:
	simplify(root)
	for node: Node in root.find_children("*", "Node3D", true, false):
		simplify(node)
	for node: Node in root.find_children("*", "WorldEnvironment", true, false):
		simplify(node)


static func simplify(node: Variant) -> void:
	if not is_instance_valid(node) or not is_on:
		return
	if node is WorldEnvironment:
		strip_world(node)
	elif node is Decal or node is ReflectionProbe or node is GroundMarks:
		_remember(node, ["visible"])
		node.hide()
	elif node is MapDressing:
		# Сам узел нужен карте, а камни и сугробы нет.
		for thing: Node in node.get_children():
			if thing is GeometryInstance3D:
				_remember(thing, LOOK)
				thing.layers = 0
	elif node is Light3D:
		# Свет никто не увидит: краска его не считает.
		_remember(node, ["light_cull_mask", "shadow_enabled", "visible"])
		node.light_cull_mask = 0
		node.shadow_enabled = false
		node.hide()
	elif node is GPUParticles3D:
		_remember(node, ["amount", "process_mode", "layers", "emitting"])
		if node.one_shot:
			(node.get_meta(WAS) as Dictionary).erase("emitting")
		node.emitting = false
		node.amount = 1
		node.process_mode = Node.PROCESS_MODE_DISABLED
		node.layers = 0
	elif node is MultiMeshInstance3D and node.get_parent() is MapStyle:
		_remember(node, LOOK)
		node.layers = 0
	elif node is GeometryInstance3D and not node is Label3D:
		_simplify_mesh(node)


static func strip_world(world: WorldEnvironment) -> void:
	var environment: Environment = world.environment
	if environment == null:
		return
	if not world.has_meta(WAS):
		var was: Dictionary = {}
		for id: String in WORLD_SETTINGS:
			was[id] = environment.get(id)
		world.set_meta(WAS, was)
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = SKIES[_get_style()]
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	environment.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	environment.tonemap_exposure = 1.0
	environment.adjustment_enabled = false
	environment.glow_enabled = false
	environment.fog_enabled = false
	environment.volumetric_fog_enabled = false
	environment.ssao_enabled = false
	environment.ssil_enabled = false
	environment.ssr_enabled = false


static func _get_style() -> int:
	return GameSettings.map_style if GameSettings.map_style < StyleList.CHANGING else 0


static func _simplify_mesh(node: GeometryInstance3D) -> void:
	_remember(node, LOOK)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	node.lod_bias = 0.35
	node.material_overlay = null
	if node is CSGShape3D:
		if node.name == "Ground":
			node.material_override = _get_ground(node.material)
		else:
			node.material_override = _paint_for(node.material, false)
		return
	var is_gun: bool = _is_in_hands(node)
	# Мелочь вдали занимает меньше точки, а процессор на неё тратится.
	if not is_gun:
		var size: float = node.get_aabb().size.length() * node.global_basis.get_scale().x if node.is_inside_tree() else 1.0
		var limit: float = clampf(size * FAR_PER_METER, 18.0, 400.0)
		if node.visibility_range_end <= 0.0 or node.visibility_range_end > limit:
			node.visibility_range_end = limit
			node.visibility_range_end_margin = 0.0
	var mark: Color = _get_mark(node)
	if mark == FOE_COLOR or mark == FRIEND_COLOR:
		node.lod_bias = 0.1
	if node.name == "Suit":
		# Боец всё время перед глазами: грубая модель выглядит мятой.
		node.lod_bias = 0.8
		# И краску свою он сохраняет.
		if mark == HERO_COLOR:
			mark = Color.WHITE
	if node is MeshInstance3D and node.mesh:
		if _is_rock(node):
			_swap_rock(node)
		for i in node.mesh.get_surface_count():
			var source: Material = node.get_active_material(i)
			if _is_simple(source):
				continue
			if node.material_override:
				node.material_override = _paint_for(source, is_gun, mark)
				break
			node.set_surface_override_material(i, _paint_for(source, is_gun, mark))
	elif node is MultiMeshInstance3D and node.multimesh and node.multimesh.mesh:
		node.material_override = _paint_for(node.material_override if node.material_override else node.multimesh.mesh.surface_get_material(0), false)


## Материал с такой пометкой «Тостер» не трогает: его цвет меняется в бою.
const KEEP: String = "toaster_keep"


## Прозрачное и светящееся без текстур и так дешёвое: лучи, кольца, стекло прицела.
static func _is_simple(source: Material) -> bool:
	if source == null:
		return false
	if source is ShaderMaterial:
		return source.shader == PAINT or source.has_meta(KEEP) or source.shader.code.contains("blend_") or source.shader.code.contains("unshaded")
	return source is BaseMaterial3D and (source.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or source.has_meta(KEEP))


## Скала из десятков тысяч треугольников превращается в гранёный камень того же размера.
static func _is_rock(node: MeshInstance3D) -> bool:
	var path: String = node.mesh.resource_path
	if path.contains("cliff") or path.contains("boulder"):
		return true
	var source: Material = node.get_active_material(0)
	# Колонны и базальт тоже из камня, но форма у них своя.
	if source and source.get_meta("kind", "") in ["ruin", "basalt"]:
		return false
	return source is ShaderMaterial and source.shader and source.shader.resource_path.ends_with("/rock.gdshader")


static func _swap_rock(node: MeshInstance3D) -> void:
	if _boulder == null:
		_boulder = SphereMesh.new()
		_boulder.radial_segments = 7
		_boulder.rings = 3
	var paint: Material = _paint_for(node.get_active_material(0), false)
	var box: AABB = node.mesh.get_aabb()
	var was: Dictionary = node.get_meta(WAS)
	was.mesh = node.mesh
	was.transform = node.transform
	node.mesh = _boulder
	node.material_override = paint
	node.transform *= Transform3D(Basis.from_scale(box.size * 1.08), box.get_center())


static func _get_my_team(node: Node) -> int:
	var camera: Camera3D = node.get_viewport().get_camera_3d() if node.is_inside_tree() else null
	var hero: Node = camera
	while hero and not hero is Player:
		hero = hero.get_parent()
	return hero.team if hero else 0


## Чья это модель: по цвету сразу видно, свой или враг.
static func _get_mark(node: Node) -> Color:
	var parent: Node = node.get_parent()
	while parent:
		if parent is ViewModel:
			return Color.WHITE
		if parent is Player:
			return HERO_COLOR
		if parent is Robot:
			return FRIEND_COLOR if parent.team == _get_my_team(node) else FOE_COLOR
		parent = parent.get_parent()
	return Color.WHITE


static func _is_in_hands(node: Node) -> bool:
	var parent: Node = node.get_parent()
	while parent:
		if parent is ViewModel:
			return true
		parent = parent.get_parent()
	return false


static func _get_ground(source: Material) -> ShaderMaterial:
	if _ground == null:
		_ground = ShaderMaterial.new()
		_ground.shader = GROUND
	if source is ShaderMaterial:
		_ground.set_shader_parameter("lanes", source.get_shader_parameter("lanes"))
		var area: Variant = source.get_shader_parameter("area")
		_ground.set_shader_parameter("area", area if area != null else Vector4(-36.5, -52.5, 73.0, 105.0))
	_ground.set_shader_parameter("open", GROUNDS[_get_style()])
	_ground.set_shader_parameter("road", ROADS[_get_style()])
	return _ground


static func _paint_for(source: Material, is_gun: bool, mark: Color = Color.WHITE) -> ShaderMaterial:
	var key: Array = [source, is_gun, mark]
	if not _paints.has(key):
		var paint := ShaderMaterial.new()
		paint.shader = PAINT
		var shine := Color.BLACK
		if source is BaseMaterial3D and source.emission_enabled:
			shine = source.emission
		paint.set_shader_parameter("color", _get_color(source) if mark == Color.WHITE else mark.darkened(0.35 * (1.0 - _get_color(source).get_luminance())))
		paint.set_shader_parameter("shine", shine)
		paint.set_shader_parameter("fov", ViewModel.FOV if is_gun else 0.0)
		_paints[key] = paint
	return _paints[key]


static func _get_color(source: Material) -> Color:
	if source is BaseMaterial3D:
		return source.albedo_color * _get_average(source.albedo_texture)
	if source is ShaderMaterial:
		var color := Color.WHITE
		for id: String in COLOR_NAMES:
			var value: Variant = source.get_shader_parameter(id)
			if value is Color:
				color = value
				break
			if value is Vector3:
				color = Color(value.x, value.y, value.z)
				break
		for id: String in ["albedo_texture", "albedo_map"]:
			if source.get_shader_parameter(id) is Texture2D:
				return color * _get_average(source.get_shader_parameter(id))
		return color if color != Color.WHITE else Color(0.55, 0.57, 0.6)
	return Color(0.55, 0.57, 0.6)


## Средний цвет картинки: сжимаем её до одной точки.
static func _get_average(texture: Texture2D) -> Color:
	if texture == null:
		return Color.WHITE
	if not _averages.has(texture):
		var color := Color(0.5, 0.5, 0.5)
		var image: Image = texture.get_image()
		if image and not image.is_empty():
			if image.is_compressed():
				image.decompress()
			# Уменьшаем вдвое шаг за шагом: так в цвет попадает вся картинка, а не одна точка.
			while mini(image.get_width(), image.get_height()) > 1:
				image.shrink_x2()
			image.resize(1, 1, Image.INTERPOLATE_BILINEAR)
			color = image.get_pixel(0, 0)
		_averages[texture] = Color(color, 1.0)
	return _averages[texture]
