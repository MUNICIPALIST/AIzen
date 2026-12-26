class_name MapRuin
extends Node3D
## Разрушение карты. Стены зданий ломаются по кускам (BuildingRuin), а скалы,
## контейнеры, баррикады, вышки и машины — целиком. Что сломалось, решает сервер.
## Перед каждой волной часть обломков восстанавливается: полностью — за 3–4 волны.

const RUBBLE: PackedScene = preload("res://assets/models/ruins/rubble.glb")
const FALL_SOUND: AudioStream = preload("res://assets/audio/collapse.wav")
const BREAK_SOUND: AudioStream = preload("res://assets/audio/cover_break.wav")
const PUFF: Shader = preload("res://scenes/defense/fx_puff.gdshader")
const PUFFS: Texture2D = preload("res://assets/textures/fx/puffs.png")
## Прочность вещей: по слову в названии.
const TOUGHNESS: Dictionary[String, float] = {
	"Ridge": 130.0, "Ice": 70.0, "Crystal": 70.0, "Container": 55.0, "Barricade": 35.0, "Habitat": 80.0, "Drill": 100.0,
	"Watch": 60.0, "Dish": 70.0, "Train": 130.0, "Truck": 65.0, "Boxes": 30.0, "Barrel": 20.0, "House": 110.0,
	"TerraceWall": 40.0, "Crates": 30.0, "Cover": 45.0,
}
## Камень крошится, остальное превращается в железный лом.
const STONES: Array[String] = ["Ridge", "Ice", "Crystal"]
## Какую часть сломанного чинит новая волна.
const HEAL_SHARE: float = 0.34
## Чинит всё, что пролежало столько волн.
const HEAL_WAVES: int = 3
## В «Двух базах» волн нет: чинится по времени.
const HEAL_TIME: float = 60.0
## Карту проходов пересчитываем не чаще.
const NAVIGATION_DELAY: float = 2.5
## Обвал ранит тех, кто внутри.
const COLLAPSE_DAMAGE: int = 60
const MAX_DUST: int = 10


class Prop:
	var body: CSGBox3D
	var left: float
	var full: float
	var is_broken: bool = false
	var age: int = 0
	var is_stone: bool = false
	var hidden: Array = []
	var rubble: Node3D


var _props: Array[Prop] = []
var _buildings: Array[Node] = []
var _ruins: Dictionary[int, BuildingRuin] = {}
var _ages: Dictionary[int, int] = {}
var _heaps: Dictionary[int, Array] = {}
var _navigation_wait: float = 0.0
var _heal_time: float = 0.0
var _dust: Array[GPUParticles3D] = []

static var _rubble_meshes: Array[Mesh] = []


static func find(tree: SceneTree) -> MapRuin:
	return tree.get_first_node_in_group("map_ruin") as MapRuin


## Для проверок и для кода, которому карта уже знакома.
static func hurt(tree: SceneTree, point: Vector3, radius: float, damage: float) -> void:
	tree.call_group("map_ruin", "hurt_at", point, radius, damage)


static func chip(tree: SceneTree, point: Vector3, radius: float, damage: int) -> void:
	tree.call_group("map_ruin", "chip_at", point, radius, damage)


## Взрыв рядом. Работает только там, где решается игра. Пушки и снаряды зовут
## это через группу map_ruin: прямая ссылка замкнула бы скрипты в круг.
func hurt_at(point: Vector3, radius: float, damage: float) -> void:
	if Network.is_host():
		_hurt(point, radius, damage)


## Выстрел героя: игрок сообщает серверу, куда попал.
func chip_at(point: Vector3, radius: float, damage: int) -> void:
	if Network.is_host():
		_hurt(point, radius, damage)
	else:
		_ask_chip.rpc_id(1, point, radius, damage)


@rpc("any_peer", "call_remote", "reliable")
func _ask_chip(point: Vector3, radius: float, damage: int) -> void:
	if Network.is_host() and point.is_finite() and HitGuard.find_shooter(self):
		_hurt(point, clampf(radius, 0.1, 12.0), clampi(damage, 0, 300))


static func heal(tree: SceneTree) -> void:
	var ruin: MapRuin = find(tree)
	if ruin and Network.is_host():
		ruin._heal()


## Всё сломанное: для того, кто вошёл посреди боя.
static func describe(tree: SceneTree) -> Array:
	var ruin: MapRuin = find(tree)
	if ruin == null:
		return []
	var props: PackedInt32Array = []
	for i in ruin._props.size():
		if ruin._props[i].is_broken:
			props.append(i)
	var houses: Dictionary = {}
	for i: int in ruin._ruins:
		houses[i] = ruin._ruins[i].describe()
	return [props, houses]


