class_name MapStyle
extends Node3D
## Стиль карты: снежная база, военная база, красная пустыня, лес,
## вулкан или чужая планета.
## Игрок выбирает один или «Меняется в бою»: тогда каждые две волны новый
## стиль расходится кругом от середины карты, вещи старого уходят под землю,
## а на их месте вырастают новые. Это только вид: стены, пути и места башен прежние.

const SNOW: int = StyleList.SNOW
const WAR: int = StyleList.WAR
const DESERT: int = StyleList.DESERT
const FOREST: int = StyleList.FOREST
const VOLCANO: int = StyleList.VOLCANO
const ALIEN: int = StyleList.ALIEN
## Порядок в режиме «Меняется в бою».
const ORDER: Array[int] = [FOREST, WAR, VOLCANO, DESERT, ALIEN, SNOW]
const WAVES_PER_STYLE: int = 2
## В «Двух базах» волн нет, там стиль меняется по времени.
const SECONDS_PER_STYLE: float = 150.0
## С какой скоростью расходится круг, метров в секунду.
const FRONT_SPEED: float = 40.0
const FRONT_END: float = 262.0
const GROW_TIME: float = 1.1
const KITS: Array[PackedScene] = [preload("res://assets/models/style/style_kit.glb"), preload("res://assets/models/style/style_kit2.glb")]
const FOLIAGE: Shader = preload("res://scenes/defense/foliage.gdshader")
const LAVA: Shader = preload("res://scenes/defense/lava.gdshader")
const STONE: Material = preload("res://scenes/defense/rock_cliff.tres")
const CONCRETE: Material = preload("res://assets/models/snow_base/base_concrete.tres")
## Замечает только герой: см. HeroBounds.
const HERO_ONLY_LAYER: int = 16
## Числа для шейдеров, смысл описан в map_style.gdshaderinc.
const NUMBERS: Array[Dictionary] = [
	{
		"cover": Vector4(1, 1, 1, 1), "stone": Vector4(1, 1, 1, 0), "ground": Vector4(0.33, 0.35, 0.38, 0),
		"paint": Vector4(1, 1, 1, 0), "glow": Vector4(0.3, 0.75, 1, 0), "extra": Vector4(1, 1, 1, 0),
	},
	{
		"cover": Vector4(0.72, 0.75, 0.78, 0.34), "stone": Vector4(0.62, 0.62, 0.6, 0), "ground": Vector4(0.125, 0.115, 0.1, 0),
		"paint": Vector4(0.24, 0.27, 0.17, 0.85), "glow": Vector4(1, 0.4, 0.12, 0), "extra": Vector4(0.7, 0, 0.7, 0),
	},
	{
		"cover": Vector4(0.72, 0.36, 0.17, 0.72), "stone": Vector4(1.45, 0.72, 0.42, 1), "ground": Vector4(0.4, 0.19, 0.1, 0),
		"paint": Vector4(0.62, 0.44, 0.27, 0.7), "glow": Vector4(1, 0.5, 0.1, 0), "extra": Vector4(0, 0, 0.95, 0),
	},
	{
		"cover": Vector4(0.24, 0.4, 0.1, 0.88), "stone": Vector4(0.78, 0.76, 0.66, 0), "ground": Vector4(0.12, 0.095, 0.05, -0.07),
		"paint": Vector4(0.42, 0.43, 0.34, 0.5), "glow": Vector4(0.45, 1, 0.45, 0), "extra": Vector4(0.12, 0, 0.72, 0),
	},
	{
		"cover": Vector4(0.16, 0.14, 0.14, 0.4), "stone": Vector4(0.42, 0.4, 0.42, 0), "ground": Vector4(0.06, 0.055, 0.058, 0),
		"paint": Vector4(0.27, 0.23, 0.22, 0.75), "glow": Vector4(1, 0.3, 0.05, 1), "extra": Vector4(0, 0, 0.5, 0),
	},
	{
		"cover": Vector4(0.2, 0.42, 0.42, 0.66), "stone": Vector4(0.62, 0.5, 0.86, 0), "ground": Vector4(0.13, 0.09, 0.19, -0.04),
		"paint": Vector4(0.5, 0.47, 0.62, 0.5), "glow": Vector4(0.2, 1, 0.8, 0.4), "extra": Vector4(0.5, 0, 0.72, 0),
	},
]
## Свет и небо каждого стиля. Чего здесь нет, берётся из Weather.LOOKS.
## calm — обычные волны по очереди, storm — вместо метели.
const LOOKS: Dictionary[int, Dictionary] = {
	WAR: {
		"calm": [{
			"sun": Color(0.95, 0.95, 0.92), "power": 2.0, "ambient": 0.58, "fog": Color(0.38, 0.42, 0.45), "mist": 0.0085,
			"zenith": Color(0.13, 0.17, 0.22), "middle": Color(0.33, 0.38, 0.42), "glow": Color(0.56, 0.58, 0.58), "snow": 0.35, "gale": 0.0,
		}, {
			"sun": Color(1.0, 0.68, 0.46), "power": 1.8, "ambient": 0.42, "fog": Color(0.3, 0.31, 0.32), "mist": 0.01,
			"zenith": Color(0.08, 0.1, 0.14), "middle": Color(0.22, 0.24, 0.27), "glow": Color(0.95, 0.42, 0.18), "snow": 0.5, "gale": 0.0, "rain": 0.55,
		}],
		"storm": {"fog": Color(0.42, 0.42, 0.41), "zenith": Color(0.2, 0.21, 0.22), "middle": Color(0.36, 0.37, 0.37), "glow": Color(0.45, 0.42, 0.38), "rain": 1.0},
	},
	DESERT: {
		"calm": [{
			"sun": Color(1.0, 0.86, 0.66), "power": 2.3, "ambient": 0.5, "fog": Color(0.78, 0.5, 0.33), "mist": 0.0055,
			"zenith": Color(0.2, 0.26, 0.38), "middle": Color(0.66, 0.48, 0.38), "glow": Color(1.0, 0.72, 0.45), "snow": 0.12, "gale": 0.0,
		}, {
			"sun": Color(1.0, 0.52, 0.26), "power": 2.1, "ambient": 0.42, "fog": Color(0.62, 0.32, 0.22), "mist": 0.008,
			"zenith": Color(0.14, 0.12, 0.26), "middle": Color(0.52, 0.27, 0.25), "glow": Color(1.0, 0.42, 0.14), "snow": 0.18, "gale": 0.0,
		}],
		"storm": {"sun": Color(1.0, 0.6, 0.3), "fog": Color(0.6, 0.33, 0.17), "zenith": Color(0.36, 0.2, 0.12), "middle": Color(0.52, 0.29, 0.16), "glow": Color(0.66, 0.38, 0.2)},
	},
	FOREST: {
		"calm": [{
			"sun": Color(1.0, 0.95, 0.82), "power": 2.4, "ambient": 0.62, "fog": Color(0.6, 0.72, 0.7), "mist": 0.0042,
			"zenith": Color(0.1, 0.28, 0.6), "middle": Color(0.44, 0.63, 0.8), "glow": Color(1.0, 0.92, 0.74), "snow": 0.1, "gale": 0.0,
		}, {
			"sun": Color(1.0, 0.74, 0.42), "power": 2.2, "ambient": 0.5, "fog": Color(0.66, 0.6, 0.44), "mist": 0.0065,
			"zenith": Color(0.13, 0.24, 0.46), "middle": Color(0.5, 0.52, 0.52), "glow": Color(1.0, 0.66, 0.3), "snow": 0.16, "gale": 0.0,
		}, {
			"sun": Color(0.86, 0.94, 0.95), "power": 1.5, "ambient": 0.6, "fog": Color(0.42, 0.5, 0.48), "mist": 0.0085,
			"zenith": Color(0.14, 0.2, 0.24), "middle": Color(0.33, 0.41, 0.42), "glow": Color(0.58, 0.62, 0.55), "snow": 0.0, "gale": 0.0, "rain": 0.75,
		}],
		"storm": {"fog": Color(0.34, 0.41, 0.38), "zenith": Color(0.12, 0.17, 0.18), "middle": Color(0.27, 0.33, 0.33), "glow": Color(0.4, 0.44, 0.38), "rain": 1.0},
	},
	VOLCANO: {
		"calm": [{
			"sun": Color(1.0, 0.8, 0.66), "power": 2.0, "ambient": 0.62, "fog": Color(0.27, 0.2, 0.185), "mist": 0.0055,
			"zenith": Color(0.1, 0.085, 0.1), "middle": Color(0.25, 0.17, 0.155), "glow": Color(0.95, 0.42, 0.18), "snow": 0.45, "gale": 0.0,
		}, {
			"sun": Color(1.0, 0.58, 0.38), "power": 1.8, "ambient": 0.45, "fog": Color(0.24, 0.13, 0.11), "mist": 0.0075,
			"zenith": Color(0.05, 0.03, 0.04), "middle": Color(0.23, 0.085, 0.06), "glow": Color(1.0, 0.3, 0.07), "snow": 0.6, "gale": 0.0,
		}],
		"storm": {"sun": Color(1.0, 0.5, 0.3), "fog": Color(0.26, 0.17, 0.14), "zenith": Color(0.12, 0.08, 0.075), "middle": Color(0.21, 0.13, 0.1), "glow": Color(0.42, 0.2, 0.1)},
	},
	ALIEN: {
		"calm": [{
			"sun": Color(0.94, 0.86, 1.0), "power": 2.1, "ambient": 0.6, "fog": Color(0.5, 0.46, 0.68), "mist": 0.0055,
			"zenith": Color(0.12, 0.14, 0.44), "middle": Color(0.42, 0.42, 0.72), "glow": Color(1.0, 0.62, 0.78), "snow": 0.22, "gale": 0.0,
		}, {
			"sun": Color(0.62, 0.95, 1.0), "power": 1.7, "ambient": 0.55, "fog": Color(0.22, 0.42, 0.5), "mist": 0.0075,
			"zenith": Color(0.05, 0.1, 0.27), "middle": Color(0.16, 0.38, 0.5), "glow": Color(0.62, 1.0, 0.8), "snow": 0.35, "gale": 0.0,
		}],
		"storm": {"sun": Color(0.7, 0.8, 1.0), "fog": Color(0.32, 0.26, 0.45), "zenith": Color(0.13, 0.1, 0.24), "middle": Color(0.25, 0.21, 0.4), "glow": Color(0.5, 0.36, 0.6), "rain": 0.8},
	},
}
## Мелочь на земле: что, сколько, насколько большое и далеко ли видно.
const LITTER: Dictionary[int, Array] = {
	WAR: [["Grass", 420, 0.9, 38.0], ["Ammo", 26, 1.0, 45.0]],
	DESERT: [["Shrub", 230, 1.0, 45.0]],
	FOREST: [["Meadow", 1700, 1.0, 38.0], ["Fern", 170, 1.1, 46.0], ["Flowers", 130, 1.0, 36.0]],
	VOLCANO: [["Cinder", 130, 1.1, 42.0]],
	ALIEN: [["Frond", 360, 1.0, 38.0], ["Sprouts", 110, 1.1, 42.0]],
}
## Большие вещи у края карты: что, сколько, сколько места нужно.
const LANDMARKS: Dictionary[int, Array] = {
	WAR: [["Wreck", 3, 3.0], ["Hedgehog", 14, 1.2], ["Wire", 10, 1.6], ["DeadTree", 12, 0.8]],
	DESERT: [["Ribs", 2, 4.5], ["Spire", 5, 2.6], ["Solar", 9, 1.4]],
	FOREST: [["Temple", 2, 6.0], ["Column", 5, 2.4], ["Tree", 13, 2.0], ["Pine", 26, 1.3], ["PineB", 20, 1.2], ["Log", 5, 2.6]],
	VOLCANO: [["Vent", 3, 4.2], ["Basalt", 5, 3.4], ["Obsidian", 9, 1.6], ["Burnt", 9, 0.9]],
	ALIEN: [["Shroom", 5, 2.6], ["ShroomB", 7, 1.9], ["Tentacle", 7, 2.0], ["Pods", 7, 1.8]],
}
## Что растёт за краем карты, где ходить нельзя: что, сколько, размер.
const BACKDROP: Dictionary[int, Array] = {
	FOREST: [["Pine", 110, 1.5], ["PineB", 60, 1.6]],
	VOLCANO: [["Basalt", 26, 2.4]],
	ALIEN: [["Shroom", 24, 3.4], ["Tentacle", 20, 2.6]],
}
## Материалы, сквозь которые герой проходит: листва и цветы.
const SOFT: Array[String] = ["needle", "leaf", "fern", "grass_green", "petal", "petal2", "glow_grass", "moss"]
const SHELTERS: Dictionary[int, String] = {WAR: "Sandbags", DESERT: "StoneWall", FOREST: "LogWall", VOLCANO: "BasaltWall", ALIEN: "Coral"}
## Здесь вместо кристаллов стоят камни.
const NO_CRYSTALS: Array[int] = [WAR, FOREST]
## Грунт под ногами: снимок и рельеф. У снега он свой, см. snow_ground.gdshader.
const SOILS: Dictionary[int, String] = {WAR: "mud", DESERT: "clay", FOREST: "forest", VOLCANO: "basalt", ALIEN: "alien"}
const SOIL_PATH: String = "res://assets/textures/soil/soil_%s_%s.webp"
const LAVA_LIGHT := Color(1.0, 0.38, 0.1)
const SPORE_LIGHT := Color(0.25, 1.0, 0.82)

