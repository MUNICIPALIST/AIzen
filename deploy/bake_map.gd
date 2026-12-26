extends SceneTree
## Рисует план местности для карты боя: лучами сверху меряет высоты уровня
## и раскрашивает их. Запускай после того, как передвинул постройки:
## godot_console --headless --path . --script deploy/bake_map.gd -- defense
## godot_console --headless --path . --script deploy/bake_map.gd -- dam
## godot_console --headless --path . --script deploy/bake_map.gd -- bases
## godot_console --headless --path . --script deploy/bake_map.gd -- four

const SIDE: int = 1024
const GROUND := Color(0.115, 0.15, 0.185)
const ROAD := Color(0.215, 0.25, 0.285)
const LOW := Color(0.30, 0.36, 0.41)
const HIGH := Color(0.60, 0.67, 0.73)
const LINE := Color(0.80, 0.90, 0.98)

var _heights := PackedFloat32Array()


func _initialize() -> void:
	_bake()


func _bake() -> void:
	var kind: String = OS.get_cmdline_user_args()[0]
	Network.set_kind(kind)
	await process_frame
	Network.open_level(self)
	# Столкновения уровня появляются не сразу.
	for i in 60:
		await physics_frame
	for group: String in ["player", "enemies", "rovers"]:
		for node: Node in get_nodes_in_group(group):
			node.process_mode = Node.PROCESS_MODE_DISABLED
			if node is CollisionObject3D:
				node.collision_layer = 0
	await physics_frame
	await physics_frame
	var waves: DefenseWaves = current_scene.get_node("WaveManager")
	var area: Rect2 = TacticalMap.get_area(waves) if Network.is_round() else TacticalMap.BASES_AREA
	_measure(area)
	var ground: ShaderMaterial = load({"dam": "res://scenes/canyon/ground_dam.tres", "defense": "res://scenes/defense/snow_ground_center.tres", "bases": "res://scenes/defense/snow_ground.tres", "four": "res://scenes/defense/snow_ground_four.tres"}[kind])
	var lanes: Image = (ground.get_shader_parameter("lanes") as Texture2D).get_image()
	if lanes.is_compressed():
		lanes.decompress()
	var own_area: Variant = ground.get_shader_parameter("area")
	# У «Двух баз» размер записан в самом шейдере.
	var lanes_area: Vector4 = own_area if own_area is Vector4 else Vector4(-36.5, -52.5, 73.0, 105.0)
	var picture := Image.create(SIDE, SIDE, false, Image.FORMAT_RGB8)
	for y in SIDE:
		for x in SIDE:
			var point: Vector2 = area.position + Vector2(x + 0.5, y + 0.5) / SIDE * area.size
			var part := Vector2((point.x - lanes_area.x) / lanes_area.z, (point.y - lanes_area.y) / lanes_area.w)
			var road: float = 0.0
			if part.x >= 0.0 and part.y >= 0.0 and part.x < 1.0 and part.y < 1.0:
				road = lanes.get_pixel(int(part.x * lanes.get_width()), int(part.y * lanes.get_height())).r
			picture.set_pixel(x, y, _get_color(x, y, road))
	var path: String = "res://assets/map/%s.png" % kind
	picture.save_png(path)
	print("BAKED ", path, " ", area)
	quit()


func _measure(area: Rect2) -> void:
	_heights.resize(SIDE * SIDE)
	var space: PhysicsDirectSpaceState3D = (current_scene as Node3D).get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.new()
	query.collision_mask = 1
	for y in SIDE:
		for x in SIDE:
			var point: Vector2 = area.position + Vector2(x + 0.5, y + 0.5) / SIDE * area.size
			query.from = Vector3(point.x, 60, point.y)
			query.to = Vector3(point.x, -5, point.y)
			var hit: Dictionary = space.intersect_ray(query)
			_heights[y * SIDE + x] = maxf(hit.position.y, 0.0) if hit else 0.0


func _get_height(x: int, y: int) -> float:
	return minf(_heights[clampi(y, 0, SIDE - 1) * SIDE + clampi(x, 0, SIDE - 1)], 14.0)


func _get_color(x: int, y: int, road: float) -> Color:
	var height: float = _get_height(x, y)
	var color: Color = GROUND.lerp(ROAD, road)
	if height > 0.35:
		color = LOW.lerp(HIGH, clampf(height / 9.0, 0.0, 1.0))
	# Свет падает с левого верхнего угла, вправо и вниз ложится тень.
	var slope: float = (_get_height(x + 1, y) - _get_height(x - 1, y)) + (_get_height(x, y + 1) - _get_height(x, y - 1))
	if height > 0.35:
		color = color.lightened(clampf(slope * 0.12, 0.0, 0.25)) if slope > 0.0 else color.darkened(clampf(-slope * 0.12, 0.0, 0.3))
	for step in range(1, 9):
		if _get_height(x - step, y - step) > height + step * 0.45 + 0.5:
			color = color.darkened(0.4)
			break
	# Светлая кромка у всего, за чем можно спрятаться.
	var drop: float = height - minf(minf(_get_height(x - 1, y), _get_height(x + 1, y)), minf(_get_height(x, y - 1), _get_height(x, y + 1)))
	if drop > 0.7:
		color = color.lerp(LINE, 0.55)
	return color
