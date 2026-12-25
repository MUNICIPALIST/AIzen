class_name WarTank
extends WarMachine
## Вражеский танк: толстая броня спереди, слабое место — двигатель сзади.
## Стреляет разрывным снарядом, красный круг показывает, куда он упадёт.

const SHELL_SPEED: float = 26.0
const SHELL_BLAST: float = 3.2

var _tracks: TankTracks


func _add_parts(shown: Node3D) -> void:
	_tracks = TankTracks.build(shown)
	for drawn: MultiMeshInstance3D in _tracks.get_children():
		drawn.material_override = _paint(drawn.multimesh.mesh.surface_get_material(0))


func _move_parts(delta: float, speed: float, turned: float) -> void:
	_tracks.roll(speed * delta / _model.scale.x, turned)


func _shoot() -> void:
	if not is_instance_valid(_target):
		return
	var time: float = maxf(global_position.distance_to(_target.global_position) / SHELL_SPEED, 0.55)
	var point: Vector3 = _target.get_aim_point()
	if _target is Player:
		point += _target.velocity * Vector3(1, 0, 1) * time * randf_range(0.3, 0.9)
		if _target.is_on_floor():
			point.y = _target.global_position.y + 0.1
	_launch_shell.rpc(point, time, damage)


@rpc("authority", "call_local", "reliable")
func _launch_shell(point: Vector3, time: float, power: int) -> void:
	$ShotSound.play()
	_feel.kick(0.3)
	Blast.burst(get_parent(), _get_tip(), 0.4)
	var shell: MortarShell = MortarShell.create()
	shell.is_real = Network.is_host()
	shell.team = team
	shell.hero_damage = power
	shell.shooter_title = get_title()
	shell.radius = SHELL_BLAST
	shell.flight_time = time
	shell.arc_height = 0.6
	get_parent().add_child(shell)
	shell.launch(_get_tip(), point, 0)
	DangerZone.show_at(get_parent(), point, SHELL_BLAST, time)
