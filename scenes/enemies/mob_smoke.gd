class_name MobSmoke
extends RefCounted
## Дымок из подбитого моба: видно, кого осталось добить.

static var _process: ParticleProcessMaterial
static var _mesh: QuadMesh


static func attach(target: Node3D, height: float, size: float) -> void:
	if Network.mode == Network.Mode.SERVER:
		return
	if _process == null:
		_process = ParticleProcessMaterial.new()
		_process.direction = Vector3.UP
		_process.spread = 18.0
		_process.initial_velocity_min = 0.6
		_process.initial_velocity_max = 1.3
		_process.gravity = Vector3(0, 0.6, 0)
		_process.scale_min = 0.5
		_process.scale_max = 1.0
		_process.angle_min = -180.0
		_process.angle_max = 180.0
		_process.anim_offset_max = 1.0
		var growth := CurveTexture.new()
		growth.curve = Curve.new()
		growth.curve.add_point(Vector2(0, 0.35))
		growth.curve.add_point(Vector2(1, 1))
		_process.scale_curve = growth
		var fade := Gradient.new()
		fade.offsets = PackedFloat32Array([0.0, 0.15, 1.0])
		fade.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0.9), Color(1, 1, 1, 0)])
		var ramp := GradientTexture1D.new()
		ramp.gradient = fade
		_process.color_ramp = ramp
		_mesh = QuadMesh.new()
		_mesh.size = Vector2(1.0, 1.0)
		# Внизу языки огня, выше чёрный дым.
		_mesh.material = create_material(Color(0.06, 0.06, 0.065), 0.8, 4.0, 0.35)
	var smoke := GPUParticles3D.new()
	smoke.name = "Smoke"
	smoke.amount = 10
	smoke.lifetime = 1.4
	smoke.process_material = _process
	smoke.draw_pass_1 = _mesh
	smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	smoke.visibility_range_end = 45.0
	smoke.position.y = height
	smoke.local_coords = false
	smoke.scale = Vector3.ONE * size
	target.add_child(smoke)


## Материал клубов: такой же дым, как у взрывов. fire — яркость огня, burn — сколько он горит.
static func create_material(smoke: Color, density: float, fire: float = 0.0, burn: float = 0.4) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = load("res://scenes/defense/fx_puff.gdshader")
	material.set_shader_parameter("puffs", load("res://assets/textures/fx/puffs.png"))
	material.set_shader_parameter("smoke", smoke)
	material.set_shader_parameter("density", density)
	material.set_shader_parameter("fire", fire)
	material.set_shader_parameter("burn", burn)
	return material


## Мягкое круглое пятно вместо квадрата.
static func create_puff() -> GradientTexture2D:
	var gradient := Gradient.new()
	gradient.set_color(0, Color.WHITE)
	gradient.set_color(1, Color(1, 1, 1, 0))
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(0.5, 0.0)
	texture.width = 64
	texture.height = 64
	return texture
