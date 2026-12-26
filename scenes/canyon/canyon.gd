class_name Canyon
extends Node3D
## Каньон с плотиной: скалы, вода и мосты. Скалы вылеплены скриптами из
## deploy/canyon, план пола лежит там же в plan.py. Столкновения сохранены
## отдельно от моделей, потому что на сервере моделей нет.

const ROCK: String = "res://assets/models/canyon/canyon_rock.glb"
const WORKS: String = "res://assets/models/canyon/canyon_works.glb"
const CLIFF: String = "res://scenes/canyon/cliff.tres"
const ROOM: Image = preload("res://scenes/canyon/room.res")
const ROOF: Image = preload("res://scenes/canyon/roof.res")
## Сетка: клетка — метр, середина карты — в середине картинки.
const HALF: int = 128
const BRIDGES: Array[Vector3] = [Vector3(-16.4, 7.0, -52.0), Vector3(16.4, 7.0, -52.0)]
## Где вода падает и поднимает брызги: место и размах.
const FALLS: Array[Vector4] = [Vector4(-24.0, 0.4, 28.5, 2.6), Vector4(24.0, 0.4, 28.5, 2.6), Vector4(0.0, 3.0, 35.6, 9.0)]
const ROAR: AudioStream = preload("res://assets/audio/water_loop.wav")


## Сколько метров от точки до ближайшей скалы. Внутри скалы — ноль.
static func get_room(point: Vector3) -> float:
	return _read(ROOM, point) / 8.0


## До какой высоты здесь поднимается камень.
static func get_roof(point: Vector3) -> float:
	return _read(ROOF, point) / 5.0


## На других картах скал нет, и места там сколько угодно.
static func is_open(point: Vector3, radius: float) -> bool:
	return not Network.is_dam or point.y > 5.0 or get_room(point) > radius


static func _read(grid: Image, point: Vector3) -> float:
	return grid.get_pixel(clampi(floori(point.x) + HALF, 0, HALF * 2 - 1), clampi(floori(point.z) + HALF, 0, HALF * 2 - 1)).r * 255.0


func _ready() -> void:
	if Network.mode == Network.Mode.SERVER:
		return
	var rock: Node3D = load(ROCK).instantiate()
	var cliff: Material = load(CLIFF)
	for part: MeshInstance3D in rock.find_children("*", "MeshInstance3D", true, false):
		part.material_override = cliff
	add_child(rock)
	var works: Node3D = load(WORKS).instantiate()
	add_child(works)
	var span: MeshInstance3D = works.find_child("Bridge")
	_dress(span)
	_dress(works.find_child("Dam"))
	_dress(works.find_child("Flow"))
	_dress(works.find_child("Lake"))
	for i in BRIDGES.size():
		var bridge: MeshInstance3D = span if i == 0 else span.duplicate()
		if i > 0:
			works.add_child(bridge)
		bridge.transform = Transform3D(Basis(Vector3.UP, PI * 0.5), BRIDGES[i])
	for fall: Vector4 in FALLS:
		_add_spray(Vector3(fall.x, fall.y, fall.z), fall.w)


func _dress(part: MeshInstance3D) -> void:
	for i in part.mesh.get_surface_count():
		var kind: String = part.mesh.surface_get_material(i).resource_name
		var material: Material
		match kind:
			"concrete":
				material = MapDressing.CONCRETE
			"flow", "foam", "lake":
				material = load("res://scenes/canyon/%s.tres" % kind)
				part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			"lampw", "beacon", "dark":
				var plain := StandardMaterial3D.new()
				plain.albedo_color = Color(0.02, 0.025, 0.03) if kind == "dark" else Color(0.2, 0.2, 0.2)
				plain.roughness = 0.2
				if kind != "dark":
					plain.emission_enabled = true
					plain.emission = Color(1.0, 0.08, 0.04) if kind == "beacon" else Color(1.0, 0.86, 0.62)
					plain.emission_energy_multiplier = 5.0
				material = plain
			_:
				material = MapDressing.make_worn(kind, 0)
		part.set_surface_override_material(i, material)


## Водяная пыль и шум там, где падает вода.
func _add_spray(place: Vector3, reach: float) -> void:
	var spray := GPUParticles3D.new()
	var move := ParticleProcessMaterial.new()
	move.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	move.emission_box_extents = Vector3(reach, 0.3, 1.4)
	move.direction = Vector3(0, 1, -0.7)
	move.spread = 35.0
	move.initial_velocity_min = 0.8
	move.initial_velocity_max = 2.6
	move.gravity = Vector3(0.2, -0.5, -0.2)
	move.scale_min = 0.6
	move.scale_max = 1.5
	move.angle_max = 360.0
	var fade := GradientTexture1D.new()
	fade.gradient = Gradient.new()
	fade.gradient.offsets = PackedFloat32Array([0.0, 0.2, 1.0])
	fade.gradient.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0.3), Color(1, 1, 1, 0)])
	move.color_ramp = fade
	spray.process_material = move
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 2.6
	quad.material = MobSmoke.create_material(Color(0.8, 0.86, 0.9, 0.32), 0.5)
	spray.draw_pass_1 = quad
	spray.amount = 18
	spray.lifetime = 2.6
	spray.preprocess = 2.6
	spray.position = place
	spray.visibility_aabb = AABB(Vector3(-reach - 4, -2, -8), Vector3(reach * 2 + 8, 10, 14))
	spray.visibility_range_end = 110.0
	add_child(spray)
	var sound := AudioStreamPlayer3D.new()
	sound.stream = ROAR
	sound.position = place
	sound.bus = &"SFX"
	sound.volume_db = -9.0
	sound.unit_size = 9.0
	sound.max_distance = 75.0
	sound.autoplay = true
	add_child(sound)