static func restore(tree: SceneTree, state: Array) -> void:
	var ruin: MapRuin = find(tree)
	if ruin == null or state.is_empty():
		return
	ruin._show_props(state[0], true)
	for i: int in state[1]:
		var house: BuildingRuin = ruin._get_ruin(i)
		var row: Array = state[1][i]
		if row[0]:
			house.collapse(true)
			ruin._add_heap(i)
		else:
			house.set_stage(row[1], 1)
			house.set_stage(row[2], 2)


func _ready() -> void:
	_buildings = get_tree().get_nodes_in_group("buildings")
	var geometry: Node = get_parent().get_node("Geometry")
	for body: Node in geometry.get_children():
		if not body is CSGBox3D or ("Terrace" in body.name and not "TerraceWall" in body.name) or "Portal" in body.name:
			continue
		for word: String in TOUGHNESS:
			if word in body.name:
				var prop := Prop.new()
				prop.body = body
				prop.full = TOUGHNESS[word]
				prop.left = prop.full
				prop.is_stone = word in STONES
				_props.append(prop)
				break
	ExactShapes.fit(get_parent())
	if Network.mode != Network.Mode.SERVER:
		_warm_up()
	# Здания делим на куски по одному, чтобы бой не дёрнулся при первом взрыве.
	for i in _buildings.size():
		await get_tree().create_timer(0.1).timeout
		_get_ruin(i)


## Видеокарта собирает шейдеры дыр заранее, а не посреди боя.
func _warm_up() -> void:
	var blank := ImageTexture3D.new()
	blank.create(Image.FORMAT_R8, 1, 1, 1, false, [Image.create_empty(1, 1, false, Image.FORMAT_R8)])
	for shader: Shader in [BuildingRuin.SHADER, BuildingRuin.GLOW]:
		var mesh := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3.ONE * 0.02
		mesh.mesh = box
		var material := ShaderMaterial.new()
		material.shader = shader
		material.set_shader_parameter("ruin_map", blank)
		mesh.material_override = material
		mesh.position = Vector3(0, 0.5, 0)
		add_child(mesh)
		get_tree().create_timer(4.0).timeout.connect(mesh.queue_free)


func _physics_process(delta: float) -> void:
	if not Network.is_host():
		return
	if _navigation_wait > 0.0:
		_navigation_wait -= delta
		if _navigation_wait <= 0.0:
			get_tree().call_group("navigation_area", "rebuild")
	if Network.is_bases:
		_heal_time += delta
		if _heal_time > HEAL_TIME:
			_heal_time = 0.0
			_heal()


## Игрок сменил качество прямо в бою.
func redress() -> void:
	for house: BuildingRuin in _ruins.values():
		house.redress()


func _get_ruin(index: int) -> BuildingRuin:
	if not _ruins.has(index):
		_ruins[index] = BuildingRuin.new(_buildings[index])
	return _ruins[index]


# --- Сервер ---

func _hurt(point: Vector3, radius: float, damage: float) -> void:
	for i in _buildings.size():
		var building: Building = _buildings[i]
		if not building.has_inside(point, radius + 0.5) and not (building.has_inside(point - Vector3.UP * 1.5, radius)):
			continue
		var house: BuildingRuin = _get_ruin(i)
		if house.is_collapsed:
			continue
		var changed: Array[PackedInt32Array] = house.hurt(point, radius, damage)
		if changed[0]:
			_break.rpc(i, changed[0], 1)
		if changed[1]:
			_ages[i] = 0
			_break.rpc(i, changed[1], 2)
			_navigation_wait = NAVIGATION_DELAY
			if house.is_too_weak():
				_collapse.rpc(i)
				_crush(building)
	var broken: PackedInt32Array = []
	for i in _props.size():
		var prop: Prop = _props[i]
		if prop.is_broken or prop.body.global_position.distance_to(point) > radius + prop.body.size.length() * 0.5:
			continue
		var own: Vector3 = prop.body.to_local(point)
		var half: Vector3 = prop.body.size * 0.5
		if own.distance_to(own.clamp(-half, half)) > radius:
			continue
		prop.left -= damage
		if prop.left <= 0.0:
			prop.age = 0
			broken.append(i)
	if broken:
		_show_props.rpc(broken, true)
		_navigation_wait = NAVIGATION_DELAY


