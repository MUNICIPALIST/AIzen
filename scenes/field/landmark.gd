extends StaticBody3D
## Огромная вещь, которую видно со всей карты: разбитый крейсер, вышка, павший
## гигант. Скрипт отвечает только за вид: дым, искры, мигание, вращение колец.

## Где дымит и насколько густо. Точки — в осях самой вещи.
@export var smokes := PackedVector3Array()
@export var smoke_size: float = 4.0
## Где время от времени сыплются искры.
@export var sparks := PackedVector3Array()
## Сколько раз в секунду мигают красные огни. Ноль — не мигают.
@export var blink: float = 0.0
## Скорость вращения колец.
@export var spin: float = 0.0

const SPIN_WORD: String = "Spin"
const RING_PAINT: Material = preload("res://assets/models/turrets/t_paint.tres")
const RING_METAL: Material = preload("res://assets/models/turrets/t_metal.tres")

var _rings: Array[MeshInstance3D] = []
var _light: StandardMaterial3D
var _power: float = 1.0
var _time: float = 0.0
var _next_spark: float = 2.0
var _bursts: Array[GPUParticles3D] = []
var _flash: OmniLight3D


func _ready() -> void:
	set_process(false)
	if Network.mode == Network.Mode.SERVER:
		return
	if Toaster.is_on:
		add_to_group("toaster_asleep")
		return
	wake_up()


func wake_up() -> void:
	remove_from_group("toaster_asleep")
	for mesh: MeshInstance3D in $Model.find_children("*", "MeshInstance3D", true, false):
		var is_ring: bool = SPIN_WORD in mesh.name
		if is_ring:
			_rings.append(mesh)
		for i in mesh.mesh.get_surface_count():
			var material: Material = mesh.mesh.surface_get_material(i)
			if material.resource_name == "glow_red" and blink > 0.0:
				if _light == null:
					_light = material.duplicate()
					_power = _light.emission_energy_multiplier
				mesh.set_surface_override_material(i, _light)
			elif is_ring and material.resource_name.begins_with("ring_"):
				# Обычный материал карты лежит по миру: на кольце он бы поплыл.
				mesh.set_surface_override_material(i, RING_PAINT if material.resource_name == "ring_hull" else RING_METAL)
	for spot: Vector3 in smokes:
		MapStyle.add_smoke(self, spot, Color(0.13, 0.12, 0.12, 0.34), smoke_size * 1.7, smoke_size * 0.6, 44)
	for spot: Vector3 in sparks:
		_add_burst(spot)
	if sparks:
		_flash = OmniLight3D.new()
		_flash.light_color = Color(1.0, 0.72, 0.4)
		_flash.omni_range = 11.0
		_flash.light_energy = 0.0
		_flash.distance_fade_enabled = true
		_flash.distance_fade_begin = 60.0
		add_child(_flash)
	set_process(true)


func _process(delta: float) -> void:
	_time += delta
	for i in _rings.size():
		_rings[i].rotate_y(spin * delta * (1.0 if i % 2 == 0 else -1.6))
	if _light:
		_light.emission_energy_multiplier = _power * (0.08 + 0.92 * smoothstep(0.1, 0.9, 0.5 + 0.5 * sin(_time * blink * TAU)))
	if _flash == null:
		return
	_flash.light_energy = move_toward(_flash.light_energy, 0.0, delta * 14.0)
	_next_spark -= delta
	if _next_spark <= 0.0:
		_next_spark = randf_range(0.12, 0.3) if randf() < 0.4 else randf_range(1.5, 5.0)
		var burst: GPUParticles3D = _bursts.pick_random()
		burst.restart()
		_flash.position = burst.position
		_flash.light_energy = randf_range(2.0, 5.0)


func _add_burst(spot: Vector3) -> void:
	var burst := GPUParticles3D.new()
	burst.position = spot
	burst.amount = 26
	burst.lifetime = 1.3
	burst.one_shot = true
	burst.explosiveness = 0.9
	burst.emitting = false
	burst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	burst.visibility_aabb = AABB(Vector3(-6, -9, -6), Vector3(12, 13, 12))
	burst.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Y_TO_VELOCITY
	var move := ParticleProcessMaterial.new()
	move.direction = Vector3.UP
	move.spread = 75.0
	move.initial_velocity_min = 1.5
	move.initial_velocity_max = 6.0
	move.gravity = Vector3(0, -9.8, 0)
	move.scale_min = 0.5
	burst.process_material = move
	var streak := BoxMesh.new()
	streak.size = Vector3(0.025, 0.22, 0.025)
	var look := StandardMaterial3D.new()
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.albedo_color = Color(1.0, 0.75, 0.4) * 5.0
	streak.material = look
	burst.draw_pass_1 = streak
	add_child(burst)
	_bursts.append(burst)
