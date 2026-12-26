class_name GunHandling
extends Node
## Как пушка ведёт себя в руках: заряды и перезарядка, отдача, разброс,
## скорость прицеливания и дыхание. Попадания считает Blaster,
## а камеру поворачивает Player: он спрашивает здесь, на сколько.

## Через столько секунд без стрельбы прицел начинает возвращаться.
const RECOVER_DELAY: float = 0.12
## Чем дальше оптика, тем заметнее дрожит рука. С этой кратности.
const SWAY_ZOOM: float = 4.0
const BREATH_TIME: float = 4.0
## Магазин уже вставлен после этой доли перезарядки. Дальше только затвор:
## если сменить оружие в этот миг, заряды останутся.
const INSERT_PART: float = 0.62
## Зарядов ещё не ноль — затвор взводить не нужно, и перезарядка короче.
const TACTICAL_FACTOR: float = 0.82
## С какой доли магазина слышно, что он кончается.
const LOW_PART: float = 0.3

## 0 — от бедра, 1 — прицел поднят.
var aim: float = 0.0
## Сколько секунд осталось до конца перезарядки. Ноль — не перезаряжаемся.
var reload_left: float = 0.0
## Резкий толчок картинки от выстрела, затухает сам.
var punch: float = 0.0
## Наклон картинки вбок от выстрела, в градусах.
var roll: float = 0.0
## Прокачка: во сколько раз слабее отдача, быстрее перезарядка, больше магазин.
var recoil_factor: float = 1.0
var reload_factor: float = 1.0
var magazine_factor: float = 1.0
## Сколько ещё можно не дышать, от 0 до 1.
var breath: float = 1.0

var _weapon: WeaponData
## Сколько длится нынешняя перезарядка и вставлен ли уже магазин.
var _reload_time: float = 1.0
var _is_inserted: bool = false
var _ammo: Dictionary[String, int] = {}
var _bloom: float = 0.0
var _shots: int = 0
var _since_shot: float = 10.0
## Отдача, которую ещё предстоит показать, и та, что уже накопилась.
var _push: Vector2 = Vector2.ZERO
var _climb: Vector2 = Vector2.ZERO
var _sway_time: float = 0.0
var _speed: float = 0.0
var _is_flying: bool = false
var _is_low: bool = false
var _is_prone: bool = false
var _is_holding_breath: bool = false


func set_weapon(weapon: WeaponData) -> void:
	_weapon = weapon
	reload_left = 0.0
	aim = 0.0
	_ammo[weapon.title] = mini(get_ammo(), get_magazine())


## Полный магазин у всего оружия: герой вернулся в бой.
func refill() -> void:
	_ammo.clear()
	reload_left = 0.0
	_push = Vector2.ZERO
	_climb = Vector2.ZERO


func get_ammo() -> int:
	return _ammo.get(_weapon.title, get_magazine())


func get_magazine() -> int:
	return roundi(_weapon.magazine * magazine_factor)


## Магазин почти пуст.
func is_low() -> bool:
	return get_magazine() > 3 and get_ammo() <= get_magazine() * LOW_PART


func is_reloading() -> bool:
	return reload_left > 0.0


func can_fire() -> bool:
	return not is_reloading() and get_ammo() > 0


func reload() -> void:
	if is_reloading() or get_ammo() >= get_magazine():
		return
	_reload_time = _weapon.reload_time * reload_factor * (TACTICAL_FACTOR if get_ammo() > 0 else 1.0)
	reload_left = _reload_time
	_is_inserted = false
	$ReloadOut.play()


## Вызывается 60 раз в секунду.
func update(delta: float, wants_aim: bool, speed: float, is_flying: bool, is_low: bool, holds_breath: bool, is_prone: bool = false) -> void:
	_speed = speed
	_is_flying = is_flying
	_is_low = is_low
	_is_prone = is_prone
	_since_shot += delta
	aim = move_toward(aim, float(wants_aim and not is_reloading()), delta / _weapon.aim_time)
	# Пока стреляем очередью, разброс только растёт.
	if _since_shot > minf(_weapon.fire_interval * 1.3, 0.25):
		_bloom = move_toward(_bloom, 0.0, _weapon.max_bloom * 3.0 * delta)
	if _since_shot > 0.35:
		_shots = 0
	_is_holding_breath = holds_breath and breath > 0.0 and has_sway()
	breath = clampf(breath + (-delta / BREATH_TIME if _is_holding_breath else delta / BREATH_TIME * 0.7), 0.0, 1.0)
	if is_reloading():
		reload_left -= delta
		if not _is_inserted and get_reload_part() >= INSERT_PART:
			_is_inserted = true
			_ammo[_weapon.title] = get_magazine()
			$ReloadIn.play()
		if reload_left <= 0.0:
			$Bolt.play()