@export var waves: WaveManager

## Какой стиль сейчас и какой расходится.
var style: int = SNOW

var _from: int = SNOW
var _front: float = FRONT_END
var _things: Array[Thing] = []
var _materials: Dictionary = {}
var _meshes: Dictionary[String, Mesh] = {}
var _crystal_lights: Array[Light3D] = []
var _crystal_from: Color
var _crystal_power: Array[float] = []
var _random := RandomNumberGenerator.new()
var _dressing: MapDressing
var _solids: Dictionary[Mesh, Shape3D] = {}
var _soils: Dictionary[String, Array] = {}


## Вещь, которая есть не в каждом стиле. Вырастает и уходит под землю.
class Thing:
	var node: Node3D
	var place: Transform3D
	var styles: Array
	var away: float
	var size: float = -1.0
	var body: CollisionShape3D
	## Точная форма кристалла или скалы: её встречают и пули.
	var solids: Array[StaticBody3D] = []
	## Взорвали: до следующей волны на этом месте пусто.
	var is_broken: bool = false
	var is_fragile: bool = false


func _ready() -> void:
	if Network.mode == Network.Mode.SERVER:
		set_process(false)
		queue_free()
		return
	add_to_group("map_style")
	add_to_group(LoadingScreen.PART)
	waves.wave_started.connect(_repair_things.unbind(2))
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_dressing = get_parent().get_node("Dressing")
	_random.seed = 11
	style = _choose()
	_from = style
	_send("a", style)
	_send("b", style)
	RenderingServer.global_shader_parameter_set("style_front", 0.0)
	for scene in KITS:
		var kit: Node = scene.instantiate()
		for mesh: MeshInstance3D in kit.find_children("*", "MeshInstance3D", true, false):
			_meshes[String(mesh.name)] = _dress(mesh.mesh)
		kit.free()
	for light: Light3D in get_parent().get_node("Decor").find_children("*", "Light3D", true, false):
		if "IceLight" in light.name or "CrystalLight" in light.name:
			_crystal_lights.append(light)
			_crystal_power.append(light.light_energy)
	# Невидимые стены карты появляются не в первом кадре.
	for i in 4:
		await get_tree().physics_frame
	if not is_inside_tree():
		return
	_swap_decor()
	_place_landmarks()
	_place_litter()
	_place_backdrop()
	_grow(0.0, true)
	_tint_crystals(1.0)
	remove_from_group(LoadingScreen.PART)


