class_name Debris
extends RigidBody3D
## Обломок: отлетает, катится по земле и исчезает. Только для вида,
## поэтому у каждого игрока обломки свои, а на сервере их нет.

const MAX_COUNT: int = 48
const LIFETIME: float = 5.0

static var _alive: Array = []
static var _plate_material: StandardMaterial3D


## Отрывает готовую модель. push — куда и как быстро летит.
static func throw_model(parent: Node, model: Node3D, place: Transform3D, push: Vector3, size: Vector3) -> void:
	if Network.mode == Network.Mode.SERVER or parent == null:
		model.free()
		return
	_alive = _alive.filter(func(old: Variant) -> bool: return is_instance_valid(old))
	if _alive.size() >= MAX_COUNT:
		_alive.pop_front().queue_free()
	var body := Debris.new()
	body.collision_layer = 0
	body.collision_mask = 1
	body.mass = 5.0
	var box := BoxShape3D.new()
	box.size = size
	var shape := CollisionShape3D.new()
	shape.shape = box
	body.add_child(shape)
	body.add_child(model)
	parent.add_child(body)
	# Физическое тело масштабировать нельзя, поэтому размер отдаём модели.
	model.scale *= place.basis.get_scale()
	body.global_transform = Transform3D(place.basis.orthonormalized(), place.origin)
	body.reset_physics_interpolation()
	body.linear_velocity = push
	body.angular_velocity = Vector3(randf_range(-9, 9), randf_range(-9, 9), randf_range(-9, 9))
	_alive.append(body)
	var tween: Tween = body.create_tween()
	tween.tween_interval(LIFETIME * randf_range(0.7, 1.2))
	tween.tween_property(model, "scale", Vector3.ONE * 0.01, 0.4)
	tween.tween_callback(body.queue_free)


## Куски обшивки: count пластин случайного размера.
static func throw_plates(parent: Node, point: Vector3, count: int, size: float, color: Color, push: Vector3 = Vector3.ZERO) -> void:
	if Network.mode == Network.Mode.SERVER or parent == null:
		return
	if _plate_material == null:
		_plate_material = StandardMaterial3D.new()
		_plate_material.metallic = 0.7
		_plate_material.roughness = 0.45
		_plate_material.vertex_color_use_as_albedo = false
	for i in count:
		var mesh := BoxMesh.new()
		mesh.size = Vector3(randf_range(0.2, 0.45), randf_range(0.04, 0.12), randf_range(0.15, 0.35)) * size
		var model := MeshInstance3D.new()
		model.mesh = mesh
		var material: StandardMaterial3D = _plate_material.duplicate()
		material.albedo_color = color * randf_range(0.6, 1.0)
		model.material_override = material
		var way := Vector3(randf_range(-1, 1), randf_range(0.5, 1.4), randf_range(-1, 1))
		var place := Transform3D(Basis.from_euler(Vector3(randf(), randf(), randf()) * TAU), point + way * Vector3(1, 0, 1) * 0.3 * size)
		throw_model(parent, model, place, way * 3.2 + push, mesh.size)
