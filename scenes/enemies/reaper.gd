class_name Reaper
extends Monster
## Жнец: парит над землёй, хватает героя лучом, тянет к себе и пьёт здоровье.
## Захват рвётся о любую стену, от переката и от хороших попаданий в ядро.
## Попал ли луч и вырвался ли герой, решает компьютер самого героя.

enum Phase { NONE, AIM, GRAB, STUN }

const AIM_TIME: float = 0.8
const GRAB_TIME: float = 3.2
const STUN_TIME: float = 1.8
const GRAB_WAIT: float = 6.0
const PULL_SPEED: float = 5.5
const DRAIN_STEP: float = 0.6
const REACH: float = 24.0
## Сколько здоровья надо снять во время захвата, чтобы он сорвался.
const BREAK_SHARE: float = 0.14
const COLOR := Color(1.0, 0.08, 0.35, 0.85)
const CORE := Vector3(0.0, 2.7, -0.24)
const SLASH_REACH: float = 3.3
const SLASH_DELAY: float = 0.32

var phase: Phase = Phase.NONE
var _phase_time: float = 0.0
var _grab_wait: float = 2.0
var _victim: Player
var _grab_health: int = 0
var _drain: float = 0.0
var _beam: EnergyBeam
var _slash_time: float = 0.0
var _slash_power: int = 1


func _ready() -> void:
	super()
	if Network.mode != Network.Mode.SERVER:
		_beam = EnergyBeam.create(self, COLOR, 0.07)


func get_status() -> Phase:
	return phase


func _physics_process(delta: float) -> void:
	super(delta)
	if state == State.DEAD:
		return
	if _slash_time > 0.0:
		_slash_time -= delta
		if _slash_time <= 0.0:
			_cut_hero()
	if phase == Phase.GRAB and is_instance_valid(_victim) and _victim.is_local and Network.mode != Network.Mode.SERVER:
		_hold_hero(delta)
	if _beam:
		_show_beam()


func _get_core() -> Vector3:
	return _visual.global_transform * CORE


func _show_beam() -> void:
	if phase not in [Phase.AIM, Phase.GRAB] or not is_instance_valid(_victim):
		_beam.hide()
		return
	_beam.stretch(_get_core(), _victim.get_aim_point(), 0.25 if phase == Phase.AIM else 1.3)


## Наш герой в захвате: тянем его и проверяем, не вырвался ли он.
func _hold_hero(delta: float) -> void:
	var core: Vector3 = _get_core()
	var chest: Vector3 = _victim.get_aim_point()
	var way: Vector3 = core - chest
	if _is_torn(core, chest):
		phase = Phase.NONE
		if Network.is_host():
			_set_phase.rpc(Phase.NONE, NodePath())
		else:
			_request_release.rpc_id(1)
		return
	if way.length() > 2.6:
		_victim.tug = way.normalized() * Vector3(1, 0.3, 1) * PULL_SPEED
	_drain -= delta
	if _drain <= 0.0:
		_drain = DRAIN_STEP
		_victim.feel_threat(global_position)
		_victim.take_damage(maxi(roundi(Difficulty.get_value("damage")), 1), Player.Source.OTHER, get_title())


func _is_torn(core: Vector3, chest: Vector3) -> bool:
	if not _victim.health.is_alive() or _victim.moves.is_dodging() or _victim.is_inside or _victim.vehicle != null or core.distance_to(chest) > REACH + 3.0:
		return true
	if EnergyDome.is_covered(get_tree(), core, chest, team):
		return true
	return not get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(core, chest, 1)).is_empty()


@rpc("any_peer", "call_remote", "reliable")
func _request_release() -> void:
	if Network.is_host() and phase == Phase.GRAB and is_instance_valid(_victim) and _victim.peer_id == multiplayer.get_remote_sender_id():
		_set_phase.rpc(Phase.NONE, NodePath())


func _think(delta: float) -> void:
	_grab_wait -= delta
	_phase_time -= delta
	match phase:
		Phase.AIM, Phase.GRAB:
			_move(Vector3.ZERO, delta)
			if not is_instance_valid(_victim) or not _victim.health.is_alive():
				_set_phase.rpc(Phase.NONE, NodePath())
				return
			_turn_to(_victim.global_position - global_position, delta)
			if phase == Phase.AIM and _phase_time <= 0.0:
				var is_seen: bool = not _is_torn(_get_core(), _victim.get_aim_point())
				_set_phase.rpc(Phase.GRAB if is_seen else Phase.NONE, get_tree().current_scene.get_path_to(_victim))
			elif phase == Phase.GRAB:
				if health.current <= _grab_health - ceili(health.maximum * BREAK_SHARE):
					_set_phase.rpc(Phase.STUN, NodePath())
				elif _phase_time <= 0.0 or _victim.global_position.distance_to(global_position) < 2.9:
					# Подтянул — бьёт когтями.
					_set_phase.rpc(Phase.NONE, NodePath())
					_attack_timer = attack_interval
					_slash.rpc(damage)
		Phase.STUN:
			_move(Vector3.ZERO, delta)
			if _phase_time <= 0.0:
				_set_phase.rpc(Phase.NONE, NodePath())
		_:
			super(delta)
			if _grab_wait <= 0.0 and _can_grab():
				_set_phase.rpc(Phase.AIM, get_tree().current_scene.get_path_to(_target))


func _can_grab() -> bool:
	if not is_instance_valid(_target) or not _target is Player or state not in [State.CHASE, State.ATTACK]:
		return false
	var distance: float = _get_distance_to_target()
	return distance > 4.0 and distance < REACH and _can_see_player()


@rpc("authority", "call_local", "reliable")
func _set_phase(value: int, path: NodePath) -> void:
	if state == State.DEAD:
		return
	phase = value as Phase
	_victim = get_tree().current_scene.get_node_or_null(path) as Player if not path.is_empty() else null
	match phase:
		Phase.AIM:
			_phase_time = AIM_TIME
			_player.play("Grab", 0.2)
			_charge_sound.play()
		Phase.GRAB:
			_phase_time = GRAB_TIME
			_grab_health = health.current
			_drain = 0.0
			_player.play("Grab", 0.1)
		Phase.STUN:
			_phase_time = STUN_TIME
			_grab_wait = STUN_TIME + GRAB_WAIT / Difficulty.get_value("rate")
			_play_once("Stun")
		_:
			_grab_wait = maxf(_grab_wait, GRAB_WAIT / Difficulty.get_value("rate"))
			_player.play("Idle", 0.2)


func _shoot() -> void:
	if _target is Player:
		_slash.rpc(damage)
	else:
		super()


@rpc("authority", "call_local", "reliable")
func _slash(power: int) -> void:
	if state == State.DEAD:
		return
	_slash_power = power
	_slash_time = SLASH_DELAY
	_play_once("Attack")


func _cut_hero() -> void:
	$ShotSound.play()
	var hero: Player = Player.find_local(get_tree())
	if hero == null or hero.team == team or not hero.health.is_alive():
		return
	var flat: Vector3 = (hero.global_position - global_position) * Vector3(1, 0, 1)
	if flat.length() > SLASH_REACH or absf(hero.global_position.y - global_position.y) > 2.0:
		return
	hero.feel_threat(global_position)
	hero.take_damage(_slash_power, Player.Source.MELEE, get_title())


func _animate(is_warning: bool) -> void:
	if phase in [Phase.AIM, Phase.GRAB]:
		return
	super(is_warning)


func _show_death() -> void:
	if _beam:
		_beam.hide()
	super()
