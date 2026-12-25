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
		var fade := Gradient.new()
		fade.set_color(0, Color(0.05, 0.05, 0.06, 0.55))
		fade.set_color(1, Color(0.25, 0.25, 0.28, 0.0))
		var ramp := GradientTexture1D.new()
		ramp.gradient = fade
		_process.color_ramp = ramp
		_mesh = QuadMesh.new()
		_mesh.size = Vector2(0.7, 0.7)
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		material.vertex_color_use_as_albedo = true
		material.albedo_texture = create_puff()
		_mesh.material = material
	var smoke := GPUParticles3D.new()
	smoke.name = "Smoke"
	smoke.amount = 8
	smoke.lifetime = 1.1
	smoke.process_material = _process
	smoke.draw_pass_1 = _mesh
	smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	smoke.visibility_range_end = 45.0
	smoke.position.y = height
	smoke.scale = Vector3.ONE * size
	target.add_child(smoke)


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
