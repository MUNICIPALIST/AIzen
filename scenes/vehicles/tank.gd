class_name Tank
extends Rover
## Тяжёлый танк. Едет медленно, зато крутится на месте, давит врагов, ломает
## стены и стреляет из пушки. Башня поворачивается не сразу: куда смотрит ствол,
## показывает круг на экране.

## Быстрее этого башня не поворачивается, радиан в секунду.
const TURRET_TURN: float = 2.2
const MIN_PITCH: float = -0.16
const MAX_PITCH: float = 0.7
var _tracks: TankTracks
var _last_yaw: float = 0.0
var _kick: float = 0.0


func _find_parts() -> void:
	_gun = $Model.find_child("Yaw")
	_barrels = _gun.get_node("Pitch")
	_muzzle = _barrels.get_node("Muzzle")
	_tracks = TankTracks.build($Model)


## Танк крутится и на месте.
func _get_steering(speed: float) -> float:
	return -1.0 if speed < -1.0 else 1.0


func _turn_gun(wish: Vector2, delta: float) -> Vector2:
	return Vector2(rotate_toward(_aim.x, wish.x, TURRET_TURN * delta), move_toward(_aim.y, clampf(wish.y, MIN_PITCH, MAX_PITCH), delta))


func get_mark() -> Vector3:
	if not _has_hero():
		return Vector3.INF
	var from: Vector3 = _get_pivot(_hero)
	var to: Vector3 = from + _get_aim_way() * 200.0
	var hit: Dictionary = Team.cast_ray(get_world_3d(), from, to, HIT_LAYERS, [_hero.get_rid()], _hero.team)
	return hit.position if hit else to


func _get_heavy_shot(_index: int) -> Array[Vector3]:
	var from: Vector3 = _get_pivot(_hero)
	var way: Vector3 = _get_aim_way()
	# Ствол длинный: у самой стены снаряд рождается ближе, чтобы не пролететь сквозь неё.
	var hit: Dictionary = Team.cast_ray(get_world_3d(), from, from + way * 5.0, HIT_LAYERS, [_hero.get_rid()], _hero.team)
	return [from + way * maxf((from.distance_to(hit.position) if hit else 5.0) - 0.4, 0.0), way]


func _show_launch(index: int) -> void:
	super(index)
	_kick = 1.0
	Blast.burst(get_parent(), _muzzle.global_position, 0.45)


func _animate(delta: float, moving: float) -> void:
	var turned: float = angle_difference(_last_yaw, _yaw)
	_last_yaw = _yaw
	_tracks.roll(moving * delta, turned)
	_steer = lerpf(_steer, 0.0, 1.0 - exp(-6.0 * delta))
	_dust.emitting = driver != 0 and absf(moving) > 3.0 and _hero.global_position.y < 6.0
	_kick = move_toward(_kick, 0.0, delta * 1.8)
	_gun.rotation.y = lerp_angle(_gun.rotation.y, (_aim.x - _yaw) if driver != 0 else 0.0, 1.0 - exp(-22.0 * delta))
	_barrels.rotation.x = lerp_angle(_barrels.rotation.x, _aim.y if driver != 0 else 0.0, 1.0 - exp(-22.0 * delta))
	_barrels.position.z = -1.3 + _kick * _kick * 0.5