## Возвращает заряды в магазин, но не больше, чем в него влезает.
func give(count: int) -> void:
	if _weapon and not is_reloading():
		_ammo[_weapon.title] = mini(get_ammo() + count, get_magazine())


## Выстрел: тратим заряд, подбрасываем прицел, расширяем разброс.
func fire() -> void:
	_ammo[_weapon.title] = get_ammo() - 1
	_since_shot = 0.0
	# Рисунок отдачи у каждой пушки свой и всегда один и тот же: его видно
	# на верстаке. Случайна только крошечная добавка.
	var recoil: Vector2 = _weapon.get_recoil(_shots) * recoil_factor
	var up: float = recoil.y * randf_range(0.96, 1.04)
	var side: float = recoil.x + _weapon.kick_side * randf_range(-0.08, 0.08)
	var control: float = _get_support(0.55, 0.75) * lerpf(1.0, 0.85, aim)
	# Через оптику тот же угол выглядит во столько же раз больше.
	control /= sqrt(maxf(_weapon.zoom, 1.0))
	_push += Vector2(deg_to_rad(side), deg_to_rad(up)) * control
	_bloom = minf(_bloom + _weapon.bloom, _weapon.max_bloom)
	_shots += 1
	roll = clampf(roll + (side * 0.6 + randf_range(-0.12, 0.12) * _weapon.kick) * control, -2.5, 2.5)
	punch = minf(punch + 0.4 + _weapon.kick * 0.2, 1.5)
	$Punch.volume_db = -13.0 + minf(_weapon.kick, 4.0) * 1.5
	$Punch.play()
	if get_ammo() <= 0:
		$Empty.play()
	elif is_low():
		# Чем меньше осталось, тем выше щелчок: слышно, не глядя на цифры.
		$Low.pitch_scale = lerpf(1.5, 0.9, get_ammo() / (get_magazine() * LOW_PART))
		$Low.play()


## На сколько повернуть камеру в этом кадре: x — вбок, y — вверх.
func take_turn(delta: float) -> Vector2:
	punch *= exp(-14.0 * delta)
	roll *= exp(-11.0 * delta)
	var step: Vector2 = _push * (1.0 - exp(-42.0 * delta))
	_push -= step
	_climb += step
	if _since_shot > RECOVER_DELAY:
		var back: Vector2 = _climb * (1.0 - exp(-7.0 * delta))
		_climb -= back
		step -= back
	return step


## Игрок сам опустил прицел мышью: назад возвращать уже меньше.
func compensate(pitch: float) -> void:
	if pitch < 0.0:
		_climb.y = maxf(_climb.y + pitch, 0.0)


## Разброс прямо сейчас, в градусах. Его же показывает прицел на экране.
func get_spread() -> float:
	var move: float = clampf(_speed / 5.0, 0.0, 1.7) * _weapon.move_spread
	if _is_flying:
		move += 2.5
	var hip: float = _weapon.spread + move + _bloom
	var aimed: float = _weapon.aim_spread + move * 0.35 + _bloom * 0.4
	return lerpf(hip, aimed, aim) * _get_support(0.4, 0.6)


func has_sway() -> bool:
	return _weapon.zoom >= SWAY_ZOOM and aim > 0.6


## Дрожание сильной оптики, в радианах.
func get_sway(delta: float) -> Vector2:
	if not has_sway():
		return Vector2.ZERO
	_sway_time += delta
	var size: float = 0.0045 * (0.12 if _is_holding_breath else 1.0) * (0.3 if _is_prone else 0.5 if _is_low else 1.0) * _weapon.sway_factor
	return Vector2(sin(_sway_time * 0.9) + 0.4 * sin(_sway_time * 2.3), sin(_sway_time * 1.8) * 0.7 + 0.3 * sin(_sway_time * 3.1)) * size


## Доля пройденной перезарядки, от 0 до 1.
func get_reload_part() -> float:
	return 1.0 - reload_left / _reload_time if is_reloading() else 0.0


## Упор: лёжа и вприсядку пушку держать легче, а с сошками — ещё легче.
func _get_support(lying: float, crouching: float) -> float:
	if _is_prone:
		return lying * _weapon.low_factor
	return crouching * _weapon.low_factor if _is_low else 1.0
