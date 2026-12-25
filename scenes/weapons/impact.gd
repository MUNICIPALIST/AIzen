class_name Impact
extends Node3D
## Искры, короткая вспышка света и звук в точке попадания.

## Подпалины на стенах: сколько их бывает сразу и сколько секунд они видны.
const MAX_MARKS: int = 60
const MARK_TIME: float = 14.0

static var _marks: Array[MeshInstance3D] = []
static var _mark_mesh: QuadMesh

@onready var _sparks: GPUParticles3D = $Sparks
@onready var _light: OmniLight3D = $Light
@onready var _sound: AudioStreamPlayer3D = $Sound


func play(point: Vector3, normal: Vector3) -> void:
	var up: Vector3 = Vector3.RIGHT if absf(normal.y) > 0.99 else Vector3.UP
	# Чуть отступаем от поверхности, искры летят от неё.
	var origin: Vector3 = point + normal * 0.03
	look_at_from_position(origin, origin + normal, up)
	_sparks.restart()
	_sound.play()

	var tween: Tween = create_tween()
	tween.tween_property(_light, "light_energy", 0.0, 0.15)
	# Ждём и искры, и звук, иначе он оборвётся.
	tween.tween_interval(maxf(_sparks.lifetime, 0.6))
	tween.tween_callback(queue_free)


## Серверу без картинки украшения не нужны.
static func is_visible_here() -> bool:
	return Network.mode != Network.Mode.SERVER


## Оставляет на стене тёмное пятно с раскалённой серединой. Середина остывает.
static func leave_mark(parent: Node, point: Vector3, normal: Vector3, size: float) -> void:
	if parent == null:
		return
	_marks = _marks.filter(func(old: Variant) -> bool: return is_instance_valid(old))
	if _marks.size() >= MAX_MARKS:
		_marks.pop_front().queue_free()
	if _mark_mesh == null:
		_mark_mesh = QuadMesh.new()
		_mark_mesh.size = Vector2(0.2, 0.2)
		_mark_mesh.material = ShaderMaterial.new()
		_mark_mesh.material.shader = preload("res://scenes/weapons/scorch.gdshader")
	var mark := MeshInstance3D.new()
	mark.mesh = _mark_mesh
	mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mark.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	parent.add_child(mark)
	_marks.append(mark)
	mark.look_at_from_position(point + normal * 0.012, point - normal, Vector3.RIGHT if absf(normal.y) > 0.99 else Vector3.UP)
	mark.rotate_object_local(Vector3.FORWARD, randf() * TAU)
	mark.scale = Vector3.ONE * clampf(size, 0.7, 2.2) * randf_range(0.8, 1.2)
	mark.set_instance_shader_parameter("heat", 1.0)
	var tween: Tween = mark.create_tween()
	tween.tween_property(mark, "instance_shader_parameters/heat", 0.0, 0.9)
	tween.tween_interval(MARK_TIME)
	tween.tween_property(mark, "instance_shader_parameters/fade", 0.0, 1.5)
	tween.tween_callback(mark.queue_free)
