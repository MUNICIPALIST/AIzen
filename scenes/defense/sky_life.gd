class_name SkyLife
extends Node3D
## Жизнь вокруг боя: поезд на эстакаде, корабли в небе, далёкие вспышки
## за скалами. Только вид: никому не мешает, по сети не идёт.

const MODELS: PackedScene = preload("res://assets/models/landmarks/sky_life.glb")
const JET: PackedScene = preload("res://assets/models/vehicles/jet.glb")
const JET_METAL: Material = preload("res://assets/models/vehicles/jet_metal.tres")
const JET_GLOW: Material = preload("res://assets/models/vehicles/jet_glow.tres")

## Эстакада: радиус кольца и высота рельса. Такие же числа у модели.
const RAIL_RADIUS: float = 124.0
const RAIL_HEIGHT: float = 13.0
const TRAIN_SPEED: float = 20.0
const CARS: int = 9
const CAR_LENGTH: float = 9.9
## Контейнеры на поезде спокойных цветов, как и вся игра.
const CAR_COLORS: Array[Color] = [Color(0.3, 0.32, 0.35), Color(0.55, 0.57, 0.6), Color(0.12, 0.13, 0.15), Color(0.42, 0.3, 0.2)]

## Корабли: сколько секунд между ними, высота, скорость, как далеко появляются.
const SHIP_PAUSE := Vector2(14.0, 34.0)
const SHIP_HEIGHT := Vector2(62.0, 105.0)
const SHIP_SPEED := Vector2(34.0, 52.0)
const SHIP_EDGE: float = 420.0

## Далёкий бой: где вспыхивает.
const FLASH_PAUSE := Vector2(0.5, 5.0)
const FLASH_RADIUS: float = 340.0
const FLASH_COUNT: int = 4

var _train: Array[Node3D] = []
var _way: float = 0.0
var _ships: Array[Dictionary] = []
var _ship_wait: float = 5.0
var _flashes: Array[MeshInstance3D] = []
var _flash_wait: float = 3.0
var _models: Dictionary[String, MeshInstance3D] = {}


func _ready() -> void:
	set_process(false)
	if Network.mode == Network.Mode.SERVER:
		return
	var kit: Node = MODELS.instantiate()
	for mesh: MeshInstance3D in kit.find_children("*", "MeshInstance3D", true, false):
		var copy := MeshInstance3D.new()
		copy.mesh = mesh.mesh
		_models[String(mesh.name)] = copy
	kit.free()
	_build_train()
	for i in FLASH_COUNT:
		_flashes.append(_make_flash())
	set_process(true)


func _exit_tree() -> void:
	for id: String in _models:
		_models[id].free()
	_models.clear()


func _process(delta: float) -> void:
	_way = fposmod(_way + TRAIN_SPEED * delta, TAU * RAIL_RADIUS)
	for i in _train.size():
		_put_car(_train[i], (_way - i * CAR_LENGTH) / RAIL_RADIUS, i == _train.size() - 1)
	_ship_wait -= delta
	if _ship_wait <= 0.0:
		_ship_wait = randf_range(SHIP_PAUSE.x, SHIP_PAUSE.y)
		_send_convoy()
	for ship: Dictionary in _ships.duplicate():
		ship.node.position += ship.speed * delta
		if ship.node.position.dot(ship.speed.normalized()) > SHIP_EDGE:
			ship.node.queue_free()
			_ships.erase(ship)
	_burn_flashes(delta)


# --- Поезд ---

func _build_train() -> void:
	for i in CARS + 2:
		var is_head: bool = i == 0 or i == CARS + 1
		var car: MeshInstance3D = _models["TrainHead" if is_head else "TrainCar"].duplicate()
		if not is_head:
			var paint: Color = CAR_COLORS[i * 7 % 5 % CAR_COLORS.size()]
			for part in car.mesh.get_surface_count():
				if car.mesh.surface_get_material(part).resource_name == "m_paint":
					var look: StandardMaterial3D = car.mesh.surface_get_material(part).duplicate()
					look.albedo_color = paint
					car.set_surface_override_material(part, look)
		add_child(car)
		_train.append(car)


func _put_car(car: Node3D, angle: float, is_last: bool) -> void:
	var place := Vector3(cos(angle), 0, sin(angle))
	var ahead := Vector3(-place.z, 0, place.x)
	# Второй локомотив в хвосте смотрит назад.
	car.transform = Transform3D(Basis.looking_at(-ahead if is_last else ahead), place * RAIL_RADIUS + Vector3.UP * RAIL_HEIGHT)


