class_name JetFlame
extends Node3D
## Пламя двигателя: мягкая струя и сияние у сопла. Смотрит вдоль плюс Z.
## Одно и то же у ховербайка, самолёта и джетпака. Длину меняет set_power.

const SHADER: Shader = preload("res://scripts/jet_flame.gdshader")

static var _spot: GradientTexture2D

var _glow: MeshInstance3D
var _width: float = 0.1


static func create(width: float, length: float, color: Color) -> JetFlame:
	var flame := JetFlame.new()
	flame._width = width
	# Две струи: широкая цветная и узкая раскалённая внутри.
	flame._add_stream(width, length, color, 1.6)
	flame._add_stream(width * 0.55, length * 0.55, color.lerp(Color.WHITE, 0.6), 2.6)
	flame._add_glow(width, color)
	return flame


## 0 — двигатель молчит, 1 — обычная струя, больше — форсаж.
func set_power(power: float) -> void:
	visible = power > 0.02
	if visible:
		scale = Vector3(1.0, 1.0, power * randf_range(0.88, 1.1))
		_glow.transparency = clampf(1.0 - power * randf_range(0.7, 0.85), 0.0, 0.9)


func _add_stream(width: float, length: float, color: Color, power: float) -> void:
	var tube := CylinderMesh.new()
	tube.bottom_radius = width
	tube.top_radius = width * 0.3
	tube.height = length
	tube.radial_segments = 20
	tube.rings = 8
	tube.cap_top = false
	tube.cap_bottom = false
	var look := ShaderMaterial.new()
	look.shader = SHADER
	look.set_shader_parameter("tint", color)
	look.set_shader_parameter("power", power)
	look.set_shader_parameter("half_length", length * 0.5)
	tube.material = look
	var mesh := MeshInstance3D.new()
	mesh.mesh = tube
	mesh.rotation.x = PI / 2.0
	mesh.position.z = length * 0.5
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mesh)


## Сияние всегда повёрнуто к камере: прямо сзади струю не видно, а его видно.
func _add_glow(width: float, color: Color) -> void:
	if _spot == null:
		_spot = GradientTexture2D.new()
		_spot.gradient = Gradient.new()
		_spot.gradient.offsets = PackedFloat32Array([0.0, 0.25, 1.0])
		_spot.gradient.colors = PackedColorArray([Color.WHITE, Color(0.45, 0.45, 0.45), Color.BLACK])
		_spot.fill = GradientTexture2D.FILL_RADIAL
		_spot.fill_from = Vector2(0.5, 0.5)
		_spot.fill_to = Vector2(1.0, 0.5)
		_spot.width = 64
		_spot.height = 64
	var look := StandardMaterial3D.new()
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	look.disable_fog = true
	look.albedo_texture = _spot
	look.albedo_color = Color(color.lerp(Color.WHITE, 0.35) * 1.5, 1.0)
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * width * 4.2
	quad.material = look
	_glow = MeshInstance3D.new()
	_glow.mesh = quad
	_glow.position.z = width * 0.5
	_glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_glow)
