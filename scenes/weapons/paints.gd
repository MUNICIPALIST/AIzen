class_name Paints
extends RefCounted
## Раскраски оружия: только вид, на бой не влияют.
## Чтобы добавить свою, допиши строку в LIST. Не больше 16: номер идёт по сети
## четырьмя битами. Порядок не меняй, иначе у игроков сменится выбранная.

const SHADER: Shader = preload("res://scenes/weapons/paint.gdshader")
enum Pattern { SOLID, CAMO, STRIPES, HEX, CARBON }

## level — с какого уровня, stat и count — что нужно сделать за всё время.
const LIST: Array[Dictionary] = [
	{"title": "Заводская"},
	{"title": "Песок", "level": 2, "pattern": Pattern.CAMO, "a": Color(0.62, 0.46, 0.27), "b": Color(0.4, 0.27, 0.15), "c": Color(0.76, 0.63, 0.43)},
	{"title": "Арктика", "level": 3, "pattern": Pattern.CAMO, "a": Color(0.82, 0.87, 0.92), "b": Color(0.36, 0.5, 0.63), "c": Color(0.6, 0.71, 0.8)},
	{"title": "Лес", "level": 5, "pattern": Pattern.CAMO, "a": Color(0.2, 0.3, 0.13), "b": Color(0.07, 0.1, 0.06), "c": Color(0.36, 0.33, 0.17)},
	{"title": "Гонка", "level": 7, "pattern": Pattern.STRIPES, "a": Color(0.85, 0.86, 0.88), "b": Color(0.95, 0.27, 0.05), "c": Color(0.06, 0.07, 0.09)},
	{"title": "Неон", "level": 9, "pattern": Pattern.HEX, "a": Color(0.05, 0.05, 0.1), "b": Color(0.1, 0.85, 1.0), "c": Color(0.95, 0.15, 0.8), "glow": 2.2},
	{"title": "Карбон", "level": 11, "pattern": Pattern.CARBON, "a": Color(0.035, 0.037, 0.042), "b": Color(0.13, 0.135, 0.15), "c": Color(0.75, 0.08, 0.06), "roughness": 0.28},
	{"title": "Рубин", "level": 14, "pattern": Pattern.SOLID, "a": Color(0.6, 0.02, 0.05), "b": Color(0.2, 0.0, 0.03), "c": Color(0.9, 0.7, 0.35), "metallic": 0.85, "roughness": 0.2},
	{"title": "Золото", "level": 20, "pattern": Pattern.SOLID, "a": Color(1.0, 0.71, 0.25), "b": Color(0.7, 0.4, 0.1), "c": Color(0.08, 0.07, 0.06), "metallic": 1.0, "roughness": 0.2},
	{"title": "Титан", "stat": "hard_bosses", "count": 1, "hint": "Уничтожь титана на «Опасной» или «Кошмаре»", "pattern": Pattern.STRIPES, "a": Color(0.32, 0.35, 0.39), "b": Color(0.12, 0.5, 1.0), "c": Color(0.08, 0.09, 0.11), "metallic": 0.7, "roughness": 0.35, "glow": 0.6},
	{"title": "Затмение", "stat": "nightmare_wins", "count": 1, "hint": "Победи на «Кошмаре»", "pattern": Pattern.HEX, "a": Color(0.02, 0.015, 0.02), "b": Color(1.0, 0.16, 0.04), "c": Color(1.0, 0.55, 0.1), "glow": 3.0},
]

static var _materials: Dictionary = {}


## Что нужно, чтобы открыть раскраску.
static func get_condition(index: int) -> String:
	return LIST[index].get("hint", "Уровень %d" % LIST[index].get("level", 1))


## Красит модель: меняются только металлические части, огоньки остаются.
static func apply(model: Node3D, index: int) -> void:
	if index <= 0 or index >= LIST.size():
		return
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		for i in mesh.mesh.get_surface_count():
			var source: Material = mesh.mesh.surface_get_material(i)
			if is_metal(source):
				mesh.set_surface_override_material(i, get_material(source, index))


## Прицелы и другие обвесы остаются чёрными, как настоящие.
static func is_metal(source: Material) -> bool:
	if source and (source.resource_path.contains("/sights_") or source.resource_path.contains("/attachments_")):
		return false
	return source is ORMMaterial3D and source.albedo_texture != null and not source.emission_enabled


## Одна копия на каждую пару «металл и раскраска».
## fov — особый угол обзора пушки в руках, ноль — обычный.
static func get_material(source: ORMMaterial3D, index: int, fov: float = 0.0) -> ShaderMaterial:
	var key: Array = [source, index, fov]
	if key not in _materials:
		var look: Dictionary = LIST[index]
		var paint := ShaderMaterial.new()
		paint.shader = SHADER
		paint.set_shader_parameter("albedo_map", source.albedo_texture)
		paint.set_shader_parameter("orm_map", source.orm_texture)
		paint.set_shader_parameter("normal_map", source.normal_texture)
		paint.set_shader_parameter("color_a", look.a)
		paint.set_shader_parameter("color_b", look.b)
		paint.set_shader_parameter("color_c", look.c)
		paint.set_shader_parameter("pattern", look.pattern)
		paint.set_shader_parameter("paint_metallic", look.get("metallic", 0.15))
		paint.set_shader_parameter("paint_roughness", look.get("roughness", 0.5))
		paint.set_shader_parameter("glow", look.get("glow", 0.0))
		paint.set_shader_parameter("fov", fov)
		_materials[key] = paint
	return _materials[key]