# --- Корабли ---

func _send_convoy() -> void:
	var course: float = randf() * TAU
	var ahead := Vector3(cos(course), 0, sin(course))
	var side: Vector3 = ahead.cross(Vector3.UP)
	var speed: float = randf_range(SHIP_SPEED.x, SHIP_SPEED.y)
	var start: Vector3 = -ahead * SHIP_EDGE + side * randf_range(-130.0, 130.0) + Vector3.UP * randf_range(SHIP_HEIGHT.x, SHIP_HEIGHT.y)
	if randf() < 0.3:
		# Звено истребителей: быстрее и ниже грузовиков.
		for i in 3:
			_add_ship(_make_jet(), start + side * (i - 1) * 16.0 - ahead * absf(i - 1) * 13.0, ahead * speed * 2.4)
		return
	for i in randi_range(1, 3):
		_add_ship(_make_freighter(), start - ahead * i * 46.0 + side * (i % 2) * 28.0 + Vector3.UP * i * 5.0, ahead * speed)


func _add_ship(node: Node3D, start: Vector3, speed: Vector3) -> void:
	add_child(node)
	node.transform = Transform3D(Basis.looking_at(speed), start)
	_ships.append({"node": node, "speed": speed})


func _make_freighter() -> Node3D:
	var ship: MeshInstance3D = _models["Freighter"].duplicate()
	for x: float in [-7.6, 7.6]:
		var flame := JetFlame.create(1.35, 11.0, Color(0.4, 0.75, 1.0))
		flame.position = Vector3(x, 0.9, 13.0)
		ship.add_child(flame)
	return ship


func _make_jet() -> Node3D:
	var jet: Node3D = JET.instantiate()
	for mesh: MeshInstance3D in jet.find_children("*", "MeshInstance3D", true, false):
		for i in mesh.mesh.get_surface_count():
			mesh.set_surface_override_material(i, JET_GLOW if "glow" in mesh.mesh.surface_get_material(i).resource_name else JET_METAL)
	var flame := JetFlame.create(0.5, 7.0, Color(1.0, 0.6, 0.3))
	flame.position = Vector3(0, 1.0, 5.0)
	jet.add_child(flame)
	return jet


# --- Далёкий бой ---

func _make_flash() -> MeshInstance3D:
	var spot := GradientTexture2D.new()
	spot.gradient = Gradient.new()
	spot.gradient.offsets = PackedFloat32Array([0.0, 0.3, 1.0])
	spot.gradient.colors = PackedColorArray([Color.WHITE, Color(0.35, 0.35, 0.35), Color.BLACK])
	spot.fill = GradientTexture2D.FILL_RADIAL
	spot.fill_from = Vector2(0.5, 0.5)
	spot.fill_to = Vector2(1.0, 0.5)
	var look := StandardMaterial3D.new()
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	look.billboard_keep_scale = true
	look.disable_fog = true
	look.albedo_texture = spot
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	quad.material = look
	var flash := MeshInstance3D.new()
	flash.mesh = quad
	flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flash.visible = false
	flash.set_meta("power", 0.0)
	add_child(flash)
	return flash


func _burn_flashes(delta: float) -> void:
	_flash_wait -= delta
	if _flash_wait <= 0.0:
		_flash_wait = randf_range(0.08, 0.25) if randf() < 0.45 else randf_range(FLASH_PAUSE.x, FLASH_PAUSE.y)
		var flash: MeshInstance3D = _flashes.pick_random()
		var angle: float = randf() * TAU
		flash.position = Vector3(cos(angle), 0, sin(angle)) * FLASH_RADIUS + Vector3.UP * randf_range(12.0, 46.0)
		flash.scale = Vector3.ONE * randf_range(70.0, 170.0)
		flash.set_meta("power", randf_range(0.35, 1.0))
		flash.set_meta("tint", [Color(1.0, 0.55, 0.25), Color(1.0, 0.8, 0.55), Color(0.5, 0.75, 1.0)].pick_random())
	for flash: MeshInstance3D in _flashes:
		var power: float = flash.get_meta("power")
		flash.visible = power > 0.01
		if flash.visible:
			(flash.mesh.surface_get_material(0) as StandardMaterial3D).albedo_color = flash.get_meta("tint") * power
			flash.set_meta("power", maxf(power - delta * 3.2, 0.0))
