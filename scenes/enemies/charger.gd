class_name Charger
extends Monster
## Таран: целится, роет землю и несётся напролом. Сбивает героя с ног и крошит
## укрытия. Врезался в стену — оглушён, и тогда уязвим весь.
## Сзади у него реактор: туда больнее всего в любое время.

enum Phase { NONE, WINDUP, RUSH, STUN }

const WINDUP_TIME: float = 1.0
## Последние доли секунды направление уже не меняется.
const LOCK_TIME: float = 0.3
const RUSH_SPEED: float = 17.0
const RUSH_TIME: float = 1.7
const STUN_TIME: float = 2.7
const RUSH_WAIT: float = 5.0
const HIT_RADIUS: float = 2.0
## Дальше от проходимой земли таран не выбегает.
const LEASH: float = 1.6

@export var rush_range: float = 24.0
@export var rush_damage: int = 5

var phase: Phase = Phase.NONE
var _phase_time: float = 0.0
var _way: Vector3 = Vector3.FORWARD
var _rush_wait: float = 1.5
var _has_hit: bool = false
var _lane: MeshInstance3D
@onready var _walk_rate: float = walk_clip_speed


func _physics_process(delta: float) -> void:
	super(delta)
	if state == State.DEAD:
		return
	if phase == Phase.RUSH and not _has_hit:
		_ram_hero()
	if is_instance_valid(_lane):
		_lane.global_position = global_position + _way * RUSH_SPEED * RUSH_TIME * 0.5 + Vector3.UP * 0.12
		if not _way.is_zero_approx():
			_lane.rotation.y = atan2(_way.x, _way.z)


func get_status() -> Phase:
	return phase


func get_zone(from: Vector3, direction: Vector3, point: Vector3) -> Blaster.Zone:
	return Blaster.Zone.WEAK_SPOT if phase == Phase.STUN else super(from, direction, point)


func _think(delta: float) -> void:
	_rush_wait -= delta
	_phase_time -= delta
	match phase:
		Phase.WINDUP:
			_move(Vector3.ZERO, delta)
			if is_instance_valid(_target) and _phase_time > LOCK_TIME:
				_way = _get_way()
			_turn_to(_way, delta)
			if _phase_time <= 0.0:
				_set_phase.rpc(Phase.RUSH, _way)
		Phase.RUSH:
			_rush()
		Phase.STUN:
			_move(Vector3.ZERO, delta)
			if _phase_time <= 0.0:
				_set_phase.rpc(Phase.NONE, _way)
		_:
			super(delta)
			if _rush_wait <= 0.0 and _can_rush():
				_set_phase.rpc(Phase.WINDUP, _get_way())


func _get_way() -> Vector3:
	return ((_target.global_position - global_position) * Vector3(1, 0, 1)).normalized()


func _can_rush() -> bool:
	if _target == null or state not in [State.CHASE, State.ATTACK] or not is_on_floor():
		return false
	var offset: Vector3 = _target.global_position - global_position
	var distance: float = _get_distance_to_target()
	return absf(offset.y) < 1.8 and distance > 5.0 and distance < rush_range and _can_see_player()


## Бежит прямо. Во что-то твёрдое — авария.
func _rush() -> void:
	velocity.x = _way.x * RUSH_SPEED * _speed_factor
	velocity.z = _way.z * RUSH_SPEED * _speed_factor
	_visual.rotation.y = atan2(-_way.x, -_way.z)
	for i in get_slide_collision_count():
		var hit: KinematicCollision3D = get_slide_collision(i)
		if hit.get_normal().dot(_way) > -0.5 or hit.get_collider() is CharacterBody3D:
			continue
		if hit.get_collider() is Structure:
			hit.get_collider().take_robot_damage(damage * 3)
		Cover.hurt_all(get_tree(), global_position + _way * 1.5, 1.8, 1000)
		_set_phase.rpc(Phase.STUN, _way)
		return
	var ground: Vector3 = NavigationServer3D.map_get_closest_point(_agent.get_navigation_map(), global_position + _way * 0.5)
	var away: float = Vector2(ground.x - global_position.x, ground.z - global_position.z).length()
	if _phase_time <= 0.0 or away > LEASH:
		_set_phase.rpc(Phase.NONE, _way)


@rpc("authority", "call_local", "reliable")
func _set_phase(value: int, way: Vector3) -> void:
	if state == State.DEAD:
		return
	phase = value as Phase
	_way = way
	# На бегу мобы и герои не останавливают тарана.
	collision_mask = 33 if phase == Phase.RUSH else 43
	walk_clip = "Run" if phase == Phase.RUSH else "Walk"
	walk_clip_speed = RUSH_SPEED * 0.8 if phase == Phase.RUSH else _walk_rate
	match phase:
		Phase.WINDUP:
			_phase_time = WINDUP_TIME
			_play_once("Windup")
			_charge_sound.play()
			_show_lane()
		Phase.RUSH:
			_phase_time = RUSH_TIME
			_has_hit = false
			_player.play("Run", 0.1)
			$ShotSound.play()
		Phase.STUN:
			_phase_time = STUN_TIME
			_rush_wait = STUN_TIME + RUSH_WAIT / Difficulty.get_value("rate")
			_play_once("Look")
			_show_crash()
		_:
			_rush_wait = RUSH_WAIT / Difficulty.get_value("rate")
			_player.play("Idle", 0.2)
	if phase != Phase.WINDUP and is_instance_valid(_lane):
		_lane.queue_free()


## Красная дорожка: по ней он сейчас пробежит.
func _show_lane() -> void:
	if Network.mode == Network.Mode.SERVER:
		return
	if is_instance_valid(_lane):
		_lane.queue_free()
	var plane := PlaneMesh.new()
	plane.size = Vector2(HIT_RADIUS * 1.5, RUSH_SPEED * RUSH_TIME)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = Color(1.0, 0.08, 0.02, 0.0)
	plane.material = material
	_lane = MeshInstance3D.new()
	_lane.mesh = plane
	_lane.top_level = true
	_lane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_lane.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_lane)
	_lane.create_tween().tween_property(material, "albedo_color:a", 0.55, WINDUP_TIME)


func _show_crash() -> void:
	var point: Vector3 = global_position + _way * 1.6 + Vector3.UP * 0.9
	Debris.throw_plates(get_parent(), point, 8, 1.4, Color(0.6, 0.6, 0.65), Vector3.UP * 4.0)
	if Network.mode != Network.Mode.SERVER:
		Blast.burst(get_parent(), point, 0.8)
		CameraShake.add(get_viewport().get_camera_3d(), point, 0.8)


## Каждый компьютер проверяет только своего героя: увернулся — значит, увернулся.
func _ram_hero() -> void:
	var hero: Player = Player.find_local(get_tree())
	if hero == null or hero.team == team or not hero.health.is_alive():
		return
	var offset: Vector3 = hero.global_position - global_position
	if absf(offset.y) > 1.7 or Vector2(offset.x, offset.z).length() > HIT_RADIUS or hero.moves.is_dodging():
		return
	_has_hit = true
	hero.feel_threat(global_position)
	hero.take_damage(maxi(roundi(rush_damage * Difficulty.get_value("damage")), 1), Player.Source.MELEE, get_title())
	hero.launch(_way * 12.0 + Vector3.UP * 7.0)
	CameraShake.add(get_viewport().get_camera_3d(), hero.global_position, 1.0)