func _exit_tree() -> void:
	# Числа шейдеров общие на всю игру: старой арене и меню нужен обычный вид.
	if Network.mode != Network.Mode.SERVER:
		_send("a", SNOW)
		_send("b", SNOW)
		RenderingServer.global_shader_parameter_set("style_front", 0.0)


func _process(delta: float) -> void:
	var wanted: int = _choose()
	if wanted != style:
		_from = style
		style = wanted
		_front = 0.0
		_send("a", _from)
		_send("b", style)
		get_tree().call_group("hud", "show_news", StyleList.TITLES[style], Color(NUMBERS[style].glow.x, NUMBERS[style].glow.y, NUMBERS[style].glow.z).lightened(0.3))
		if not _crystal_lights.is_empty():
			_crystal_from = _crystal_lights[0].light_color
	if _front < FRONT_END:
		_front = minf(_front + FRONT_SPEED * delta, FRONT_END)
		_tint_crystals(_front / FRONT_END)
		if _front >= FRONT_END:
			_send("a", style)
			get_tree().call_group("rain", "update_roofs")
		RenderingServer.global_shader_parameter_set("style_front", _front if _front < FRONT_END else 0.0)
	_grow(delta)


## Взрыв рядом: ежи, вывески, шпили и панели разлетаются. Это только вид,
## у каждого игрока стиль карты свой, поэтому сервер тут ни при чём.
func shake_at(point: Vector3, size: float) -> void:
	for thing in _things:
		if not thing.is_fragile or thing.is_broken or thing.size < 1.0:
			continue
		if Vector2(thing.place.origin.x - point.x, thing.place.origin.z - point.z).length() < size * 3.0 + 0.8:
			thing.is_broken = true
			thing.size = 0.01
			Debris.throw_plates(self, thing.place.origin + Vector3.UP, 7, 1.8, Color(0.4, 0.37, 0.33), Vector3.UP * 3.0)


