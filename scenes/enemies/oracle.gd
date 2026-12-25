class_name Oracle
extends Monster
## Оракул: парит над боем и колдует. Его шары сами летят за героем — их можно
## сбить выстрелом или увести в стену. Мобов рядом он прикрывает щитом:
## пока оракул жив, они получают вдвое меньше урона.

const ORBS: int = 3
const CAST_TIME: float = 0.55
const WARD_RANGE: float = 11.0
const WARD_COUNT: int = 5
const WARD_STEP: float = 0.4
const WARD_COLOR := Color(0.2, 0.75, 1.0)

var _ward_step: float = 0.0
var _orbs_sent: int = 0
var _links: Array[MeshInstance3D] = []


func _physics_process(delta: float) -> void:
	super(delta)
	if state == State.DEAD:
		return
	_ward_step -= delta
	if Network.is_host() and _ward_step <= 0.0:
		_ward_step = WARD_STEP
		for other: Robot in _find_friends():
			other.ward(WARD_STEP * 2.0)
	if Network.mode != Network.Mode.SERVER:
		_show_links()


## Ближайшие свои. Титана и других оракулов не прикрывает.
func _find_friends() -> Array[Robot]:
	var friends: Array[Robot] = []
	for other: Robot in get_tree().get_nodes_in_group("enemies"):
		if other.team != team or other is Oracle or other is Boss or not other.health.is_alive():
			continue
		if other.global_position.distance_to(global_position) < WARD_RANGE:
			friends.append(other)
			if friends.size() >= WARD_COUNT:
				break
	return friends


## Светящиеся нити к тем, кого он прикрывает: сразу видно, кого сбивать первым.
func _show_links() -> void:
	var friends: Array[Robot] = _find_friends()
	while _links.size() < friends.size():
		var tube := CylinderMesh.new()
		tube.top_radius = 0.035
		tube.bottom_radius = 0.035
		tube.height = 1.0
		tube.radial_segments = 6
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.albedo_color = Color(WARD_COLOR * 1.6, 0.65)
		tube.material = material
		var link := MeshInstance3D.new()
		link.mesh = tube
		link.top_level = true
		link.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		link.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(link)
		_links.append(link)
	for i in _links.size():
		_links[i].visible = i < friends.size() and not friends[i].is_cloaked
		if _links[i].visible:
			var from: Vector3 = get_aim_point()
			var end: Vector3 = friends[i].get_aim_point()
			_links[i].global_position = from.lerp(end, 0.5)
			_links[i].global_basis = Basis(Quaternion(Vector3.UP, from.direction_to(end))) * Basis.from_scale(Vector3(1.0, maxf(from.distance_to(end), 0.1), 1.0))


func _shoot() -> void:
	if not is_instance_valid(_target) or _target is Robot:
		super()
		return
	_orbs_sent += ORBS
	_cast_orbs.rpc(get_tree().current_scene.get_path_to(_target), _orbs_sent, damage)


@rpc("authority", "call_local", "reliable")
func _cast_orbs(path: NodePath, number: int, power: int) -> void:
	_play_once("Attack")
	_charge_sound.play()
	await get_tree().create_timer(CAST_TIME, false).timeout
	var victim: Node3D = get_tree().current_scene.get_node_or_null(path)
	if victim == null or state == State.DEAD:
		return
	$ShotSound.play()
	for i in ORBS:
		var orb := OracleOrb.new()
		# Имя у всех одинаковое: по нему сообщаем, что шар сбит.
		orb.name = "Orb_%s_%d" % [name, number - i]
		get_parent().add_child(orb)
		orb.launch(self, victim, i - (ORBS - 1) * 0.5, power)
