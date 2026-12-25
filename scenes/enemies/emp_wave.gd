class_name EmpWave
extends MeshInstance3D
## Электрический импульс: шар расходится от моба и отключает башни.
## Героя не ранит, но гасит его джетпак.

const SPEED: float = 26.0
const SOUND: AudioStream = preload("res://assets/audio/emp_burst.wav")

var _radius: float = 0.5
var _range: float


static func start(parent: Node, point: Vector3, distance: float, stun: float, team: int) -> void:
	for turret: Node in parent.get_tree().get_nodes_in_group("turrets") + parent.get_tree().get_nodes_in_group("fixed_turrets"):
		if turret is Turret and turret.team != team and turret.global_position.distance_to(point) < distance:
			turret.stun(stun)
	if Network.mode == Network.Mode.SERVER:
		return
	var hero: Player = Player.find_local(parent.get_tree())
	if hero and hero.team != team and hero.global_position.distance_to(point) < distance:
		hero.jet.stop()
	var wave := EmpWave.new()
	wave._range = distance
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = 48
	ball.rings = 16
	wave.mesh = ball
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.albedo_color = Color(0.25, 0.5, 1.0, 0.35)
	material.rim_enabled = true
	wave.material_override = material
	wave.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(wave)
	wave.global_position = point
	wave.scale = Vector3.ONE * 0.5
	wave.reset_physics_interpolation()
	Blast.burst(parent, point, 0.8, Blast.Look.PLASMA)
	var sound := AudioStreamPlayer3D.new()
	sound.stream = SOUND
	sound.bus = &"SFX"
	sound.unit_size = 14.0
	sound.max_distance = 90.0
	wave.add_child(sound)
	sound.play()


func _process(delta: float) -> void:
	_radius += SPEED * delta
	scale = Vector3.ONE * minf(_radius, _range)
	material_override.albedo_color.a = 0.35 * (1.0 - smoothstep(_range * 0.5, _range * 1.3, _radius))
	if _radius > _range * 1.6:
		queue_free()
