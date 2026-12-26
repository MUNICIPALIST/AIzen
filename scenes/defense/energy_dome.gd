class_name EnergyDome
extends Node3D
## Энергетический купол: чужие заряды снаружи не проходят, свои — проходят.
## Нужен способности «Энергокупол» и щиту базы. У щита базы есть запас
## энергии (max_power), а купол способности просто исчезает по времени.

const SHADER: Shader = preload("res://scenes/defense/energy_dome.gdshader")
const HIT_SOUND: AudioStream = preload("res://assets/audio/shield_hit.wav")
const BREAK_SOUND: AudioStream = preload("res://assets/audio/shield_break.wav")

var radius: float = 5.0
var team: int = Team.BLUE
var color: Color = Color(0.3, 0.75, 1.0)
## Запас энергии. Ноль в max_power — запас не считаем.
var max_power: int = 0
var power: int = 0:
	set(value):
		var was_up: bool = is_up()
		power = clampi(value, 0, max_power)
		if is_node_ready() and was_up != is_up():
			_show_state()
## Через сколько секунд исчезнет. Ноль — не исчезает.
var life_time: float = 0.0

static var _shells: Dictionary[int, ArrayMesh] = {}

var _material := ShaderMaterial.new()
var _mesh := MeshInstance3D.new()
var _sound := AudioStreamPlayer3D.new()
var _strength: float = 0.0
var _hit_time: float = 10.0


func _ready() -> void:
	add_to_group("domes")
	_fit_shell()
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_material.shader = SHADER
	_material.set_shader_parameter("color", color)
	_mesh.material_override = _material
	add_child(_mesh)
	_sound.bus = &"SFX"
	_sound.unit_size = 14.0
	_sound.volume_db = -6.0
	add_child(_sound)


## Накрывает постройку: на земле круг шириной ground, верх на высоте top.
## Высокой постройке мало полушария, поэтому шар приподнят, а земля его срезает.
func cover(ground: float, top: float) -> void:
	if top > ground:
		radius = (ground * ground + top * top) / (2.0 * top)
		position.y = top - radius
	else:
		radius = ground
		position.y = 0.0
	_fit_shell()


func _fit_shell() -> void:
	if Network.mode != Network.Mode.SERVER:
		_mesh.mesh = _get_shell(8 if radius < 8.0 else (13 if radius < 11.5 else 17), position.y > 0.0)
	_mesh.scale = Vector3.ONE * radius
	_material.set_shader_parameter("low", -position.y / radius)


func _process(delta: float) -> void:
	_hit_time += delta
	var target: float = 1.0 if is_up() else 0.0
	if life_time > 0.0:
		life_time -= delta
		if life_time <= 0.4:
			target = 0.0
		if life_time <= 0.0:
			queue_free()
	_strength = move_toward(_strength, target, delta * 3.0)
	_mesh.visible = _strength > 0.0
	_material.set_shader_parameter("strength", _strength)
	_material.set_shader_parameter("hit_time", _hit_time)
	_material.set_shader_parameter("charge", float(power) / max_power if max_power > 0 else 1.0)


## Держит ли купол удар прямо сейчас.
func is_up() -> bool:
	return max_power == 0 or power > 0


## Принимает удар. Возвращает урон, на который энергии не хватило.
func absorb(amount: int) -> int:
	if max_power == 0:
		return 0
	var taken: int = mini(amount, power)
	power -= taken
	return amount - taken


## В купол попал чужой герой.
func take_damage(amount: int) -> void:
	if Network.is_host():
		absorb(amount)
	elif max_power > 0:
		_request_hit.rpc_id(1, amount)


@rpc("any_peer", "call_remote", "reliable")
func _request_hit(amount: int) -> void:
	if not Network.is_host() or not Network.is_bases:
		return
	if HitGuard.find_shooter(self, team):
		absorb(clampi(amount, 0, 60))


## Волна по куполу от места удара.
func show_hit(point: Vector3) -> void:
	_hit_time = 0.0
	_material.set_shader_parameter("hit_point", (point - global_position) / radius)
	if not _sound.playing:
		_sound.stream = HIT_SOUND
		_sound.pitch_scale = randf_range(0.9, 1.15)
		_sound.play()


func _show_state() -> void:
	if not is_up():
		_sound.stream = BREAK_SOUND
		_sound.play()


