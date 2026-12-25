class_name SiegeGun
extends Monster
## Осадная пушка: останавливается далеко и навесом бьёт по башням и базе.
## Достаёт дальше почти всех башен, поэтому к ней надо идти самому.

const SHELL_TIME_LONG: float = 2.6
const BLAST_RADIUS: float = 3.4
## Насколько боль от снаряда постройкам больше, чем герою.
const HERO_POWER: int = 4

## Столько секунд стреляет с одного места, потом подъезжает ближе. Иначе волна
## не кончится: башни до пушки не достают, а базу успевают чинить.
const STAY_TIME: float = 25.0
const STEP: float = 6.0
const CLOSEST: float = 13.0

var _stay_time: float = 0.0

@onready var _turret: Node3D = _model.find_child("Turret", true, false)


func _think(delta: float) -> void:
	super(delta)
	if state != State.ATTACK or _target != goal:
		return
	_stay_time += delta
	if _stay_time > STAY_TIME and attack_range > CLOSEST:
		_stay_time = 0.0
		# Запас в 2 метра держит её на старом месте, поэтому едет сразу.
		attack_range = maxf(minf(attack_range, _get_distance_to_target()) - STEP, CLOSEST)
		state = State.CHASE


## Стреляет навесом: стены не мешают.
func _can_see_player() -> bool:
	return true


func _find_structure() -> Structure:
	var best: Structure = goal if goal and goal.health.is_alive() else null
	var best_distance: float = attack_range
	for turret: Turret in get_tree().get_nodes_in_group("turrets"):
		var distance: float = global_position.distance_to(turret.global_position)
		if turret.team != team and turret.health.is_alive() and distance < best_distance:
			best = turret
			best_distance = distance
	return best


func _shoot() -> void:
	if not is_instance_valid(_target):
		return
	var point: Vector3 = _target.global_position + Vector3(randf_range(-1.5, 1.5), 0.0, randf_range(-1.5, 1.5))
	_launch_siege.rpc(point, damage)


@rpc("authority", "call_local", "reliable")
func _launch_siege(point: Vector3, power: int) -> void:
	_play_once("Attack")
	$ShotSound.play()
	Blast.burst(get_parent(), _muzzle.global_position, 0.6)
	var shell: MortarShell = MortarShell.create()
	shell.is_real = Network.is_host()
	shell.team = team
	shell.hero_damage = power
	shell.shooter_title = get_title()
	shell.radius = BLAST_RADIUS
	shell.flight_time = SHELL_TIME_LONG
	shell.arc_height = 16.0
	shell.scale = Vector3.ONE * 1.6
	get_parent().add_child(shell)
	shell.launch(_muzzle.global_position, point, 0)
	DangerZone.show_at(get_parent(), point, BLAST_RADIUS, SHELL_TIME_LONG)
