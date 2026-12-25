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

var _material := ShaderMaterial.new()
var _mesh := MeshInstance3D.new()
var _sound := AudioStreamPlayer3D.new()
var _strength: float = 0.0
var _hit_time: float = 10.0


func _ready() -> void:
	add_to_group("domes")
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 1.0
	sphere.is_hemisphere = true
	sphere.radial_segments = 48
	sphere.rings = 20
	_mesh.mesh = sphere
	_mesh.scale = Vector3.ONE * radius
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_material.shader = SHADER
	_material.set_shader_parameter("color", color)
	_material.set_shader_parameter("cells", radius * 1.3)
	_mesh.material_override = _material
	add_child(_mesh)
	_sound.bus = &"SFX"
	_sound.unit_size = 14.0
	_sound.volume_db = -6.0
	add_child(_sound)


func set_radius(value: float) -> void:
	radius = value
	_mesh.scale = Vector3.ONE * radius
	_material.set_shader_parameter("cells", radius * 1.3)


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
	for hero: Player in get_tree().get_nodes_in_group("player"):
		if hero.peer_id == multiplayer.get_remote_sender_id() and hero.team != team:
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
