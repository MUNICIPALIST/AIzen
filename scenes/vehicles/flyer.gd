class_name Flyer
extends Rover
## Летающая машина. Вертолёт висит на месте и летит в любую сторону.
## Штурмовик (is_jet) летит туда, куда смотрит нос: W — газ, S — тормоз, а на
## нулевом газе тоже зависает. Нос у обоих поворачивается вслед за взглядом.
## Выйти можно и в небе: пустая машина сама вернётся на площадку.

const FLY_HOME_TIME: float = 4.5
## Ниже этого на скорости машина сама тянет вверх.
const SAFE_HEIGHT: float = 4.0

@export var is_jet: bool = false
## Подъём и спуск, метров в секунду, и потолок.
@export var lift_speed: float = 10.0
@export var ceiling: float = 46.0
@export var strafe_speed: float = 15.0
## Как быстро нос поворачивается за взглядом, радиан в секунду.
@export var turn_rate: float = 2.0
## Насколько пушка отклоняется от носа.
@export var gun_cone: float = 1.2

var _throttle: float = 0.0
var _nose: float = 0.0
var _rotor: Node3D
var _tail_rotor: Node3D
var _disc: MeshInstance3D
var _gear: Node3D
var _pods: Array[Node3D] = []
var _bombs: Array[Node3D] = []
var _flames: Array[Node3D] = []
var _rotor_speed: float = 0.0
var _tilt := Vector2.ZERO
var _last_yaw: float = 0.0
var _yaw_speed: float = 0.0
var _height: float = 0.0
var _homing: Tween
var _aimed_time: float = 0.0
var _mark: Vector3 = Vector3.INF


func _find_parts() -> void:
	var model: Node3D = $Model
	_muzzle = model.find_child("Muzzle")
	_barrels = _muzzle
	if is_jet:
		_gear = model.find_child("GearJoint")
		_bombs = [model.find_child("BombL"), model.find_child("BombR")]
		for jet: String in ["JetL", "JetR"]:
			_flames.append(_make_flame(model.find_child(jet), 0.42, 3.2, Color(0.3, 0.6, 1.8)))
		return
	_gun = model.find_child("Yaw")
	_barrels = _gun.get_node("Pitch")
	_rotor = model.find_child("RotorJoint")
	_tail_rotor = model.find_child("TailRotorJoint")
	_pods = [model.find_child("PodL"), model.find_child("PodR")]
	_disc = MeshInstance3D.new()
	var round := CylinderMesh.new()
	round.top_radius = 4.7
	round.bottom_radius = 4.7
	round.height = 0.02
	round.radial_segments = 40
	var blur := StandardMaterial3D.new()
	blur.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	blur.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	blur.cull_mode = BaseMaterial3D.CULL_DISABLED
	blur.albedo_color = Color(0.1, 0.1, 0.11, 0.0)
	round.material = blur
	_disc.mesh = round
	_disc.position = _rotor.position + Vector3.UP * 0.05
	_disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	model.add_child(_disc)


# --- Полёт. Работает только у водителя ---

func drive(hero: Player, delta: float) -> void:
	var input := Vector2.ZERO
	var lift: float = 0.0
	var wants_boost: bool = false
	if hero.is_controlled():
		input = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		lift = Input.get_axis("crouch", "jump")
		wants_boost = Input.is_action_pressed("sprint") and input.y < 0.0
	_spend_boost(wants_boost, delta)
	var yaw: float = hero.get_body_yaw()
	var off: float = angle_difference(yaw, hero.get_view_yaw())
	yaw += clampf(off * 4.0, -turn_rate, turn_rate) * delta
	var forward := Vector3(-sin(yaw), 0.0, -cos(yaw))
	var side := Vector3(cos(yaw), 0.0, -sin(yaw))
	var top: float = boost_speed if is_boosting else max_speed
	var wish: Vector3
	var agility: float = 2.2
	if is_jet:
		if input.y < 0.0:
			_throttle = move_toward(_throttle, top, acceleration * (1.8 if is_boosting else 1.0) * delta)
		elif input.y > 0.0:
			_throttle = move_toward(_throttle, 0.0, acceleration * 1.6 * delta)
		elif _throttle > max_speed:
			_throttle = move_toward(_throttle, max_speed, acceleration * delta)
		var look: float = clampf(hero.get_view_basis().get_euler().x, -0.75, 0.75)
		_nose = move_toward(_nose, look, 1.3 * delta)
		var pace: float = _throttle / max_speed
		wish = (forward * cos(_nose) + Vector3.UP * sin(_nose)) * _throttle + side * input.x * strafe_speed * clampf(1.2 - pace, 0.25, 1.0)
		agility = 4.0
	else:
		_nose = 0.0
		wish = forward * -input.y * (top if input.y < 0.0 else back_speed) + side * input.x * strafe_speed
	wish.y += lift * lift_speed
	wish = _keep_in_sky(hero, wish)
	hero.velocity = hero.velocity.lerp(wish, 1.0 - exp(-agility * delta))
	hero.set_body_yaw(yaw)