func _repair_things() -> void:
	for thing in _things:
		thing.is_broken = false


func _choose() -> int:
	if GameSettings.map_style != StyleList.CHANGING:
		return GameSettings.map_style
	var step: int = int(waves.fight_time / SECONDS_PER_STYLE) if Network.is_bases and waves is DefenseWaves else maxi(waves.wave - 1, 0) / WAVES_PER_STYLE
	return ORDER[step % ORDER.size()]


## Свет и небо для погоды: какой час или какая буря в этом стиле.
static func get_look(of_style: int, id: String) -> Dictionary:
	var look: Dictionary = Weather.LOOKS[id].duplicate()
	if of_style != SNOW:
		var own: Dictionary = LOOKS[of_style]
		if id == "blizzard":
			look.merge(own.storm, true)
		elif id in Weather.HOURS:
			look.merge(own.calm[Weather.HOURS.find(id) % own.calm.size()], true)
		else:
			# Затмение и бой с боссом: свой цвет остаётся, но темно.
			var calm: Dictionary = own.calm[1]
			for key: String in ["fog", "zenith", "middle", "sun"]:
				look[key] = look[key].lerp(calm[key], 0.4)
	look["mesas"] = float(of_style == DESERT)
	look["alien"] = float(of_style == ALIEN)
	look["lava"] = float(of_style == VOLCANO)
	look["smoke"] = float(of_style in [WAR, VOLCANO])
	look["rain"] = look.get("rain", 0.0)
	look["flakes"] = look.snow
	# Снег, пепел, пыль, пыльца, искры или споры.
	look["dust"] = [Color(1, 1, 1), Color(0.42, 0.41, 0.4), Color(0.85, 0.52, 0.3), Color(0.95, 0.95, 0.6), Color(1.0, 0.42, 0.12), Color(0.5, 1.0, 0.9)][of_style]
	return look


