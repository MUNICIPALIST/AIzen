class_name Ravager
extends Monster
## Берсерк: громила с двумя молотами. Приседает, прыгает на героя и бьёт о
## землю: от удара расходится волна, её надо перепрыгнуть. После удара реактор
## перегрет, и несколько секунд берсерк уязвим весь.
## Когда здоровья остаётся меньше половины, впадает в ярость.

enum Phase { NONE, WINDUP, LEAP, SLAM, ROAR }

const WINDUP_TIME: float = 0.75
const FLIGHT_TIME: float = 0.95
const SLAM_TIME: float = 2.6
const ROAR_TIME: float = 1.5
const LEAP_WAIT: float = 6.5
const LEAP_MIN: float = 6.0
const SLAM_RADIUS: float = 3.6
const WAVE_REACH: float = 13.0
const RAGE_SHARE: float = 0.45
const RAGE_SPEED: float = 1.35
const RAGE_COLOR := Color(1.0, 0.16, 0.02)

@export var jump_range: float = 22.0
@export var slam_damage: int = 5

var phase: Phase = Phase.NONE
var is_raging: bool = false
var _phase_time: float = 0.0
var _jump_wait: float = 2.0
var _landing: Vector3


func get_status() -> Phase:
	return phase


## Перегретый реактор открыт: больно в любое место.
func get_zone(from: Vector3, direction: Vector3, point: Vector3) -> Blaster.Zone:
	return Blaster.Zone.WEAK_SPOT if phase == Phase.SLAM else super(from, direction, point)


func _think(delta: float) -> void:
	_jump_wait -= delta
	_phase_time -= delta
	match phase:
		Phase.WINDUP:
			_move(Vector3.ZERO, delta)
			if is_instance_valid(_target):
				_turn_to(_target.global_position - global_position, delta)
			if _phase_time <= 0.0:
				_jump()
		Phase.LEAP:
			# В воздухе не сворачивает: место удара видно заранее.
			if _phase_time < FLIGHT_TIME - 0.25 and is_on_floor() or _phase_time < -1.0:
				velocity = Vector3.ZERO
				_set_phase.rpc(Phase.SLAM, global_position, _get_power())
		Phase.SLAM, Phase.ROAR:
			_move(Vector3.ZERO, delta)
			if _phase_time <= 0.0:
				_set_phase.rpc(Phase.NONE, global_position, 0)
		_:
			if not is_raging and health.current < health.maximum * RAGE_SHARE:
				walk_speed *= RAGE_SPEED
				attack_interval /= RAGE_SPEED
				_set_phase.rpc(Phase.ROAR, global_position, 0)
				return
			super(delta)
			if _jump_wait <= 0.0 and _can_jump():
				_set_phase.rpc(Phase.WINDUP, global_position, 0)


func _get_power() -> int:
	return maxi(roundi(slam_damage * Difficulty.get_value("damage")), 1)


func _can_jump() -> bool:
	if not is_instance_valid(_target) or not _target is Player or state not in [State.CHASE, State.ATTACK] or not is_on_floor():
		return false
	var offset: Vector3 = _target.global_position - global_position
	var distance: float = (offset * Vector3(1, 0, 1)).length()
	return absf(offset.y) < 4.0 and distance > LEAP_MIN and distance < jump_range and _can_see_player()


func _jump() -> void:
	_landing = global_position
	if is_instance_valid(_target):
		# Чуть впереди бегущего героя, но только на проходимую землю.
		var wish: Vector3 = _target.global_position + _target.velocity * Vector3(1, 0, 1) * 0.35
		var ground: Vector3 = NavigationServer3D.map_get_closest_point(_agent.get_navigation_map(), wish)
		if ground.distance_to(wish) < 2.5:
			_landing = ground
	var way: Vector3 = _landing - global_position
	velocity = way * Vector3(1, 0, 1) / FLIGHT_TIME + Vector3.UP * (way.y / FLIGHT_TIME + get_gravity().length() * FLIGHT_TIME * 0.5)
	_set_phase.rpc(Phase.LEAP, _landing, 0)


@rpc("authority", "call_local", "reliable")
func _set_phase(value: int, point: Vector3, power: int) -> void:
	if state == State.DEAD:
		return
	phase = value as Phase
	# В полёте он перелетает через мобов и героев.
	collision_mask = 33 if phase == Phase.LEAP else 43
	match phase:
		Phase.WINDUP:
			_phase_time = WINDUP_TIME
			_play_once("Windup")
			_charge_sound.play()
		Phase.LEAP:
			_phase_time = FLIGHT_TIME
			_player.play("Leap", 0.08)
			DangerZone.show_at(get_parent(), point, SLAM_RADIUS, FLIGHT_TIME)
		Phase.SLAM:
			_phase_time = SLAM_TIME
			_jump_wait = SLAM_TIME + LEAP_WAIT / Difficulty.get_value("rate") * (0.6 if is_raging else 1.0)
			_play_once("Slam")
			$ShotSound.play()
			_slam(point, power)
		Phase.ROAR:
			_phase_time = ROAR_TIME
			is_raging = true
			walk_clip = "Run"
			walk_clip_speed = 5.2
			_play_once("Look")
			_charge_sound.play()
			Team.add_glow_ring(self, RAGE_COLOR, 1.5)
		_:
			_player.play("Idle", 0.2)


## Удар о землю. Попал ли он в героя, решает компьютер самого героя.
func _slam(point: Vector3, power: int) -> void:
	if Network.is_host():
		Cover.hurt_all(get_tree(), point, SLAM_RADIUS, 1000)
		for tower: Structure in get_tree().get_nodes_in_group("turrets"):
			if tower.team != team and tower.health.is_alive() and tower.global_position.distance_to(point) < SLAM_RADIUS + tower.radius:
				tower.take_robot_damage(power * 3)
	ShockWave.start(get_parent(), point, WAVE_REACH, maxi(power / 2, 1), team, get_title())
	if Network.mode == Network.Mode.SERVER:
		return
	Debris.throw_plates(get_parent(), point, 7, 1.2, Color(0.45, 0.43, 0.4), Vector3.UP * 5.0)
	GroundMarks.add_step(self, point, _visual.global_rotation.y, 7.0)
	var hero: Player = Player.find_local(get_tree())
	if hero == null or hero.team == team or not hero.health.is_alive() or hero.moves.is_dodging():
		return
	var offset: Vector3 = hero.global_position - point
	if absf(offset.y) > 2.0 or Vector2(offset.x, offset.z).length() > SLAM_RADIUS or EnergyDome.is_covered(get_tree(), point + Vector3.UP * 3.0, hero.get_aim_point(), team):
		return
	hero.feel_threat(point)
	hero.take_damage(power, Player.Source.MELEE, get_title())
	hero.launch((offset * Vector3(1, 0, 1)).normalized() * 8.0 + Vector3.UP * 7.5)


func _animate(is_warning: bool) -> void:
	if phase == Phase.LEAP and _player.current_animation == "Leap":
		return
	super(is_warning)
