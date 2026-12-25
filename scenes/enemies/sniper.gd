class_name Sniper
extends Monster
## Снайпер: держится далеко и целится в героя красным лучом. Выстрел очень
## сильный, но его видно заранее: спрячься, перекатись или собей прицел.
## После выстрела перебегает на другое место.

## Урон одного выстрела не больше: с полным здоровьем герой его переживёт.
const MAX_POWER: int = 9
## После стольких выстрелов подряд снайпер идёт к базе, а не стоит вдали вечно.
const PATIENCE: int = 3
const MARCH_TIME: float = 14.0
## По постройкам бьёт с такого расстояния обычными зарядами.
const BUILDING_RANGE: float = 17.0
const BUILDING_DAMAGE: int = 3
## Конец ствола относительно винтовки, в размерах модели.
const BARREL := Vector3(0.017, -0.004, -0.46)

@onready var _hero_range: float = attack_range
@onready var _hero_hunt: float = hunt_range
@onready var _rifle: Node3D = _model.find_child("Rifle", true, false)

var _shot: SniperShot
var _aim_time: float = 0.0
var _shots: int = 0
var _march_time: float = 0.0


func _physics_process(delta: float) -> void:
	# Сбили с ног, ослепили или ошеломили — прицел потерян.
	if Network.is_host() and _aim_time > 0.0 and maxf(maxf(_stagger_time, _blind_time), maxf(_knock_time, _pull_time)) > 0.0:
		_aim_time = 0.0
		_attack_timer = 1.5
		_lose_aim.rpc()
	super(delta)


func get_barrel_tip() -> Vector3:
	return _rifle.global_transform * BARREL


func _choose_target() -> void:
	hunt_range = _hero_hunt if _march_time <= 0.0 else AGGRO_RANGE
	super()
	attack_range = _hero_range if _target is Player else BUILDING_RANGE


func _think(delta: float) -> void:
	_march_time -= delta
	if _aim_time <= 0.0:
		super(delta)
		return
	_aim_time -= delta
	_move(Vector3.ZERO, delta)
	if is_instance_valid(_target):
		_turn_to(_target.global_position - global_position, delta)
	if _aim_time <= 0.0:
		_change_place()


func _can_strafe() -> bool:
	return false


func _shoot() -> void:
	if not _target is Player:
		var power: int = damage
		damage = BUILDING_DAMAGE
		super()
		damage = power
		return
	_aim_time = SniperShot.AIM_TIME + 0.35
	_take_aim.rpc(get_tree().current_scene.get_path_to(_target), mini(damage, MAX_POWER))


@rpc("authority", "call_local", "reliable")
func _take_aim(path: NodePath, power: int) -> void:
	var victim: Player = get_tree().current_scene.get_node_or_null(path)
	if victim == null or state == State.DEAD:
		return
	_play_once("Aim")
	_charge_sound.play()
	_shot = SniperShot.new()
	get_parent().add_child(_shot)
	_shot.start(self, victim, power)


@rpc("authority", "call_local", "reliable")
func _lose_aim() -> void:
	if is_instance_valid(_shot):
		_shot.queue_free()
	_play_once("Hit")


## Зовёт сам выстрел, когда луч ушёл.
func kick() -> void:
	_play_once("Attack")


## Перебегает в сторону, чтобы его пришлось искать снова.
func _change_place() -> void:
	_shots += 1
	if _shots >= PATIENCE:
		_shots = 0
		_march_time = MARCH_TIME
		state = State.CHASE
		return
	if _target == null:
		return
	var side: Vector3 = (_target.global_position - global_position).cross(Vector3.UP).normalized()
	var wish: Vector3 = global_position + side * [-1.0, 1.0].pick_random() * randf_range(7.0, 12.0)
	_cover_point = NavigationServer3D.map_get_closest_point(_agent.get_navigation_map(), wish)
	_cover_time = 2.6
	_agent.target_desired_distance = 0.4
	_repath_timer = 0.0
	state = State.COVER