func _send(half: String, of_style: int) -> void:
	for id: String in NUMBERS[of_style]:
		RenderingServer.global_shader_parameter_set("style_%s_%s" % [id, half], NUMBERS[of_style][id])
	# Загружаем только нужные два: каждый занимает около 10 МБ видеопамяти.
	var fresh: Array = []
	if SOILS.has(of_style):
		fresh = [load(SOIL_PATH % [SOILS[of_style], "color"]), load(SOIL_PATH % [SOILS[of_style], "relief"])]
	RenderingServer.global_shader_parameter_set("style_soil_" + half, fresh[0].get_rid() if fresh else RID())
	RenderingServer.global_shader_parameter_set("style_relief_" + half, fresh[1].get_rid() if fresh else RID())
	_soils[half] = fresh


func _tint_crystals(part: float) -> void:
	var glow: Vector4 = NUMBERS[style].glow
	for i in _crystal_lights.size():
		_crystal_lights[i].light_color = _crystal_from.lerp(Color(glow.x, glow.y, glow.z), part)
		# Где кристаллов нет, светить нечему.
		_crystal_lights[i].light_energy = _crystal_power[i] * lerpf(float(_from not in NO_CRYSTALS), float(style not in NO_CRYSTALS), part)


## Растит вещи, до которых дошёл круг, и убирает чужие.
func _grow(delta: float, is_instant: bool = false) -> void:
	for thing in _things:
		var now: int = style if thing.away < _front else _from
		var wanted: float = float(now in thing.styles and not thing.is_broken)
		if thing.size != wanted:
			thing.size = wanted if is_instant else move_toward(thing.size, wanted, delta / GROW_TIME)
			thing.node.set_meta("is_gone", thing.size <= 0.0)
			thing.node.visible = thing.size > 0.0 and Graphics.values.detail >= int(thing.node.get_meta("layer", 0))
			if thing.node.visible:
				var tall: float = maxf(ease(thing.size, 0.4), 0.01)
				thing.node.transform = Transform3D(thing.place.basis * Basis.from_scale(Vector3(1, tall, 1)), thing.place.origin)
		for solid: StaticBody3D in thing.solids:
			solid.get_child(0).disabled = thing.size < 1.0
		# Если вещь выросла прямо в герое, ждём, пока он отойдёт.
		if thing.body and thing.body.disabled != (thing.size < 1.0):
			var player: Player = Player.find_local(get_tree())
			if thing.size < 1.0 or player == null or player.global_position.distance_to(thing.place.origin) > 7.0:
				thing.body.disabled = thing.size < 1.0


func _register(node: Node3D, styles: Array) -> Thing:
	var thing := Thing.new()
	thing.node = node
	thing.place = node.transform
	thing.styles = styles
	thing.away = Vector2(node.global_position.x, node.global_position.z).length()
	node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_things.append(thing)
	return thing


func _add(kind: String, place: Transform3D, in_style: int) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = _meshes[kind]
	node.set_meta("kind", kind)
	node.transform = place
	add_child(node)
	_register(node, [in_style])
	return node


## Заграждения и кристаллы карты есть не в каждом стиле: на их месте другое.
func _swap_decor() -> void:
	for node: Node3D in get_parent().get_node("Decor").get_children():
		if node.scene_file_path.get_file() == "barricade.glb":
			_register(node, [SNOW])
			for id: int in SHELTERS:
				_add(SHELTERS[id], Transform3D(node.global_basis.orthonormalized(), node.global_position), id)
	var with_crystals: Array = ORDER.filter(func(id: int) -> bool: return id not in NO_CRYSTALS)
	var crystals: Array[Thing] = []
	for crystal: Node3D in get_parent().get_node("Crystals").get_children():
		crystals.append(_register(crystal, with_crystals))
	for body: Node in get_parent().get_node("Geometry").get_children():
		if body is CSGBox3D and ("IceBody" in body.name or "CrystalBody" in body.name):
			var low: Vector3 = body.global_position - Vector3.UP * (body.size.y * 0.5 + 0.3)
			var solids: Array[StaticBody3D] = []
			for id in NO_CRYSTALS:
				var spire: MeshInstance3D = _add("Spire", Transform3D(body.global_basis * Basis.from_scale(body.size * 1.25 / Vector3(5.0, 10.5, 5.0)), low), id)
				_things.back().solids.append(ExactShapes.add_solid(spire))
				solids.append_array(_things.back().solids)
			var room := AABB(-body.size * 0.5, body.size).grow(0.6)
			for thing: Thing in crystals:
				if thing.solids.is_empty() and room.has_point(body.to_local(thing.node.global_position + Vector3.UP * 0.8)):
					for mesh: MeshInstance3D in ([thing.node] if thing.node is MeshInstance3D else []) + thing.node.find_children("*", "MeshInstance3D", true, false):
						thing.solids.append(ExactShapes.add_solid(mesh))
					solids.append_array(thing.solids)
			body.collision_layer = ExactShapes.COARSE_LAYER
			body.set_meta("exact", solids)


