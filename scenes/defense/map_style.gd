class_name MapStyle
extends Node3D
## Стиль карты: снежная база, военная база, красная пустыня или ночной город.
## Игрок выбирает один или «Меняется в бою»: тогда каждые две волны новый
## стиль расходится кругом от середины карты, скалы уходят под землю, а на их
## месте вырастают дома. Это только вид: стены, пути и места башен прежние.

const SNOW: int = StyleList.SNOW
const WAR: int = StyleList.WAR
const DESERT: int = StyleList.DESERT
const CITY: int = StyleList.CITY
## Порядок в режиме «Меняется в бою».
const ORDER: Array[int] = [WAR, DESERT, CITY, SNOW]
const WAVES_PER_STYLE: int = 2
## В «Двух базах» волн нет, там стиль меняется по времени.
const SECONDS_PER_STYLE: float = 150.0
## С какой скоростью расходится круг, метров в секунду.
const FRONT_SPEED: float = 20.0
const FRONT_END: float = 155.0
const GROW_TIME: float = 1.1
const KIT: PackedScene = preload("res://assets/models/style/style_kit.glb")
const FACADE: Shader = preload("res://scenes/defense/facade.gdshader")
const SCREEN: Shader = preload("res://scenes/defense/city_screen.gdshader")
const STONE: Material = preload("res://scenes/defense/rock_cliff.tres")
const CONCRETE: Material = preload("res://assets/models/snow_base/base_concrete.tres")
const WALL: Texture2D = preload("res://assets/textures/concrete_wall_008_albedo.jpg")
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
		"cover": Vector4(0.2, 0.22, 0.26, 0), "stone": Vector4(0.4, 0.43, 0.5, 0), "ground": Vector4(0.05, 0.055, 0.065, 1),
		"paint": Vector4(0.2, 0.23, 0.29, 0.75), "glow": Vector4(0.1, 0.75, 1, 1), "extra": Vector4(1.6, 0, 0.42, 0),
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
	CITY: {
		"calm": [{
			"sun": Color(0.55, 0.68, 1.0), "power": 0.85, "ambient": 0.5, "fog": Color(0.1, 0.15, 0.26), "mist": 0.008,
			"zenith": Color(0.01, 0.015, 0.045), "middle": Color(0.05, 0.08, 0.17), "glow": Color(0.5, 0.2, 0.42), "snow": 0.6, "gale": 0.0,
		}, {
			"sun": Color(0.75, 0.55, 1.0), "power": 0.8, "ambient": 0.48, "fog": Color(0.17, 0.1, 0.25), "mist": 0.009,
			"zenith": Color(0.02, 0.012, 0.05), "middle": Color(0.1, 0.06, 0.18), "glow": Color(0.2, 0.42, 0.62), "snow": 0.35, "gale": 0.0,
		}],
		"storm": {"sun": Color(0.5, 0.62, 1.0), "power": 0.6, "fog": Color(0.12, 0.17, 0.27), "zenith": Color(0.05, 0.07, 0.12), "middle": Color(0.09, 0.13, 0.21), "glow": Color(0.2, 0.2, 0.34), "ambient": 0.55},
	},
}
## Мелочь на земле: что, сколько, насколько большое и далеко ли видно.
const LITTER: Dictionary[int, Array] = {
	WAR: [["Grass", 420, 0.9, 38.0], ["Ammo", 26, 1.0, 45.0]],
	DESERT: [["Shrub", 230, 1.0, 45.0]],
	CITY: [["Trash", 34, 1.0, 42.0], ["Cone", 30, 1.0, 38.0]],
}
## Большие вещи у края карты: что, сколько, сколько места нужно.
const LANDMARKS: Dictionary[int, Array] = {
	WAR: [["Wreck", 3, 3.0], ["Hedgehog", 14, 1.2], ["Wire", 10, 1.6], ["DeadTree", 12, 0.8]],
	DESERT: [["Ribs", 2, 4.5], ["Spire", 5, 2.6], ["Solar", 9, 1.4]],
	CITY: [["Sign", 14, 0.9]],
}
const SHELTERS: Dictionary[int, String] = {WAR: "Sandbags", DESERT: "StoneWall", CITY: "CityFence"}
const NEON: Array[Color] = [Color(0.1, 0.75, 1.0), Color(1.0, 0.12, 0.55)]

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


## Вещь, которая есть не в каждом стиле. Вырастает и уходит под землю.
class Thing:
	var node: Node3D
	var place: Transform3D
	var styles: Array
	var away: float
	var size: float = -1.0
	var body: CollisionShape3D
	## Взорвали: до следующей волны на этом месте пусто.
	var is_broken: bool = false
	var is_fragile: bool = false