## Крыша падает на головы: достаётся и врагам, и героям.
func _crush(building: Building) -> void:
	for robot: Robot in get_tree().get_nodes_in_group("enemies"):
		if robot.health.is_alive() and not robot.is_flying and building.has_inside(robot.global_position):
			robot.take_damage(COLLAPSE_DAMAGE)
	for hero: Player in get_tree().get_nodes_in_group("player"):
		if hero.health.is_alive() and building.has_inside(hero.global_position):
			hero.take_damage(4, Player.Source.OTHER, "Обвал здания")


func _get_bodies() -> Array[Vector3]:
	var bodies: Array[Vector3] = []
	for node: Node3D in get_tree().get_nodes_in_group("player") + get_tree().get_nodes_in_group("enemies"):
		bodies.append(node.global_position)
	return bodies


func _heal() -> void:
	var bodies: Array[Vector3] = _get_bodies()
	for i: int in _ruins:
		var house: BuildingRuin = _ruins[i]
		_ages[i] = _ages.get(i, 0) + 1
		var repairs: PackedInt32Array = house.pick_repairs(1.0 if _ages[i] > HEAL_WAVES else HEAL_SHARE, bodies)
		if repairs.is_empty():
			continue
		if house.is_collapsed:
			_rebuild_house.rpc(i)
		_break.rpc(i, repairs, 0)
		_navigation_wait = 1.0
	var fixed: PackedInt32Array = []
	for i in _props.size():
		var prop: Prop = _props[i]
		if not prop.is_broken:
			prop.left = prop.full
			continue
		prop.age += 1
		if prop.age <= HEAL_WAVES and randf() > HEAL_SHARE:
			continue
		var room := AABB(-prop.body.size * 0.5, prop.body.size).grow(1.2)
		if not bodies.any(func(point: Vector3) -> bool: return room.has_point(prop.body.to_local(point))) and not _has_tower(prop):
			fixed.append(i)
	if fixed:
		_show_props.rpc(fixed, false)
		_navigation_wait = 1.0


## На освободившемся месте могли построить башню.
func _has_tower(prop: Prop) -> bool:
	var room := AABB(-prop.body.size * 0.5, prop.body.size).grow(1.6)
	return get_tree().get_nodes_in_group("turrets").any(func(turret: Turret) -> bool: return room.has_point(prop.body.to_local(turret.global_position)))


# --- У всех ---

@rpc("authority", "call_local", "reliable")
func _break(index: int, items: PackedInt32Array, stage: int) -> void:
	var house: BuildingRuin = _get_ruin(index)
	house.set_stage(items, stage)
	if Network.mode == Network.Mode.SERVER:
		return
	if stage == 0:
		for i in mini(items.size(), 4):
			_puff(house.get_center(items[i * items.size() / 4]), 1.4)
		_thin_heap(index)
		return
	if stage == 1:
		Debris.throw_plates(self, house.get_center(items[0]), 3, 1.0, Color(0.55, 0.54, 0.52))
		return
	for i in mini(items.size(), 5):
		var point: Vector3 = house.get_center(items[i])
		Debris.throw_plates(self, point, 4, 2.4, Color(0.55, 0.54, 0.52), Vector3.UP * 2.0)
		if i < 2:
			_puff(point, 1.5)
	for item: int in items:
		if house.pieces[item].is_base and _heaps.get(index, []).size() < 26:
			var place: Vector3 = house.get_center(item)
			place.y = _buildings[index].global_position.y
			_heaps.get_or_add(index, []).append(_add_rubble(place, Vector3(2.6, 2.4, 2.6), item % 2))
	_play(BREAK_SOUND, house.get_center(items[0]), 0.0, 0.7)


@rpc("authority", "call_local", "reliable")
func _collapse(index: int) -> void:
	_get_ruin(index).collapse(true)
	if Network.mode == Network.Mode.SERVER:
		return
	var building: Building = _buildings[index]
	_add_heap(index)
	var middle: Vector3 = building.global_position
	for i in 5:
		var point: Vector3 = building.to_global(Vector3(randf_range(-0.4, 0.4) * building.size.x, 1.0, randf_range(-0.4, 0.4) * building.size.z))
		_puff(point, 4.5)
		Debris.throw_plates(self, point + Vector3.UP * 2.0, 5, 3.6, Color(0.5, 0.5, 0.5), Vector3.UP * 4.0)
	_play(FALL_SOUND, middle, 4.0, 1.0)
	CameraShake.add(get_viewport().get_camera_3d(), middle, 1.0)
	get_tree().call_group("player_ui", "show_big", "ЗДАНИЕ РУХНУЛО")


@rpc("authority", "call_local", "reliable")
func _rebuild_house(index: int) -> void:
	_get_ruin(index).collapse(false)


