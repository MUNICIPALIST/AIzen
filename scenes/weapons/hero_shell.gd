class_name HeroShell
extends Node3D
## Снаряд из пушки героя: ракета летит прямо, граната — по дуге. Летит он у всех
## одинаково, а попадание считает только тот, кто стрелял (is_real).

enum Kind { NONE, ROCKET, GRENADE }

const LIFE_TIME: float = 5.0
const ROCKET_START: float = 26.0
const ROCKET_SPEED: float = 75.0
const GRENADE_SPEED: float = 34.0
const GRENADE_RISE: float = 3.0
const GRAVITY: float = 17.0

static var _meshes: Array[Mesh] = []

var is_real: bool = false
## Из какой пушки. Её могли уже сменить, поэтому описание храним отдельно.
var blaster: Blaster
var weapon: WeaponData
var exclude: Array[RID] = []

var _velocity: Vector3
var _time: float = 0.0
var _from: Vector3


static func launch(owner: Blaster, from: Vector3, way: Vector3, real: bool, skip: Array[RID] = []) -> HeroShell:
	var shell := HeroShell.new()
	shell.blaster = owner
	shell.weapon = owner.weapon
	shell.is_real = real
	shell.exclude = skip
	owner.get_tree().current_scene.add_child(shell)
	shell._start(from, way)
	return shell


## Снаряд боевой машины. Описание у него своё, а не от пушки в руках. Бомба
## (граната) летит с готовой скоростью way.
static func launch_from(owner: Blaster, data: WeaponData, from: Vector3, way: Vector3, real: bool, skip: Array[RID], size: float) -> void:
	var shell := HeroShell.new()
	shell.blaster = owner
	shell.weapon = data
	shell.is_real = real
	shell.exclude = skip
	owner.get_tree().current_scene.add_child(shell)
	shell._start(from, way)
	shell.scale = Vector3.ONE * size
	if data.shell == Kind.GRENADE:
		shell._velocity = way


func _start(from: Vector3, way: Vector3) -> void:
	_from = from
	global_position = from
	if weapon.shell == Kind.ROCKET:
		_velocity = way * ROCKET_START
	else:
		_velocity = way * GRENADE_SPEED + Vector3.UP * GRENADE_RISE
	_turn()
	if Network.mode != Network.Mode.SERVER:
		_dress()
	reset_physics_interpolation()


func _physics_process(delta: float) -> void:
	_time += delta
	if weapon.shell == Kind.ROCKET:
		_velocity = _velocity.normalized() * minf(_velocity.length() + 130.0 * delta, ROCKET_SPEED)
	else:
		_velocity += Vector3.DOWN * GRAVITY * delta
	var next: Vector3 = global_position + _velocity * delta
	var hit: Dictionary = {}
	if is_instance_valid(blaster) and blaster.is_inside_tree():
		# Снаряд толстый: между ног врага он не пролетит, поэтому враги тут — коробки.
		hit = Team.cast_ray(get_world_3d(), global_position, next, Blaster.HIT_LAYERS, exclude, blaster.team, false)
	if hit:
		_explode(hit.position + hit.normal * 0.08, hit)
	elif _time > LIFE_TIME or next.y < -5.0:
		_explode(next, {})
	else:
		global_position = next
		_turn()


func _turn() -> void:
	if _velocity.length() > 0.1:
		var size: Vector3 = scale
		look_at(global_position + _velocity, Vector3.RIGHT if absf(_velocity.normalized().y) > 0.99 else Vector3.UP)
		scale = size


func _explode(place: Vector3, hit: Dictionary) -> void:
	set_physics_process(false)
	Blast.burst(get_tree().current_scene, place, weapon.blast_radius / 3.2)
	if is_real and is_instance_valid(blaster):
		blaster.burst_at(place, weapon, hit.get("collider"), _from)
	# Дым ещё висит, а снаряда уже нет.
	for part: Node in get_children():
		if part is GPUParticles3D:
			part.emitting = false
		else:
			part.queue_free()
	get_tree().create_timer(1.2, false).timeout.connect(queue_free)


func _dress() -> void:
	if _meshes.is_empty():
		_make_meshes()
	var is_rocket: bool = weapon.shell == Kind.ROCKET
	for item: Array in ([[0, Vector3.ZERO], [1, Vector3(0, 0, 0.55)]] if is_rocket else [[2, Vector3.ZERO]]):
		var mesh := MeshInstance3D.new()
		mesh.mesh = _meshes[item[0]]
		mesh.position = item[1]
		mesh.rotation.x = -PI / 2.0
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mesh)
	if Toaster.is_on:
		return
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.55, 0.2)
	light.light_energy = 3.0 if is_rocket else 1.0
	light.omni_range = 7.0 if is_rocket else 3.0
	add_child(light)
	add_child(_make_smoke(is_rocket))


func _make_smoke(is_rocket: bool) -> GPUParticles3D:
	var smoke := GPUParticles3D.new()
	smoke.amount = 48 if is_rocket else 20
	smoke.lifetime = 0.9 if is_rocket else 0.45
	smoke.position.z = 0.5
	smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	smoke.visibility_aabb = AABB(Vector3.ONE * -40.0, Vector3.ONE * 80.0)
	smoke.interpolate = true
	var move := ParticleProcessMaterial.new()
	move.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	move.emission_sphere_radius = 0.08
	move.spread = 180.0
	move.initial_velocity_max = 0.5
	move.gravity = Vector3(0, 0.4, 0)
	move.angle_max = 360.0
	move.anim_offset_max = 1.0
	move.scale_min = 0.6
	move.scale_max = 1.1
	var growth := CurveTexture.new()
	growth.curve = Curve.new()
	growth.curve.add_point(Vector2(0, 0.35))
	growth.curve.add_point(Vector2(1, 1))
	move.scale_curve = growth
	var fade := GradientTexture1D.new()
	fade.gradient = Gradient.new()
	fade.gradient.offsets = PackedFloat32Array([0.0, 0.1, 1.0])
	fade.gradient.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0.55), Color(1, 1, 1, 0)])
	move.color_ramp = fade
	smoke.process_material = move
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * (1.1 if is_rocket else 0.35)
	quad.material = MobSmoke.create_material(Color(0.55, 0.53, 0.5, 0.6), 0.5)
	smoke.draw_pass_1 = quad
	return smoke


static func _make_meshes() -> void:
	var skin := StandardMaterial3D.new()
	skin.albedo_color = Color(0.62, 0.14, 0.08)
	skin.metallic = 0.4
	skin.roughness = 0.45
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow.albedo_color = Color(5.0, 2.2, 0.6)
	for size: Array in [[0.02, 0.085, 0.7, skin], [0.09, 0.0, 0.8, glow], [0.035, 0.055, 0.2, skin]]:
		var mesh := CylinderMesh.new()
		mesh.top_radius = size[0]
		mesh.bottom_radius = size[1]
		mesh.height = size[2]
		mesh.radial_segments = 12
		mesh.material = size[3]
		_meshes.append(mesh)