func _ready() -> void:
	if Network.mode == Network.Mode.SERVER:
		set_process(false)
		queue_free()
		return
	add_to_group("map_style")
	waves.wave_started.connect(_repair_things.unbind(2))
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_dressing = get_parent().get_node("Dressing")
	_random.seed = 11
	style = _choose()
	_from = style
	_send("a", style)
	_send("b", style)
	RenderingServer.global_shader_parameter_set("style_front", 0.0)
	var kit: Node = KIT.instantiate()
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
	_grow(0.0, true)
	_tint_crystals(1.0)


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
	look["city"] = float(of_style == CITY)
	look["smoke"] = float(of_style == WAR)
	look["rain"] = maxf(look.snow, 0.45) if of_style == CITY else look.get("rain", 0.0)
	look["flakes"] = 0.0 if of_style == CITY else look.snow
	look["dust"] = [Color(1, 1, 1), Color(0.42, 0.41, 0.4), Color(0.85, 0.52, 0.3), Color(0.6, 0.75, 1.0)][of_style]
	return look


func _send(half: String, of_style: int) -> void:
	for id: String in NUMBERS[of_style]:
		RenderingServer.global_shader_parameter_set("style_%s_%s" % [id, half], NUMBERS[of_style][id])


func _tint_crystals(part: float) -> void:
	var glow: Vector4 = NUMBERS[style].glow
	for i in _crystal_lights.size():
		_crystal_lights[i].light_color = _crystal_from.lerp(Color(glow.x, glow.y, glow.z), part)
		# На военной базе кристаллов нет, светить нечему.
		var before: float = 0.0 if _from == WAR else 1.0
		_crystal_lights[i].light_energy = _crystal_power[i] * lerpf(before, 0.0 if style == WAR else 1.0, part)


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


## Скалы и заграждения карты есть не в каждом стиле: на их месте другое.
func _swap_decor() -> void:
	var towers: int = 0
	for node: Node3D in get_parent().get_node("Decor").get_children():
		var file: String = node.scene_file_path.get_file()
		if file == "barricade.glb":
			_register(node, [SNOW])
			for id: int in SHELTERS:
				_add(SHELTERS[id], Transform3D(node.global_basis.orthonormalized(), node.global_position), id)
		elif file in ["cliff.glb", "boulder.glb", "rocks.glb"]:
			_register(node, [SNOW, WAR, DESERT])
			if file == "cliff.glb" and "Ridge" not in node.name:
				var box: AABB = _get_box(node)
				var spot := Vector3(box.get_center().x, 0, box.get_center().z)
				# Дом стоит лицом к карте: на круглой к середине, на длинной вбок.
				var inward: Vector3 = Vector3(-signf(spot.x), 0, 0) if Network.is_bases else -spot.normalized()
				spot -= inward * 2.0
				_add("Tower%d" % (towers * 3 % 4), Transform3D(Basis.looking_at(-inward) * Basis.from_scale(Vector3(1, _random.randf_range(0.8, 1.15), 1)), spot), CITY)
				towers += 1
	# На военной базе вместо кристаллов камни.
	for crystal: Node3D in get_parent().get_node("Crystals").get_children():
		_register(crystal, [SNOW, DESERT, CITY])
	# Камни и сугробы разложил MapDressing, в городе их нет.
	for batch: Node3D in _dressing.get_children():
		if batch.has_meta("center"):
			var thing: Thing = _register(batch, [SNOW, WAR, DESERT])
			var center: Vector2 = batch.get_meta("center")
			thing.away = center.length()
	for body: Node in get_parent().get_node("Geometry").get_children():
		if body is CSGBox3D and ("IceBody" in body.name or "CrystalBody" in body.name):
			var low: Vector3 = body.global_position - Vector3.UP * (body.size.y * 0.5 + 0.3)
			_add("Spire", Transform3D(body.global_basis * Basis.from_scale(body.size * 1.25 / Vector3(5.0, 10.5, 5.0)), low), WAR)
	for body: Node in get_parent().get_node("Geometry").get_children():
		if body is not CSGBox3D or "Ridge" not in body.name:
			continue
		var place := Transform3D(body.global_basis, body.global_position - Vector3.UP * body.size.y * 0.5)
		var is_long: bool = body.size.z > 15.0
		var size: Vector3 = body.size / (Vector3(6.5, 5.9, 27.0) if is_long else Vector3(4.2, 2.6, 4.2))
		place.origin.y = 0.0
		var house: MeshInstance3D = _add("Block" if is_long else "Hut", place * Transform3D(Basis.from_scale(size), Vector3.ZERO), CITY)
		# Скала уже дома: углы дома держат только своего героя.
		_block_hero(_things.back(), house)
		if is_long:
			for i in 2:
				_add_lamp(house, Vector3((i * 2 - 1) * 4.2, 3.2, 5.0 - i * 10.0), NEON[i], 11.0)


