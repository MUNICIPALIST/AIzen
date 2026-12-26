class_name BaseFlags
extends Node3D
## Четыре знамени вокруг базы: чёрная ткань, знак игры и полоса цвета команды.
## Только вид: столкновений нет. База растёт — знамёна отходят дальше от стен.

const CLOTH: Shader = preload("res://scenes/defense/flag.gdshader")
const EMBLEM: Texture2D = preload("res://assets/brand/emblem.png")
const COUNT: int = 4
const POLE: float = 6.4
const SIZE := Vector2(1.5, 3.7)
## На сколько знамя дальше самой широкой стены базы.
const AWAY: float = 1.5

var team: int = Team.BLUE

var _masts: Array[Node3D] = []


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color(0.09, 0.095, 0.105)
	metal.metallic = 0.8
	metal.roughness = 0.42
	var cloth := ShaderMaterial.new()
	cloth.shader = CLOTH
	cloth.set_shader_parameter("emblem", EMBLEM)
	cloth.set_shader_parameter("team_color", Team.COLORS[team])
	cloth.set_shader_parameter("size", SIZE)
	# «Тостер» иначе закрасил бы знак одним цветом.
	cloth.set_meta(Toaster.KEEP, true)
	var sheet := PlaneMesh.new()
	sheet.orientation = PlaneMesh.FACE_Z
	sheet.size = SIZE
	sheet.subdivide_width = 5
	sheet.subdivide_depth = 12
	sheet.material = cloth
	for i in COUNT:
		var mast := Node3D.new()
		mast.rotation.y = PI / 4.0 + TAU * i / COUNT
		add_child(mast)
		_masts.append(mast)
		_add(mast, _tube(0.055, 0.075, POLE, metal), Vector3.UP * POLE * 0.5)
		_add(mast, _tube(0.24, 0.32, 0.22, metal), Vector3.UP * 0.11)
		# Остриё наверху — как у шпиля на знаке.
		_add(mast, _tube(0.0, 0.1, 0.55, metal), Vector3.UP * (POLE + 0.27))
		var bar := BoxMesh.new()
		bar.size = Vector3(SIZE.x + 0.24, 0.07, 0.07)
		bar.material = metal
		_add(mast, bar, Vector3(0.0, POLE - 0.35, 0.12))
		var flag: MeshInstance3D = _add(mast, sheet, Vector3(0.0, POLE - 0.37 - SIZE.y * 0.5, 0.14))
		# Ткань отходит от своего места, а рамка для отсечения об этом не знает.
		flag.extra_cull_margin = 0.6


## Ставит знамёна у стен базы. radius — ширина базы, size — её размер.
func fit(radius: float, size: float, is_smooth: bool) -> void:
	for mast: Node3D in _masts:
		mast.scale = Vector3.ONE * size
		var place: Vector3 = mast.basis.orthonormalized().z * (radius + AWAY) * size
		if is_smooth:
			create_tween().tween_property(mast, "position", place, 1.4).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		else:
			mast.position = place


func _tube(top: float, bottom: float, height: float, material: Material) -> CylinderMesh:
	var tube := CylinderMesh.new()
	tube.top_radius = top
	tube.bottom_radius = bottom
	tube.height = height
	tube.radial_segments = 10
	tube.rings = 0
	tube.material = material
	return tube


func _add(mast: Node3D, mesh: Mesh, place: Vector3) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.position = place
	part.visibility_range_end = 170.0
	mast.add_child(part)
	return part