func _add_lamp(parent: Node3D, spot: Vector3, color: Color, reach: float) -> void:
	var lamp := OmniLight3D.new()
	lamp.position = spot
	lamp.light_color = color
	lamp.light_energy = 3.0
	lamp.omni_range = reach
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 38.0
	lamp.distance_fade_length = 12.0
	parent.add_child(lamp)


## Крупные вещи ставит у края, где не ходят враги и не строят.
func _place_landmarks() -> void:
	for id: int in LANDMARKS:
		var taken: Array[Vector3] = []
		for row: Array in LANDMARKS[id]:
			# Круглая карта вчетверо больше длинной: и вещей на ней больше.
			for i in int(row[1] * (1.0 if not Network.is_round() else 2.0 if Network.is_four or Network.is_dam else 3.6)):
				var spot: Vector3 = _find_spot(row[2], taken)
				if spot == Vector3.INF:
					continue
				taken.append(Vector3(spot.x, row[2], spot.z))
				var turn: float = _random.randf() * TAU
				var node: MeshInstance3D = _add(row[0], Transform3D(Basis(Vector3.UP, turn), spot), id)
				_block_hero(_things.back(), node)
				_things.back().is_fragile = true
				if row[0] == "Wreck":
					add_smoke(node, Vector3(0.3, 2.2, 0.4), Color(0.06, 0.055, 0.05, 0.75), 2.6)
					_add_lamp(node, Vector3(0.3, 2.9, 0.4), Color(1.0, 0.42, 0.12), 7.0)
				elif row[0] == "Vent":
					add_smoke(node, Vector3(0, 3.0, 0), Color(0.12, 0.07, 0.06, 0.7), 3.4)
					_add_lamp(node, Vector3(0, 3.9, 0), LAVA_LIGHT, 11.0)
				elif row[0] == "Shroom":
					_add_lamp(node, Vector3(0.7, 5.0, 0), SPORE_LIGHT, 9.0)


## Лес, базальт или грибы за краем карты: оттуда видно только верхушки.
func _place_backdrop() -> void:
	if Network.is_dam:
		# За скалами каньона этого всё равно не видно.
		return
	for id: int in BACKDROP:
		for row: Array in BACKDROP[id]:
			var places: Array[Transform3D] = []
			for i in int(row[1]):
				var spot: Vector3
				if not Network.is_round():
					spot = Vector3((_random.randi_range(0, 1) * 2 - 1) * _random.randf_range(44.0, 78.0), -1.0, _random.randf_range(-70.0, 70.0))
				else:
					spot = Vector3(0, -1.0, (Network.get_map_radius() + _random.randf_range(19.0, 63.0))).rotated(Vector3.UP, _random.randf() * TAU)
				places.append(Transform3D(Basis(Vector3.UP, _random.randf() * TAU) * Basis.from_scale(Vector3.ONE * row[2] * _random.randf_range(0.75, 1.3)), spot))
			_add_batch(row[0], places, Vector3.ZERO, 0.0, id)


## Сюда приземляются с прыжковых платформ: ставить ничего нельзя.
func _is_landing(spot: Vector3, room: float) -> bool:
	for portal: Node3D in get_tree().get_nodes_in_group("enemy_portals"):
		# Из портала выходит целая толпа.
		if Vector2(spot.x - portal.global_position.x, spot.z - portal.global_position.z).length() < room + 9.0:
			return true
	for pad: Node in get_tree().get_nodes_in_group("jump_pad"):
		# Свободны должны быть и место приземления, и вся дорога полёта к нему.
		var from: Vector3 = pad.global_position
		var end: Vector3 = pad.get_node("Target").global_position
		var place := Vector2(spot.x, spot.z)
		if Geometry2D.get_closest_point_to_segment(place, Vector2(from.x, from.z), Vector2(end.x, end.z)).distance_to(place) < room + 3.0:
			return true
	return false


func _find_spot(room: float, taken: Array[Vector3]) -> Vector3:
	for attempt in 60:
		var spot: Vector3
		if not Network.is_round():
			spot = Vector3((_random.randi_range(0, 1) * 2 - 1) * _random.randf_range(26.0, 34.0), 0, _random.randf_range(-46.0, 46.0))
		else:
			var angle: float = _random.randf() * TAU
			# Дороги идут через каждые 60 градусов, их не занимаем.
			if not Network.is_four and not Network.is_dam and absf(angle_difference(angle * 6.0, 0.0)) < 1.1:
				continue
			spot = Vector3(sin(angle), 0, cos(angle)) * sqrt(_random.randf_range(3600.0, pow(Network.get_map_radius() - 6.0, 2.0)))
			# У баз и ворот четырёх команд должно быть просторно.
			if Network.is_four and absf(angle_difference(angle * 4.0, 0.0)) < 1.9 and spot.length() < 92.0:
				continue
		# Машины возвращаются на свои места: там должно быть пусто.
		if _is_landing(spot, room) or get_tree().get_nodes_in_group("rovers").any(func(rover: Rover) -> bool: return rover.get_home().distance_to(spot) < room + rover.body_length + 1.0):
			continue
		if _dressing.is_free(spot, room) and taken.all(func(other: Vector3) -> bool: return Vector2(other.x - spot.x, other.z - spot.z).length() > other.y + room):
			return spot
	return Vector3.INF


