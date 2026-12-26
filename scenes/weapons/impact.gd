class_name Impact
extends Node3D
## Искры, короткая вспышка света и звук в точке попадания.

## Подпалины на стенах: сколько их бывает сразу и сколько секунд они видны.
const MAX_MARKS: int = 60
const MARK_TIME: float = 14.0

static var _marks: Array[MeshInstance3D] = []
static var _mark_mesh: QuadMesh

## Искры ждут следующего попадания, а не создаются заново: так нет рывков.
const MAX_COUNT: int = 24
static var _scene: PackedScene
static var _pool: Array = []

var _tween: Tween

@onready var _sparks: GPUParticles3D = $Sparks
@onready var _puff: GPUParticles3D = $Puff
@onready var _flash: MeshInstance3D = $Flash
@onready var _light: OmniLight3D = $Light
@onready var _sound: AudioStreamPlayer3D = $Sound


## Показывает попадание в точку. normal — куда смотрит поверхность.
static func burst(tree: SceneTree, point: Vector3, normal: Vector3, power: float = 1.0) -> void:
	if not is_visible_here() or tree == null or tree.current_scene == null:
		return
	_pool = _pool.filter(func(old: Variant) -> bool: return is_instance_valid(old) and old.is_inside_tree())
	var impact: Impact = null
	for old: Impact in _pool:
		if old._tween == null or not old._tween.is_running():
			impact = old
			break
	if impact == null and _pool.size() >= MAX_COUNT:
		impact = _pool[0]
	if impact == null:
		if _scene == null:
			_scene = load("res://scenes/weapons/impact.tscn")
		impact = _scene.instantiate()
		tree.current_scene.add_child(impact)
	_pool.erase(impact)
	_pool.append(impact)
	impact.play(point, normal, power)


## power: 1 — обычный выстрел, у тяжёлой пушки искр и света больше.
func play(point: Vector3, normal: Vector3, power: float = 1.0) -> void:
	var up: Vector3 = Vector3.RIGHT if absf(normal.y) > 0.99 else Vector3.UP
	# Чуть отступаем от поверхности, искры летят от неё.
	var origin: Vector3 = point + normal * 0.03
	look_at_from_position(origin, origin + normal, up)
	if not Toaster.is_on:
		_sparks.amount_ratio = clampf(power * 0.5, 0.3, 1.0)
		_sparks.restart()
	_puff.visible = Graphics.values.detail >= 1
	if _puff.visible:
		_puff.restart()
	_sound.play()
	if _tween:
		_tween.kill()
	_flash.show()
	_flash.scale = Vector3.ONE * power
	_flash.set_instance_shader_parameter("fade", 1.0)
	_flash.set_instance_shader_parameter("seed", randf() * TAU)
	_light.visible = not Toaster.is_on
	_tween = create_tween().set_parallel()
	_tween.tween_property(_flash, "instance_shader_parameters/fade", 0.0, 0.09)
	_tween.tween_property(_light, "light_energy", 0.0, 0.15).from(2.0 * power)
	_tween.chain().tween_callback(func() -> void:
		_flash.hide()
		_light.hide())
	# Ждём и искры, и дымок, и звук, иначе они оборвутся.
	_tween.chain().tween_interval(0.7)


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
	mark.set_instance_shader_parameter("fade", 1.0)
	var tween: Tween = mark.create_tween()
	tween.tween_property(mark, "instance_shader_parameters/heat", 0.0, 0.9)
	tween.tween_interval(MARK_TIME)
	tween.tween_property(mark, "instance_shader_parameters/fade", 0.0, 1.5)
	tween.tween_callback(mark.queue_free)
