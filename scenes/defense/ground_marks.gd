class_name GroundMarks
extends Node3D
## Следы на снегу: отпечатки ног и воронки от взрывов. Всех следов ограниченное
## число: новый занимает место самого старого, поэтому скорость не падает.

const STEPS: int = 260
const CRATERS: int = 20
const CRATER_TIME: float = 45.0
const CRATER: Shader = preload("res://scenes/defense/crater.gdshader")

static var _instance: GroundMarks

var _steps: MultiMesh
var _next: int = 0
var _craters: Array = []


static func _find(tree: SceneTree) -> GroundMarks:
	if not Network.is_defense or Network.mode == Network.Mode.SERVER or Toaster.is_on or tree.current_scene == null:
		return null
	if not is_instance_valid(_instance):
		_instance = GroundMarks.new()
		tree.current_scene.add_child(_instance)
	return _instance


## Отпечаток ступни: место, куда смотрит нога, и размер.
static func add_step(node: Node3D, point: Vector3, yaw: float, size: float = 1.0) -> void:
	var marks: GroundMarks = _find(node.get_tree())
	if marks == null:
		return
	var hit: Dictionary = marks._find_ground(point + Vector3.UP * 0.4, 0.8)
	if hit:
		var basis: Basis = marks._lie_on(hit.normal) * Basis(Vector3.UP, yaw)
		marks._steps.set_instance_transform(marks._next, Transform3D(basis.scaled_local(Vector3(size, 1.0, size)), hit.position + hit.normal * 0.015))
		marks._next = (marks._next + 1) % STEPS


static func add_crater(node: Node3D, point: Vector3, size: float) -> void:
	var marks: GroundMarks = _find(node.get_tree())
	if marks:
		marks._add_crater(point, size)


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var quad := PlaneMesh.new()
	quad.size = Vector2(0.17, 0.34)
	var material := StandardMaterial3D.new()
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = Color(0.1, 0.13, 0.2, 0.5)
	material.albedo_texture = MobSmoke.create_puff()
	material.roughness = 1.0
	quad.material = material
	_steps = MultiMesh.new()
	_steps.transform_format = MultiMesh.TRANSFORM_3D
	_steps.mesh = quad
	_steps.instance_count = STEPS
	for i in STEPS:
		_steps.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.001), Vector3.DOWN * 50.0))
	var node := MultiMeshInstance3D.new()
	node.multimesh = _steps
	node.custom_aabb = AABB(Vector3(-125, -5, -125), Vector3(250, 20, 250))
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)


func _add_crater(point: Vector3, size: float) -> void:
	var hit: Dictionary = _find_ground(point + Vector3.UP * 0.8, 2.2)
	if hit.is_empty() or hit.normal.y < 0.7:
		return
	_craters = _craters.filter(func(old: Variant) -> bool: return is_instance_valid(old))
	if _craters.size() >= CRATERS:
		_craters.pop_front().queue_free()
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * 3.4 * size
	var material := ShaderMaterial.new()
	material.shader = CRATER
	material.set_shader_parameter("seed", randf() * 50.0)
	var mark := MeshInstance3D.new()
	mark.mesh = plane
	mark.material_override = material
	mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mark)
	mark.global_transform = Transform3D(_lie_on(hit.normal), hit.position + hit.normal * (0.02 + _craters.size() * 0.0006))
	_craters.append(mark)
	var tween: Tween = mark.create_tween()
	tween.tween_method(func(value: float) -> void: material.set_shader_parameter("heat", value), 1.0, 0.0, 2.5)
	tween.tween_interval(CRATER_TIME)
	tween.tween_method(func(value: float) -> void: material.set_shader_parameter("fade", value), 1.0, 0.0, 4.0)
	tween.tween_callback(mark.queue_free)


func _find_ground(from: Vector3, depth: float) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * depth, 1)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	return hit if hit and hit.normal.y > 0.5 else {}


## Поворот, при котором плоский след лежит на склоне.
func _lie_on(normal: Vector3) -> Basis:
	return Basis(Quaternion(Vector3.UP, normal))
