class_name Jammer
extends Monster
## Глушилка: каждые несколько секунд раскручивает антенну и выпускает
## импульс, от которого башни рядом отключаются. Сама почти не дерётся.

const RANGE: float = 15.0
const STUN: float = 5.5
const INTERVAL: float = 11.0
const CHARGE: float = 1.6

var _wait: float = randf_range(3.0, 5.0)
var _loading: float = 0.0


func _think(delta: float) -> void:
	if _loading > 0.0:
		_move(Vector3.ZERO, delta)
		_loading -= delta
		if _loading <= 0.0:
			_burst.rpc(global_position + Vector3.UP * aim_height * 1.3)
		return
	_wait -= delta
	if _wait <= 0.0:
		if _has_turret_near():
			_wait = INTERVAL / Difficulty.get_value("rate")
			_loading = CHARGE
			_charge_up.rpc()
		else:
			_wait = 1.0
	super(delta)


func _has_turret_near() -> bool:
	return get_tree().get_nodes_in_group("turrets").any(func(turret: Turret) -> bool: return turret.team != team and turret.health.is_alive() and turret.global_position.distance_to(global_position) < RANGE - 2.0)


@rpc("authority", "call_local", "reliable")
func _charge_up() -> void:
	_play_once("Attack")
	_charge_sound.play()


@rpc("authority", "call_local", "reliable")
func _burst(point: Vector3) -> void:
	EmpWave.start(get_parent(), point, RANGE, STUN, team)