@rpc("authority", "call_local", "reliable")
func _show_props(items: PackedInt32Array, is_broken: bool) -> void:
	for i: int in items:
		var prop: Prop = _props[i]
		if prop.is_broken == is_broken:
			continue
		prop.is_broken = is_broken
		prop.body.use_collision = not is_broken
		ExactShapes.switch(prop.body, not is_broken)
		if not is_broken:
			prop.left = prop.full
		if Network.mode == Network.Mode.SERVER:
			continue
		var center: Vector3 = prop.body.global_position
		if is_broken:
			_hide_prop(prop)
			var size: Vector3 = prop.body.size
			prop.rubble = Node3D.new()
			add_child(prop.rubble)
			# Длинную вещь засыпаем несколькими кучами, иначе камни вытянутся.
			var count := Vector2i(maxi(roundi(size.x / 4.0), 1), maxi(roundi(size.z / 4.0), 1))
			for x in count.x:
				for z in count.y:
					var spot := Vector3(((x + 0.5) / count.x - 0.5) * size.x, -size.y * 0.5, ((z + 0.5) / count.y - 0.5) * size.z)
					var heap: MeshInstance3D = _add_rubble(prop.body.to_global(spot), Vector3(size.x / count.x * 1.35, clampf(size.y * randf_range(1.2, 1.9), 1.6, 5.5), size.z / count.y * 1.35), (i + x + z) % 2 if prop.is_stone else 2, prop.body.global_basis)
					heap.reparent(prop.rubble)
			for k in clampi(int(size.length() / 5.0), 1, 4):
				var point: Vector3 = prop.body.to_global(Vector3(randf_range(-0.4, 0.4), 0.0, randf_range(-0.4, 0.4)) * size)
				_puff(point, clampf(size.length() * 0.28, 1.4, 3.5))
				Debris.throw_plates(self, point, 5, clampf(size.y * 0.8, 1.4, 3.6), Color(0.45, 0.42, 0.4), Vector3.UP * 3.0)
			_play(FALL_SOUND if prop.full > 100.0 else BREAK_SOUND, center, 0.0, 1.25)
			CameraShake.add(get_viewport().get_camera_3d(), center, 0.5)
		else:
			_puff(center, 2.0)
			for row: Array in prop.hidden:
				if is_instance_valid(row[0]):
					row[0].set(row[1], row[2])
			prop.hidden.clear()
			if is_instance_valid(prop.rubble):
				prop.rubble.queue_free()


## Прячет всё, что видно на месте вещи: и снежный вид, и вид других стилей.
## Видимость занята сменой стиля, поэтому убираем вещи из слоёв рисования.
func _hide_prop(prop: Prop) -> void:
	var room := AABB(-prop.body.size * 0.5, prop.body.size).grow(0.9)
	room.position.y -= 0.6
	room.size.y += 2.5
	for holder: String in ["Decor", "Style", "Crystals"]:
		var parent: Node = get_parent().get_node_or_null(holder)
		for node: Node in parent.get_children() if parent else []:
			var thing := node as Node3D
			if thing == null or thing is MultiMeshInstance3D or not room.has_point(prop.body.to_local(_get_middle(thing))):
				continue
			for item: Node in [thing] + thing.find_children("*", "Node3D", true, false):
				if item is Light3D:
					prop.hidden.append([item, "light_energy", item.light_energy])
					item.light_energy = 0.0
				elif item is VisualInstance3D:
					prop.hidden.append([item, "layers", item.layers])
					item.layers = 0
	# Сам блок виден только у некоторых вещей.
	prop.hidden.append([prop.body, "layers", prop.body.layers])
	prop.body.layers = 0


func _get_middle(thing: Node3D) -> Vector3:
	if thing is MeshInstance3D and thing.mesh:
		return thing.global_transform * thing.mesh.get_aabb().get_center()
	for mesh: MeshInstance3D in thing.find_children("*", "MeshInstance3D", true, false):
		if mesh.mesh:
			return mesh.global_transform * mesh.mesh.get_aabb().get_center()
	return thing.global_position


# --- Обломки, пыль и звук ---

func _add_rubble(place: Vector3, size: Vector3, kind: int, turn := Basis.IDENTITY) -> MeshInstance3D:
	if _rubble_meshes.is_empty():
		var kit: Node = RUBBLE.instantiate()
		for part: String in ["Rubble0", "Rubble1", "Scrap0"]:
			_rubble_meshes.append(kit.find_child(part, true, false).mesh)
		kit.free()
	var mesh := MeshInstance3D.new()
	mesh.mesh = _rubble_meshes[kind]
	mesh.visibility_range_end = 95.0
	mesh.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(mesh)
	mesh.global_transform = Transform3D(turn.orthonormalized() * Basis(Vector3.UP, PI * float(int(place.x * 7.0) % 2)) * Basis.from_scale(size / Vector3(0.84, 1.0, 0.84)), place - Vector3.UP * 0.04)
	return mesh


