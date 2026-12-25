class_name TankTracks
extends Node3D
## Гусеницы и катки танка. В модели лежит один каток и одно звено, остальные
## рисует видеокарта разом. Нужны и нашему танку, и вражескому.

## Половина расстояния между гусеницами.
const TRACK: float = 1.36
## Расстояние между звеньями гусеницы.
const LINK: float = 0.19
const ROAD_WHEEL: float = 0.4
const LIFT: float = 0.44
## Катки одной стороны: где стоит (вперёд, вверх) и радиус.
const PULLEYS: Array[Vector3] = [
	Vector3(-2.65, 0.74, 0.34), Vector3(-1.8, LIFT, ROAD_WHEEL), Vector3(-0.92, LIFT, ROAD_WHEEL), Vector3(-0.04, LIFT, ROAD_WHEEL),
	Vector3(0.84, LIFT, ROAD_WHEEL), Vector3(1.72, LIFT, ROAD_WHEEL), Vector3(2.62, 0.74, 0.36),
]

## Замкнутая дорожка гусеницы: точки в плоскости (вперёд, вверх).
var _path := PackedVector2Array()
var _length: float = 0.0
var _links: MultiMesh
var _wheel_mesh: MultiMesh
var _rolled := Vector2.ZERO
var _model: Node3D


static func build(model: Node3D) -> TankTracks:
	var tracks := TankTracks.new()
	model.add_child(tracks)
	tracks._model = model
	tracks._make_path()
	tracks._links = tracks._take_part("LinkJoint", int(tracks._length / LINK) * 2)
	tracks._wheel_mesh = tracks._take_part("WheelJoint", PULLEYS.size() * 2)
	tracks._place_tracks()
	return tracks


## Сколько метров проехали и насколько повернулись.
func roll(way: float, turned: float) -> void:
	if absf(way) > 0.0005 or absf(turned) > 0.0005:
		_rolled -= Vector2(way - turned * TRACK, way + turned * TRACK)
		_place_tracks()


## В модели лежит один каток и одно звено. Остальные рисует видеокарта разом.
func _take_part(joint_name: String, count: int) -> MultiMesh:
	var joint: Node3D = _model.find_child(joint_name)
	var source: MeshInstance3D = joint.get_child(0)
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = source.mesh
	many.instance_count = count
	var drawn := MultiMeshInstance3D.new()
	drawn.multimesh = many
	add_child(drawn)
	joint.hide()
	return many


## Гусеница натянута вокруг катков, как резинка вокруг монет.
func _make_path() -> void:
	var points := PackedVector2Array()
	for pulley: Vector3 in PULLEYS:
		for i in 24:
			points.append(Vector2(pulley.x, pulley.y) + Vector2.from_angle(TAU * i / 24.0) * (pulley.z + 0.03))
	_path = Geometry2D.convex_hull(points)
	for i in _path.size() - 1:
		_length += _path[i].distance_to(_path[i + 1])


func _place_tracks() -> void:
	var half: int = _links.instance_count / 2
	var step: float = _length / half
	for side in 2:
		var x: float = TRACK if side else -TRACK
		var rolled: float = _rolled[side]
		var part: int = 0
		var passed: float = 0.0
		var span: float = _path[0].distance_to(_path[1])
		for i in half:
			var along: float = i * step + fposmod(rolled, step)
			while along > passed + span and part < _path.size() - 2:
				passed += span
				part += 1
				span = _path[part].distance_to(_path[part + 1])
			var way: Vector2 = (_path[part + 1] - _path[part]).normalized()
			var spot: Vector2 = _path[part] + way * (along - passed)
			# Шип звена смотрит внутрь, к каткам.
			var inside := Vector3(0.0, way.x, -way.y)
			var back := Vector3(0.0, way.y, way.x)
			if inside.dot(Vector3(0.0, 0.6 - spot.y, -spot.x)) < 0.0:
				inside = -inside
			_links.set_instance_transform(half * side + i, Transform3D(Basis(inside.cross(back), inside, back), Vector3(x, spot.y, spot.x)))
		for i in PULLEYS.size():
			var pulley: Vector3 = PULLEYS[i]
			var turned := Basis(Vector3.RIGHT, rolled / pulley.z) * Basis(Vector3.UP, 0.0 if side else PI)
			_wheel_mesh.set_instance_transform(PULLEYS.size() * side + i, Transform3D(turned.scaled(Vector3.ONE * pulley.z / ROAD_WHEEL), Vector3(x, pulley.y, pulley.x)))