## Не даёт врезаться в землю, улететь за край карты и выше потолка.
func _keep_in_sky(hero: Player, wish: Vector3) -> Vector3:
	var place: Vector3 = hero.global_position
	var flat := Vector3(wish.x, 0.0, wish.z)
	if place.y > ceiling - 8.0:
		wish.y = minf(wish.y, (ceiling - place.y) * 1.2)
	var speed: float = flat.length()
	if speed > 12.0:
		var ground: Dictionary = get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(place + Vector3.UP + flat * 0.25, place + flat * 0.25 + Vector3.DOWN * 14.0, Player.WORLD_LAYER))
		if ground:
			wish.y = maxf(wish.y, (SAFE_HEIGHT - (place.y - ground.position.y)) * 3.0)
	var away := Vector3(place.x, 0.0, place.z)
	var room: float = Network.get_map_radius() - 10.0 - away.length()
	if room < 14.0:
		var out: Vector3 = away.normalized()
		var push: float = wish.dot(out)
		if push > room * 1.5:
			wish -= out * (push - room * 1.5)
	return wish


## Удар о стену в полёте мнёт и саму машину.
func _crash(hero: Player, before: Vector3, delta: float) -> void:
	var waited: float = _crash_wait
	super(hero, before, delta)
	if _crash_wait > maxf(waited, 0.0):
		hero.take_damage(roundi(minf(before.length(), 40.0) * 0.3), Player.Source.OTHER, "Взрыв машины")
		_throttle *= 0.25


func _turn_gun(wish: Vector2, _delta: float) -> Vector2:
	var pitch: float = _nose if is_jet else 0.0
	return Vector2(_yaw + clampf(angle_difference(_yaw, wish.x), -gun_cone, gun_cone), clampf(wish.y, maxf(pitch - gun_cone, -1.3), pitch + gun_cone))


func _get_pivot(hero: Player) -> Vector3:
	return hero.global_position + (Basis(Vector3.UP, hero.get_body_yaw()) * Basis(Vector3.RIGHT, _nose)) * gun_place


func _get_heavy_shot(index: int) -> Array[Vector3]:
	if is_jet:
		var from: Vector3 = _hero.global_position + Vector3(2.2 if index % 2 else -2.2, 0.6, 0.0).rotated(Vector3.UP, _yaw)
		return [from, _get_bomb_push()]
	var pod: Vector3 = _hero.global_position + Vector3(1.25 if index % 2 else -1.25, 0.95, -1.8).rotated(Vector3.UP, _yaw)
	var way: Vector3 = pod.direction_to(_hero.get_look_point())
	return [pod, (way + Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 0.018).normalized()]


func _get_bomb_push() -> Vector3:
	return _hero.velocity * 0.85 + Vector3.DOWN * 7.0


## Куда упадёт бомба: летим по той же дуге короткими шагами.
func get_mark() -> Vector3:
	if not is_jet or not _has_hero():
		return Vector3.INF
	return _mark


func _find_bomb_mark() -> Vector3:
	var point: Vector3 = _hero.global_position + Vector3.UP * 0.6
	var push: Vector3 = _get_bomb_push()
	for i in 40:
		push += Vector3.DOWN * HeroShell.GRAVITY * 0.1
		var next: Vector3 = point + push * 0.1
		var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(point, next, Player.WORLD_LAYER))
		if hit:
			return hit.position
		point = next
	return Vector3.INF


func _physics_process(delta: float) -> void:
	super(delta)
	if is_jet and _has_hero() and _hero.is_local:
		_aimed_time -= delta
		if _aimed_time <= 0.0:
			_aimed_time = 0.05
			_mark = _find_bomb_mark()


# --- Посадка ---

## Высоко над землёй пустую машину не оставить: автопилот ведёт её на площадку.
func _park(place: Vector3, yaw: float) -> void:
	var ground: Dictionary = get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(place + Vector3.UP, place + Vector3.DOWN * 100.0, Player.WORLD_LAYER))
	var height: float = place.y - (ground.position.y if ground else -100.0)
	if height < 3.0 and ground.normal.y > 0.8:
		_set_driver.rpc(0, ground.position, yaw)
		return
	_fly_home.rpc(place, yaw)