## Гора обломков на месте рухнувшего здания.
func _add_heap(index: int) -> void:
	if Network.mode == Network.Mode.SERVER:
		return
	var building: Building = _buildings[index]
	var list: Array = _heaps.get_or_add(index, [])
	var count := Vector2i(maxi(roundi(building.size.x / 6.0), 1), maxi(roundi(building.size.z / 6.0), 1))
	for x in count.x:
		for z in count.y:
			var spot := Vector3((x + 0.5) / count.x - 0.5, 0.0, (z + 0.5) / count.y - 0.5) * building.size
			list.append(_add_rubble(building.to_global(spot * Vector3(1, 0, 1)), Vector3(7.8, randf_range(5.0, 9.0), 7.8), (x + z) % 3, building.global_basis))


## Дом чинят — обломков у него всё меньше.
func _thin_heap(index: int) -> void:
	var list: Array = _heaps.get(index, [])
	var house: BuildingRuin = _ruins[index]
	var broken: int = house.pieces.filter(func(piece: BuildingRuin.Piece) -> bool: return piece.stage == 2).size()
	var left: int = 0 if broken == 0 else ceili(list.size() * 0.6)
	while list.size() > left:
		var heap: Variant = list.pop_back()
		if is_instance_valid(heap):
			heap.queue_free()


func _puff(point: Vector3, size: float) -> void:
	if Toaster.is_on or Graphics.values.detail == 0:
		return
	_dust = _dust.filter(func(old: Variant) -> bool: return is_instance_valid(old))
	var dust: GPUParticles3D = null
	if _dust.size() < MAX_DUST:
		dust = _make_dust()
	else:
		dust = _dust.pop_front()
	_dust.append(dust)
	dust.global_position = point
	dust.scale = Vector3.ONE * size
	dust.restart()


func _make_dust() -> GPUParticles3D:
	var dust := GPUParticles3D.new()
	dust.amount = 20
	dust.lifetime = 2.6
	dust.local_coords = true
	dust.one_shot = true
	dust.explosiveness = 0.92
	dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dust.visibility_aabb = AABB(Vector3.ONE * -4.0, Vector3.ONE * 8.0)
	var way := ParticleProcessMaterial.new()
	way.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	way.emission_sphere_radius = 0.5
	way.direction = Vector3.UP
	way.spread = 85.0
	way.initial_velocity_min = 0.5
	way.initial_velocity_max = 2.4
	way.damping_min = 0.8
	way.damping_max = 1.4
	way.gravity = Vector3(0, 0.12, 0)
	way.scale_min = 0.8
	way.scale_max = 1.6
	way.angle_min = -180.0
	way.angle_max = 180.0
	way.anim_offset_max = 1.0
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.35))
	grow.add_point(Vector2(1, 1))
	var growth := CurveTexture.new()
	growth.curve = grow
	way.scale_curve = growth
	var fade := Gradient.new()
	fade.colors = PackedColorArray([Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.9), Color(1, 1, 1, 0.0)])
	fade.offsets = PackedFloat32Array([0.0, 0.08, 1.0])
	var ramp := GradientTexture1D.new()
	ramp.gradient = fade
	way.color_ramp = ramp
	dust.process_material = way
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 1.5
	var look := ShaderMaterial.new()
	look.shader = PUFF
	look.set_shader_parameter("puffs", PUFFS)
	look.set_shader_parameter("smoke", Color(0.62, 0.59, 0.55))
	look.set_shader_parameter("use_ground", 0.35)
	look.set_shader_parameter("density", 1.0)
	look.set_shader_parameter("soft", 1.0)
	quad.material = look
	dust.draw_pass_1 = quad
	dust.emitting = false
	add_child(dust)
	return dust


func _play(stream: AudioStream, point: Vector3, volume: float, pitch: float) -> void:
	var sound := AudioStreamPlayer3D.new()
	sound.stream = stream
	sound.bus = &"SFX"
	sound.volume_db = volume
	sound.pitch_scale = pitch * randf_range(0.92, 1.08)
	sound.unit_size = 12.0
	sound.max_distance = 140.0
	add_child(sound)
	sound.global_position = point
	sound.play()
	sound.finished.connect(sound.queue_free)