func _block_hero(thing: Thing, node: MeshInstance3D) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = HERO_ONLY_LAYER
	body.collision_mask = 0
	body.transform = node.transform
	var shape := CollisionShape3D.new()
	shape.shape = _get_solid(node.mesh)
	shape.disabled = true
	body.add_child(shape)
	add_child(body)
	thing.body = shape


## Точная форма вещи. Одинаковым вещам хватает одной.
func _get_solid(mesh: Mesh) -> Shape3D:
	if not _solids.has(mesh):
		# Листва не держит: берём только ствол, камень и прочее твёрдое.
		var faces := PackedVector3Array()
		for i in mesh.get_surface_count():
			if String(mesh.surface_get_material(i).get_meta("kind", "")) in SOFT:
				continue
			var arrays: Array = mesh.surface_get_arrays(i)
			for index: int in arrays[Mesh.ARRAY_INDEX]:
				faces.append(arrays[Mesh.ARRAY_VERTEX][index])
		var solid := ConcavePolygonShape3D.new()
		solid.set_faces(faces)
		_solids[mesh] = solid
	return _solids[mesh]


## reach — во сколько раз выше поднимается дым.
static func add_smoke(parent: Node3D, spot: Vector3, color: Color, size: float, reach: float = 1.0, count: int = 22) -> void:
	var smoke := GPUParticles3D.new()
	smoke.position = spot
	smoke.amount = count
	smoke.lifetime = 4.5
	smoke.preprocess = 4.5
	smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	smoke.visibility_aabb = AABB(Vector3(-6, -1, -6) * reach, Vector3(12, 14, 12) * reach)
	var move := ParticleProcessMaterial.new()
	move.direction = Vector3.UP
	move.spread = 8.0
	move.initial_velocity_min = 0.9 * reach
	move.initial_velocity_max = 1.7 * reach
	move.gravity = Vector3(0.25, 0.1, 0.1)
	move.angle_max = 360.0
	move.anim_offset_max = 1.0
	move.scale_min = 0.5
	move.scale_max = 1.0
	var growth := CurveTexture.new()
	growth.curve = Curve.new()
	growth.curve.add_point(Vector2(0, 0.25))
	growth.curve.add_point(Vector2(1, 1))
	move.scale_curve = growth
	var fade := GradientTexture1D.new()
	fade.gradient = Gradient.new()
	fade.gradient.offsets = PackedFloat32Array([0.0, 0.15, 1.0])
	fade.gradient.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, color.a), Color(1, 1, 1, 0)])
	move.color_ramp = fade
	smoke.process_material = move
	var quad := QuadMesh.new()
	quad.size = Vector2(size, size)
	quad.material = MobSmoke.create_material(color, 0.8)
	smoke.draw_pass_1 = quad
	parent.add_child(smoke)


## Трава, кусты, мусор. Одинаковое в одном квадрате карты рисуется разом.
func _place_litter() -> void:
	for id: int in LITTER:
		for row: Array in LITTER[id]:
			var batches: Dictionary = {}
			for i in int(row[1] * (1.0 if not Network.is_round() else 3.0 if Network.is_four else 5.0 if Network.is_dam else 6.0)):
				var spot := Vector3(_random.randf_range(-1, 1) * _dressing.half_size.x, 0, _random.randf_range(-1, 1) * _dressing.half_size.y)
				if spot.length() < 14.0 or not _dressing.is_free(spot, 0.35):
					continue
				var key := Vector2i(floori(spot.x / 24.0), floori(spot.z / 24.0))
				if not batches.has(key):
					batches[key] = [] as Array[Transform3D]
				batches[key].append(Transform3D(Basis(Vector3.UP, _random.randf() * TAU) * Basis.from_scale(Vector3.ONE * row[2] * _random.randf_range(0.7, 1.25)), spot))
			for key: Vector2i in batches:
				_add_batch(row[0], batches[key], Vector3((key.x + 0.5) * 24.0, 0, (key.y + 0.5) * 24.0), row[3], id)


func _add_batch(kind: String, places: Array[Transform3D], center: Vector3, reach: float, in_style: int) -> void:
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = _meshes[kind]
	multi.instance_count = places.size()
	for i in places.size():
		multi.set_instance_transform(i, Transform3D(places[i].basis, places[i].origin - center))
	var node := MultiMeshInstance3D.new()
	node.multimesh = multi
	node.position = center
	node.visibility_range_end = reach
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	_register(node, [in_style])


