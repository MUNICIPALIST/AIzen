class_name OracleOrb
extends StaticBody3D
## Шар оракула: сам поворачивает за целью, но не резко. Любой выстрел его сбивает.
## Попал ли в героя, решает его собственный компьютер.

const SPEED: float = 8.5
## На сколько радиан в секунду умеет повернуть.
const TURN: float = 1.7
const LIFE_TIME: float = 7.0
const HIT_RADIUS: float = 1.0
const COLOR := Color(0.1, 0.8, 1.0)

var _oracle_team: int
var _title: String
var _target: Node3D
var _way: Vector3
var _power: int
var _time: float = 0.0
var _is_popped: bool = false
var _look: MeshInstance3D


func launch(oracle: Robot, target: Node3D, side: float, power: int) -> void:
	_oracle_team = oracle.team
	_title = oracle.get_title()
	_target = target
	_power = power
	# Слой 3 замечают пушки героев и башен. Сам шар ни с кем не сталкивается.
	collision_layer = 4
	collision_mask = 0
	var shape := CollisionShape3D.new()
	var ball := SphereShape3D.new()
	ball.radius = 0.5
	shape.shape = ball
	add_child(shape)
	var from: Vector3 = oracle.get_aim_point()
	var straight: Vector3 = from.direction_to(target.get_aim_point())
	# Сначала расходятся веером, потом сходятся на цели.
	_way = straight.rotated(Vector3.UP, side * 0.9) + Vector3.UP * (0.5 - absf(side) * 0.3)
	_way = _way.normalized()
	global_position = from + _way * 1.2
	reset_physics_interpolation()
	if Network.mode != Network.Mode.SERVER:
		_create_look()


func _create_look() -> void:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color(COLOR * 2.2, 1.0)
	var mesh := SphereMesh.new()
	mesh.radius = 0.2
	mesh.height = 0.4
	mesh.material = material
	_look = MeshInstance3D.new()
	_look.mesh = mesh
	_look.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_look)
	var shell := MeshInstance3D.new()
	var skin := StandardMaterial3D.new()
	skin.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	skin.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	skin.albedo_color = Color(COLOR, 0.3)
	var big := SphereMesh.new()
	big.radius = 0.42
	big.height = 0.84
	big.material = skin
	shell.mesh = big
	shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_look.add_child(shell)
	var light := OmniLight3D.new()
	light.light_color = COLOR
	light.omni_range = 4.0
	light.light_energy = 1.5
	add_child(light)


func _physics_process(delta: float) -> void:
	_time += delta
	if _time > LIFE_TIME:
		pop()
		return
	if _look:
		_look.scale = Vector3.ONE * (1.0 + 0.15 * sin(_time * 18.0))
	if is_instance_valid(_target) and not (_target is Player and _target.is_hidden):
		var wish: Vector3 = global_position.direction_to(_target.get_aim_point())
		var angle: float = _way.angle_to(wish)
		if angle > 0.001:
			_way = _way.slerp(wish, minf(TURN * delta / angle, 1.0)).normalized()
	var next: Vector3 = global_position + _way * SPEED * delta
	var hero: Player = Player.find_local(get_tree())
	if hero and hero.team != _oracle_team and hero.health.is_alive() and hero.get_aim_point().distance_to(next) < HIT_RADIUS and not hero.moves.is_dodging() and not EnergyDome.is_covered(get_tree(), global_position, hero.get_aim_point(), _oracle_team):
		hero.feel_threat(global_position)
		hero.take_damage(_power, Player.Source.SHOT, _title)
		take_damage(1)
		return
	var hit: Dictionary = Team.cast_ray(get_world_3d(), global_position, next, 1, [], _oracle_team)
	if hit:
		global_position = hit.position
		if hit.collider is EnergyDome:
			hit.collider.show_hit(hit.position)
		if Network.is_host():
			if hit.collider is EnergyDome:
				hit.collider.absorb(_power)
			elif hit.collider is Cover:
				hit.collider.take_damage(_power * 3)
			elif hit.collider is Structure:
				hit.collider.take_robot_damage(_power)
		pop()
		return
	global_position = next


## Сбили: говорим всем. У каждого компьютера свой шар с тем же именем.
func take_damage(_amount: int) -> void:
	if _is_popped:
		return
	pop()
	if Network.is_online():
		get_tree().call_group("wave_manager", "tell_orb_popped", name)


func pop() -> void:
	if _is_popped:
		return
	_is_popped = true
	set_physics_process(false)
	collision_layer = 0
	if Network.mode != Network.Mode.SERVER:
		Blast.burst(get_parent(), global_position, 0.5, Blast.Look.VOID)
	queue_free()