func _get_box(node: Node3D) -> AABB:
	var box := AABB(node.global_position, Vector3.ZERO)
	for mesh: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		box = box.merge(mesh.global_transform * mesh.get_aabb())
	return box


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
			for i in int(row[1] * (1.0 if Network.is_bases else 2.0)):
				var spot: Vector3 = _find_spot(row[2], taken)
				if spot == Vector3.INF:
					continue
				taken.append(Vector3(spot.x, row[2], spot.z))
				var turn: float = _random.randf() * TAU
				var node: MeshInstance3D = _add(row[0], Transform3D(Basis(Vector3.UP, turn), spot), id)
				_block_hero(_things.back(), node)
				_things.back().is_fragile = true
				if row[0] == "Wreck":
					_add_smoke(node, Vector3(0.3, 2.2, 0.4), Color(0.06, 0.055, 0.05, 0.75), 2.6)
					_add_lamp(node, Vector3(0.3, 2.9, 0.4), Color(1.0, 0.42, 0.12), 7.0)
				elif row[0] == "Sign":
					_add_lamp(node, Vector3(0.6, 4.0, 1.2), NEON[i % 2], 7.0)
					if i % 3 == 0:
						_add_smoke(node, Vector3(1.6, 0.0, 0.6), Color(0.55, 0.62, 0.75, 0.22), 1.3)


## Сюда приземляются с прыжковых платформ: ставить ничего нельзя.
func _is_landing(spot: Vector3, room: float) -> bool:
	for pad: Node in get_tree().get_nodes_in_group("jump_pad"):
		var end: Vector3 = pad.get_node("Target").global_position
		if Vector2(end.x - spot.x, end.z - spot.z).length() < room + 3.0:
			return true
	return false


func _find_spot(room: float, taken: Array[Vector3]) -> Vector3:
	for attempt in 60:
		var spot: Vector3
		if Network.is_bases:
			spot = Vector3((_random.randi_range(0, 1) * 2 - 1) * _random.randf_range(26.0, 34.0), 0, _random.randf_range(-46.0, 46.0))
		else:
			var angle: float = _random.randf() * TAU
			# Дороги идут через каждые 60 градусов, их не занимаем.
			if absf(angle_difference(angle * 6.0, 0.0)) < 1.1:
				continue
			spot = Vector3(sin(angle), 0, cos(angle)) * _random.randf_range(60.0, 110.0)
		if _is_landing(spot, room):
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
		_solids[mesh] = mesh.create_trimesh_shape()
	return _solids[mesh]


func _add_smoke(parent: Node3D, spot: Vector3, color: Color, size: float) -> void:
	var smoke := GPUParticles3D.new()
	smoke.position = spot
	smoke.amount = 22
	smoke.lifetime = 4.5
	smoke.preprocess = 4.5
	smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	smoke.visibility_aabb = AABB(Vector3(-6, -1, -6), Vector3(12, 14, 12))
	var move := ParticleProcessMaterial.new()
	move.direction = Vector3.UP
	move.spread = 8.0
	move.initial_velocity_min = 0.9
	move.initial_velocity_max = 1.7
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
			for i in int(row[1] * (1.0 if Network.is_bases else 3.0)):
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
		"facade":
			material = ShaderMaterial.new()
			material.shader = FACADE
			material.set_shader_parameter("albedo_texture", WALL)
			material.set_shader_parameter("mask_texture", MapDressing.MASK)
		"screen":
			material = ShaderMaterial.new()
			material.shader = SCREEN
		"stone":
			material = STONE
		"concrete":
			material = CONCRETE
		"neon", "neon2", "beacon":
			material = StandardMaterial3D.new()
			material.albedo_color = Color.BLACK
			material.emission_enabled = true
			material.emission = {"neon": NEON[0], "neon2": NEON[1], "beacon": Color(1, 0.1, 0.05)}[id]
			material.emission_energy_multiplier = 3.5
		"grass", "dry", "dark", "panel":
			material = StandardMaterial3D.new()
			material.albedo_color = {"grass": Color(0.24, 0.2, 0.1), "dry": Color(0.4, 0.25, 0.13), "dark": Color(0.02, 0.015, 0.01), "panel": Color(0.02, 0.04, 0.11)}[id]
			material.roughness = 0.12 if id == "panel" else 0.9
			material.metallic = 0.5 if id == "panel" else 0.0
			if id in ["grass", "dry"]:
				material.cull_mode = BaseMaterial3D.CULL_DISABLED
		_:
			material = _dressing.get_worn(id, 0)
	_materials[id] = material
	return material
