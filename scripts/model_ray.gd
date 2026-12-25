class_name ModelRay
extends RefCounted
## Попадание точно по видимой модели врага, а не по коробкам вокруг неё.
## Модели уже разрезаны на жёсткие куски (RigidParts), и каждый кусок
## проверяется вместе со своей костью: поднял робот ногу — луч пройдёт под ней.
## Нужно только игроку: у выделенного сервера моделей нет, там остаются коробки.

## Луч чуть толще нитки: тонкую ногу задеть можно, пролететь рядом — тоже.
const THICKNESS: float = 0.05
## Насколько луч толще на каждый метр пути.
const SPREAD: float = 0.0008
## В шар такого радиуса помещается обычный враг. Великаны больше.
const REACH: float = 3.2
const GIANT_REACH: float = 12.0


## Ближайший враг на пути луча. Пустой словарь — мимо.
static func find(tree: SceneTree, from: Vector3, to: Vector3, team: int, exclude: Array[RID]) -> Dictionary:
	var best: Dictionary = {}
	var end: Vector3 = to
	for robot: Robot in tree.get_nodes_in_group("enemies"):
		var hitbox := robot.get_node_or_null("Visual/Hitbox") as CollisionObject3D
		if hitbox == null or not robot.health.is_alive() or Team.is_friend(robot, team) or hitbox.get_rid() in exclude:
			continue
		var center: Vector3 = robot.get_aim_point()
		var near: Vector3 = Geometry3D.get_closest_point_to_segment(center, from, end)
		if near.distance_to(center) > (REACH if robot.is_head_deadly else GIANT_REACH):
			continue
		var hit: Dictionary = hit_robot(robot, from, end)
		if hit:
			end = hit.position
			hit.collider = hitbox
			hit.rid = hitbox.get_rid()
			best = hit
	return best


static func hit_robot(robot: Robot, from: Vector3, to: Vector3) -> Dictionary:
	var parts: Array[MeshInstance3D] = robot.get_solid_parts()
	var way: Vector3 = from.direction_to(to)
	var side: Vector3 = way.cross(Vector3.RIGHT if absf(way.y) > 0.99 else Vector3.UP).normalized()
	var up: Vector3 = side.cross(way)
	var size: float = THICKNESS + SPREAD * from.distance_to(robot.global_position)
	for shift: Vector3 in [Vector3.ZERO, side, -side, up, -up]:
		var hit: Dictionary = _cast(parts, from + shift * size, to + shift * size)
		if hit:
			hit.position -= shift * size
			return hit
	return {}


static func _cast(parts: Array[MeshInstance3D], from: Vector3, to: Vector3) -> Dictionary:
	var result: Dictionary = {}
	var nearest: float = from.distance_to(to)
	for part: MeshInstance3D in parts:
		if not is_instance_valid(part) or not part.is_visible_in_tree():
			continue
		var place: Transform3D = part.global_transform
		var back: Transform3D = place.affine_inverse()
		var start: Vector3 = back * from
		var end: Vector3 = back * to
		if part.mesh.get_aabb().intersects_segment(start, end) == null:
			continue
		# Готовую сетку треугольников Godot запоминает сам.
		var hit: Dictionary = part.mesh.generate_triangle_mesh().intersect_segment(start, end)
		if hit.is_empty():
			continue
		var point: Vector3 = place * (hit.position as Vector3)
		var distance: float = from.distance_to(point)
		if distance < nearest:
			nearest = distance
			var normal: Vector3 = (back.basis.transposed() * (hit.normal as Vector3)).normalized()
			result = {"position": point, "normal": normal if normal.dot(to - from) < 0.0 else -normal}
	return result