## Надевает на модель материалы по их именам.
func _dress(mesh: Mesh) -> Mesh:
	# Копия: сама модель остаётся в памяти до следующего боя, и её нельзя портить.
	mesh = mesh.duplicate()
	for i in mesh.get_surface_count():
		mesh.surface_set_material(i, _get_material(mesh.surface_get_material(i).resource_name))
	return mesh


func _get_material(id: String) -> Material:
	if _materials.has(id):
		return _materials[id]
	var material: Material
	match id:
		"stone":
			material = STONE
		"concrete":
			material = CONCRETE
		"ruin", "basalt":
			material = STONE.duplicate()
			material.set_shader_parameter("tint", Vector3(1.25, 1.2, 1.05) if id == "ruin" else Vector3(0.75, 0.72, 0.74))
			material.set_shader_parameter("snow", 0.5 if id == "ruin" else 0.25)
		"lava":
			material = ShaderMaterial.new()
			material.shader = LAVA
			material.set_shader_parameter("noise_texture", MapDressing.MASK)
		"needle", "leaf", "fern", "grass_green", "glow_grass":
			material = _make_foliage(id)
		"petal", "petal2", "moss", "obsidian", "stem", "stem2", "cap", "gill", "spot":
			material = _make_plain(id)
		"grass", "dry", "dark", "panel":
			material = StandardMaterial3D.new()
			material.albedo_color = {"grass": Color(0.24, 0.2, 0.1), "dry": Color(0.4, 0.25, 0.13), "dark": Color(0.02, 0.015, 0.01), "panel": Color(0.02, 0.04, 0.11)}[id]
			material.roughness = 0.12 if id == "panel" else 0.9
			material.metallic = 0.5 if id == "panel" else 0.0
			if id in ["grass", "dry"]:
				material.cull_mode = BaseMaterial3D.CULL_DISABLED
		_:
			material = _dressing.get_worn(id, 0)
	material.set_meta("kind", id)
	_materials[id] = material
	return material


## Тёмный и светлый оттенок, размах качания, высота растения,
## сколько листиков на веточке и какой они толщины.
func _make_foliage(id: String) -> ShaderMaterial:
	var look: Array = {
		"needle": [Color(0.035, 0.09, 0.04), Color(0.14, 0.28, 0.1), 0.008, 11.0, 20.0, 0.6],
		"leaf": [Color(0.05, 0.1, 0.02), Color(0.27, 0.4, 0.07), 0.012, 8.0, 4.0, 0.85],
		"fern": [Color(0.04, 0.1, 0.02), Color(0.2, 0.36, 0.06), 0.06, 0.5, 7.0, 0.7],
		"grass_green": [Color(0.06, 0.12, 0.02), Color(0.32, 0.45, 0.1), 0.16, 0.4, 0.0, 1.0],
		"glow_grass": [Color(0.06, 0.05, 0.16), Color(0.2, 0.42, 0.45), 0.16, 0.5, 0.0, 1.0],
	}[id]
	var material := ShaderMaterial.new()
	material.shader = FOLIAGE
	material.set_shader_parameter("dark", look[0])
	material.set_shader_parameter("light", look[1])
	material.set_shader_parameter("sway", look[2])
	material.set_shader_parameter("tall", look[3])
	material.set_shader_parameter("rows", look[4])
	material.set_shader_parameter("fill", look[5])
	if id == "glow_grass":
		material.set_shader_parameter("glow", Color(0.05, 0.5, 0.4))
	return material


func _make_plain(id: String) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = {
		"petal": Color(0.85, 0.8, 0.95), "petal2": Color(0.95, 0.55, 0.12), "moss": Color(0.13, 0.21, 0.05), "obsidian": Color(0.012, 0.01, 0.016),
		"stem": Color(0.68, 0.62, 0.78), "stem2": Color(0.24, 0.13, 0.36), "cap": Color(0.36, 0.1, 0.4), "gill": Color(0.02, 0.1, 0.09), "spot": Color(0.1, 0.12, 0.1),
	}[id]
	material.roughness = {"obsidian": 0.07, "cap": 0.35, "stem2": 0.4}.get(id, 0.85)
	if id in ["petal", "petal2", "gill"]:
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
	if id in ["gill", "spot"]:
		material.emission_enabled = true
		material.emission = SPORE_LIGHT if id == "gill" else Color(1.0, 0.72, 0.95)
		material.emission_energy_multiplier = 1.6 if id == "gill" else 0.7
	if id in ["cap", "stem", "stem2"]:
		# Мякоть чуть светится по краю, как живая.
		material.rim_enabled = true
		material.rim = 0.7
		material.rim_tint = 0.5
		material.normal_enabled = true
		material.normal_texture = MapDressing.SNOW_NORMAL
		material.normal_scale = 0.5
		material.uv1_triplanar = true
		material.uv1_scale = Vector3.ONE * 0.6
	return material
