class_name Hoverbike
extends Rover
## Летающий мотоцикл: самый быстрый на земле, но брони почти нет. Висит над
## дорогой, сильно кренится в поворотах и стреляет вперёд из двух пушек.

## Пушки закреплены: дальше этого угла от носа не наводятся.
const GUN_CONE: float = 0.6

var _flames: Array[JetFlame] = []
var _time: float = 0.0
var _hull: Node3D
## Фигура водителя. На сервере её нет: там смотреть некому.
var _rider: HeroRider
var _is_ridden: bool = false


func _find_parts() -> void:
	_hull = $Model.find_child("HullJoint")
	_muzzle = $Model.find_child("Muzzle")
	_barrels = _muzzle
	for jet: String in ["JetL", "JetR"]:
		var flame: JetFlame = JetFlame.create(0.085, 0.95, Color(0.2, 0.55, 1.0))
		$Model.find_child(jet).add_child(flame)
		_flames.append(flame)


func _turn_gun(wish: Vector2, _delta: float) -> Vector2:
	return Vector2(_yaw + clampf(angle_difference(_yaw, wish.x), -GUN_CONE, GUN_CONE), clampf(wish.y, -0.5, 0.6))


func _animate(delta: float, moving: float) -> void:
	_time += delta
	_steer = lerpf(_steer, 0.0, 1.0 - exp(-6.0 * delta))
	_dust.emitting = driver != 0 and absf(moving) > 5.0 and _hero.global_position.y < 6.0
	var power: float = 0.0 if driver == 0 else 0.35 + clampf(moving / boost_speed, 0.0, 1.0) + (0.6 if is_boosting else 0.0)
	for flame: JetFlame in _flames:
		flame.set_power(power)
	_update_rider(delta)
	# Пустой мотоцикл лежит на земле, а с водителем висит и чуть покачивается.
	var height: float = -0.4 if driver == 0 else sin(_time * 2.6) * 0.05
	_hull.position.y = lerpf(_hull.position.y, height, 1.0 - exp(-5.0 * delta))
	_hull.rotation.z = lerpf(_hull.rotation.z, -_steer * clampf(moving / 14.0, -1.0, 1.0) * 0.5, 1.0 - exp(-7.0 * delta))


## Кто сел, того и видно: в своей броне и с ником над головой.
func _update_rider(delta: float) -> void:
	var is_ridden: bool = driver != 0 and is_instance_valid(_hero)
	if _rider == null:
		if not is_ridden or Network.mode == Network.Mode.SERVER:
			return
		_rider = HeroRider.create(_hull)
	if is_ridden != _is_ridden:
		_is_ridden = is_ridden
		_rider.show_rider(is_ridden)
		if is_ridden:
			_rider.dress(_hero.get_gear_levels())
	_rider.tuck = lerpf(_rider.tuck, float(is_boosting), 1.0 - exp(-6.0 * delta))
	_rider.steer = _steer