@rpc("authority", "call_local", "reliable")
func _fly_home(place: Vector3, yaw: float) -> void:
	_set_driver(0, _home.origin, _home.basis.get_euler().y)
	if Network.mode == Network.Mode.SERVER:
		return
	var model: Node3D = $Model
	model.global_transform = Transform3D(Basis(Vector3.UP, yaw), place)
	_rotor_speed = 26.0
	_homing = create_tween()
	var above: Vector3 = _home.origin + Vector3.UP * maxf(place.y - _home.origin.y, 14.0)
	_homing.tween_property(model, "global_position", above, FLY_HOME_TIME * 0.7).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_homing.parallel().tween_property(model, "rotation", Vector3.ZERO, FLY_HOME_TIME * 0.7)
	_homing.tween_property(model, "position", Vector3.ZERO, FLY_HOME_TIME * 0.3).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _seat() -> void:
	super()
	if _hero == null:
		return
	_throttle = 0.0
	_nose = 0.0
	if _homing:
		_homing.kill()
	$Model.transform = Transform3D.IDENTITY


# --- Как это выглядит ---

func get_speed() -> float:
	return _hero.velocity.length() if _has_hero() else 0.0


## Наклон корпуса считаем по скорости: он одинаков у пилота и у товарищей.
func _follow_hero(delta: float) -> float:
	_yaw = lerp_angle(_yaw, _hero.get_body_yaw(), 1.0 - exp(-24.0 * delta))
	_yaw_speed = lerpf(_yaw_speed, angle_difference(_last_yaw, _yaw) / maxf(delta, 0.001), 1.0 - exp(-7.0 * delta))
	_last_yaw = _yaw
	var point: Vector3 = _hero.get_global_transform_interpolated().origin
	var speed: Vector3 = _hero.velocity.rotated(Vector3.UP, -_yaw)
	var ground: Dictionary = get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(point + Vector3.UP, point + Vector3.DOWN * 12.0, Player.WORLD_LAYER))
	_height = point.y - ground.position.y if ground else 12.0
	var wish: Vector2
	if is_jet:
		var pace: float = smoothstep(6.0, 22.0, -speed.z)
		wish = Vector2(atan2(speed.y, maxf(-speed.z, 1.0)) * pace, clampf(_yaw_speed * (0.25 + 0.75 * pace), -1.15, 1.15) - speed.x * 0.02)
	else:
		wish = Vector2(clampf(speed.z * 0.014, -0.4, 0.3), clampf(-speed.x * 0.016 + _yaw_speed * 0.12, -0.4, 0.4))
	# На земле машина стоит ровно.
	wish *= smoothstep(0.2, 2.0, _height)
	_tilt = _tilt.lerp(wish, 1.0 - exp(-5.0 * delta))
	var turned: Basis = Basis(Vector3.UP, _yaw) * Basis(Vector3.RIGHT, _tilt.x) * Basis(Vector3.BACK, _tilt.y)
	var middle := Vector3.UP * 1.7
	global_transform = Transform3D(turned, point + middle - turned * middle)
	return -speed.z


func _animate(delta: float, moving: float) -> void:
	var is_on: bool = driver != 0
	_dust.emitting = is_on and _height < 7.0
	if _dust.emitting:
		_dust.global_position = Vector3(global_position.x, global_position.y - _height + 0.2, global_position.z)
	if is_jet:
		var power: float = 0.0 if not is_on else 0.3 + clampf(moving / max_speed, 0.0, 1.0) * 0.7 + (0.7 if is_boosting else 0.0)
		for flame: Node3D in _flames:
			flame.visible = power > 0.0
			flame.scale = Vector3(1.0, 1.0, maxf(power, 0.01) * randf_range(0.9, 1.08))
		_gear.visible = not is_on or _height < 5.0 and moving < 16.0
		for bomb: Node3D in _bombs:
			bomb.visible = heavy_ready >= 1.0
		return
	var is_homing: bool = _homing != null and _homing.is_running()
	_rotor_speed = move_toward(_rotor_speed, 26.0 if is_on or is_homing else 0.0, delta * (18.0 if is_on else 7.0))
	_rotor.rotate_y(_rotor_speed * delta)
	_tail_rotor.rotate_x(_rotor_speed * 1.7 * delta)
	_disc.mesh.material.albedo_color.a = smoothstep(8.0, 24.0, _rotor_speed) * 0.2
	_gun.rotation.y = lerp_angle(_gun.rotation.y, (_aim.x - _yaw) if is_on else 0.0, 1.0 - exp(-22.0 * delta))
	_barrels.rotation.x = lerp_angle(_barrels.rotation.x, _aim.y - _tilt.x if is_on else 0.0, 1.0 - exp(-22.0 * delta))