## Закрывает ли чужой купол цель от удара из точки from.
static func is_covered(world_tree: SceneTree, from: Vector3, to: Vector3, team_of_shot: int) -> bool:
	return not find_hit(world_tree, from, to, team_of_shot).is_empty()


## Взрыв снаружи: купол, до которого он достал, тратит энергию один раз.
static func take_blast(world_tree: SceneTree, point: Vector3, reach: float, team_of_shot: int, amount: int) -> void:
	for dome: EnergyDome in world_tree.get_nodes_in_group("domes"):
		var gap: float = dome.global_position.distance_to(point) - dome.radius
		if dome.team != team_of_shot and dome.is_up() and gap > 0.0 and gap < reach:
			dome.absorb(amount)


## Шар из ровных шестиугольных сот. Каждый угол треугольника помнит свой цвет:
## где два цвета поровну, там проходит граница соты. Нижняя половина нужна
## только приподнятому шару (is_raised).
static func _get_shell(parts: int, is_raised: bool) -> ArrayMesh:
	var key: int = parts * 2 + int(is_raised)
	if _shells.has(key):
		return _shells[key]
	var low: float = -0.8 if is_raised else 0.0
	var t: float = (1.0 + sqrt(5.0)) / 2.0
	var corners: Array[Vector3] = [
		Vector3(-1, t, 0), Vector3(1, t, 0), Vector3(-1, -t, 0), Vector3(1, -t, 0), Vector3(0, -1, t), Vector3(0, 1, t),
		Vector3(0, -1, -t), Vector3(0, 1, -t), Vector3(t, 0, -1), Vector3(t, 0, 1), Vector3(-t, 0, -1), Vector3(-t, 0, 1),
	]
	var faces: Array[int] = [
		0, 11, 5, 0, 5, 1, 0, 1, 7, 0, 7, 10, 0, 10, 11, 1, 5, 9, 5, 11, 4, 11, 10, 2, 10, 7, 6, 7, 1, 8,
		3, 9, 4, 3, 4, 2, 3, 2, 6, 3, 6, 8, 3, 8, 9, 4, 9, 5, 2, 4, 11, 6, 2, 10, 8, 6, 7, 9, 8, 1,
	]
	var points := PackedVector3Array()
	var colors := PackedColorArray()
	for f in range(0, faces.size(), 3):
		var a: Vector3 = corners[faces[f]].normalized()
		var right: Vector3 = (corners[faces[f + 1]].normalized() - a) / parts
		var down: Vector3 = (corners[faces[f + 2]].normalized() - a) / parts
		for i in parts:
			for j in parts - i:
				var at: Vector3 = a + right * i + down * j
				_add_triangle(points, colors, [at, at + right, at + down], low)
				if j < parts - i - 1:
					_add_triangle(points, colors, [at + right, at + right + down, at + down], low)
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = points
	arrays[Mesh.ARRAY_COLOR] = colors
	var shell := ArrayMesh.new()
	shell.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_shells[key] = shell
	return shell


static func _add_triangle(points: PackedVector3Array, colors: PackedColorArray, corners: Array[Vector3], low: float) -> void:
	if corners.all(func(corner: Vector3) -> bool: return corner.normalized().y < low):
		return
	for i in 3:
		points.append(corners[i].normalized())
		colors.append([Color(1, 0, 0), Color(0, 1, 0), Color(0, 0, 1)][i])


## Первый чужой купол, в который отрезок входит снаружи. Пусто — таких нет.
static func find_hit(world_tree: SceneTree, from: Vector3, to: Vector3, team_of_shot: int) -> Dictionary:
	var best: Dictionary = {}
	var best_part: float = INF
	for dome: EnergyDome in world_tree.get_nodes_in_group("domes"):
		if dome.team == team_of_shot or not dome.is_up():
			continue
		var start: Vector3 = from - dome.global_position
		var way: Vector3 = to - from
		var c: float = start.length_squared() - dome.radius ** 2
		var a: float = way.length_squared()
		var b: float = start.dot(way)
		var root: float = b * b - a * c
		# Изнутри выстрелы выходят свободно.
		if c <= 0.0 or root < 0.0 or a < 0.000001:
			continue
		var part: float = (-b - sqrt(root)) / a
		if part >= 0.0 and part <= 1.0 and part < best_part:
			best_part = part
			var point: Vector3 = from + way * part
			best = {"position": point, "normal": dome.global_position.direction_to(point), "collider": dome, "rid": RID()}
	return best
