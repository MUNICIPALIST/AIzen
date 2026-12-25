class_name BlackHole
extends Node3D
## Чёрная дыра: стягивает мобов в одну точку, а потом схлопывается взрывом.
## Двигает и ранит только сервер, у остальных это картинка.

const TIME: float = 4.0
const RADIUS: float = 11.0
const DAMAGE: int = 30
const SHADER: Shader = preload("res://scenes/player/black_hole.gdshader")

var team: int = Team.BLUE

var _age: float = 0.0
var _ball := MeshInstance3D.new()


func _ready() -> void:
	var sphere := SphereMesh.new()
	sphere.radius = 2.6
	sphere.height = 5.2
	_ball.mesh = sphere
	var material := ShaderMaterial.new()
	material.shader = SHADER
	_ball.material_override = material
	_ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ball)
	var light := OmniLight3D.new()
	light.light_color = Color(0.6, 0.3, 1.0)
	light.light_energy = 4.0
	light.omni_range = 12.0
	add_child(light)


func _physics_process(delta: float) -> void:
	_age += delta
	_ball.scale = Vector3.ONE * smoothstep(0.0, 0.5, _age) * (1.0 - smoothstep(TIME - 0.25, TIME, _age) * 0.9)
	if Network.is_host():
		for robot: Robot in _find_victims(RADIUS):
			robot.pull(global_position + Vector3.DOWN * 1.2)
	if _age >= TIME:
		_collapse()


func _find_victims(radius: float) -> Array:
	return get_tree().get_nodes_in_group("enemies").filter(func(robot: Robot) -> bool:
		return robot.team != team and robot.health.is_alive() and robot.global_position.distance_to(global_position) < radius)


func _collapse() -> void:
	if Network.is_host():
		for robot: Robot in _find_victims(6.0):
			robot.take_damage(DAMAGE)
	if Network.mode != Network.Mode.SERVER:
		Blast.burst(get_parent(), global_position + Vector3.DOWN, 1.9, Blast.Look.VOID)
	queue_free()
