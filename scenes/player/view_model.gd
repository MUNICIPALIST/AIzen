class_name ViewModel
extends Node3D
## Руки с пушкой, которые видно от первого лица. Качаются при ходьбе, отстают
## от мыши, дёргаются при выстреле, меняют магазин и передёргивают затвор.
## Всё это считается на ходу, готовых анимаций нет. На стрельбу не влияет.

## Где рукоять относительно глаз: обычно, при прицеливании и на бегу.
const REST := Vector3(0.17, -0.27, -0.4)
const AIM := Vector3(0.075, -0.262, -0.36)
const RUN := Vector3(0.1, -0.29, -0.34)
const RUN_TURN := Vector3(-0.3, 0.75, 0.25)
## Глаз от прицела: ближе — крупнее окно.
const EYE_RELIEF: float = 0.34
## У прицелов до ×3 глаз ближе: окно занимает заметную часть экрана.
const RELIEFS: Array[float] = [0.185, 0.2, 0.19, 0.21]
const SPIN_SPEED: float = 30.0
## Пушку рисуем со своим углом обзора: от приближения она не раздувается.
const FOV: float = 62.0
## Стекло прицелов ×1–×3: ширина и высота окна, скругление углов и сдвиг к глазу, в метрах.
const GLASS: Array[Vector4] = [Vector4(0.05, 0.041, 0.0095, -0.022), Vector4(0.06, 0.046, 0.006, -0.03), Vector4(0.071, 0.071, 0.0355, -0.034), Vector4(0.082, 0.082, 0.041, -0.045)]
const GLASS_SHADER: Shader = preload("res://scenes/weapons/sight_glass.gdshader")
const ARMS: PackedScene = preload("res://assets/models/weapons/arms.glb")

## Моменты перезарядки, доли от всего времени.
const REACH_END: float = 0.16
const OUT_END: float = 0.34
const IN_START: float = 0.42
const IN_END: float = 0.62
const BOLT_START: float = 0.74
const BOLT_END: float = 0.86

## Копии материалов с особым углом обзора: одни на все пушки.
static var _materials: Dictionary[Material, Material] = {}

var _weapon: WeaponData
var _model: Node3D
var _arms: Node3D
var _left: Node3D
var _tip: Node3D
var _spin: Node3D
var _mag: Node3D
var _bolt: Node3D
var _mag_rest: Vector3
## Метка на стекле прицела.
var _mark: ShaderMaterial
var _spin_velocity: float = 0.0
var _step: float = 0.0
var _bob: float = 0.0
var _aim: float = 0.0
var _run: float = 0.0
var _kick: float = 0.0
var _kick_speed: float = 0.0
var _roll: float = 0.0
var _switch: float = 0.0
var _since_shot: float = 10.0
var _reload: float = 0.0
## Герой лезет: пушка уходит вниз, левая рука тянется к краю.
var is_climbing: bool = false
## Перед лицом стена: пушка смотрит вниз.
var is_lowered: bool = false
## Герой едет в подкате.
var is_sliding: bool = false
var _low: float = 0.0
var _slide: float = 0.0
var _climb: float = 0.0
## Где ладонь на краю относительно камеры.
var climb_hand := Transform3D(Basis(Vector3.UP, 2.4) * Basis(Vector3.RIGHT, 1.5), Vector3(-0.17, -0.16, -0.45))
var _sway: Vector2 = Vector2.ZERO
var _sway_speed: Vector2 = Vector2.ZERO
## Отдача вбок: каждый выстрел чуть уводит ствол.
var _side: float = 0.0
var _side_speed: float = 0.0
## Прыжок и приземление: пушка подлетает и проседает.
var _drop: float = 0.0
var _drop_speed: float = 0.0
var _fall_speed: float = 0.0
var _was_on_floor: bool = true
## Шаг вбок наклоняет пушку.
var _lean: float = 0.0
## Насколько пушка тяжёлая, от 0 до 1: тяжёлая возвращается медленнее.
var _heft: float = 0.0
## Чьи руки держат пушку (HeroSkins) и цвет команды.
var _look: int = 0
var _team_color := Color.TRANSPARENT


func set_look(value: int, team_color: Color) -> void:
	_look = value
	_team_color = team_color
	if _weapon:
		set_weapon(_weapon)


func set_weapon(weapon: WeaponData) -> void:
	if _model:
		_model.queue_free()
		_arms.queue_free()
	_weapon = weapon
	_model = weapon.model.instantiate()
	Attachments.dress(_model, weapon)
	add_child(_model)
	_arms = ARMS.instantiate()
	add_child(_arms)
	_left = _arms.find_child("ArmL")
	_tip = _model.find_child("Tip")
	_tip.position = weapon.get_tip()
	_spin = _model.find_child("Spin")
	_mag = _model.find_child("Mag")
	_bolt = _model.find_child("Bolt")
	_mag_rest = _mag.position
	_heft = clampf((weapon.kick - 0.5) / 4.0, 0.0, 1.0)
	for mesh: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for i in mesh.mesh.get_surface_count():
			mesh.set_surface_override_material(i, _get_near_material(mesh.mesh.surface_get_material(i), weapon.paint if _model.is_ancestor_of(mesh) else 0))
	HeroSkins.dress_arms(_arms, _look, FOV, _team_color)
	_add_mark()
	# Новая пушка поднимается снизу.
	_switch = 1.0
	_since_shot = 10.0


## Точка у конца ствола в мире. Пушка нарисована с другим углом обзора,
## поэтому сдвигаем точку туда, где ствол виден на экране.
func get_barrel_tip() -> Vector3:
	var camera: Camera3D = get_parent()
	var point: Vector3 = camera.global_transform.affine_inverse() * _tip.global_position
	var scale_factor: float = tan(deg_to_rad(camera.fov * 0.5)) / tan(deg_to_rad(FOV * 0.5))
	return camera.global_transform * Vector3(point.x * scale_factor, point.y * scale_factor, point.z)


## Стекло с меткой: видно и тогда, когда не целимся.
func _add_mark() -> void:
	_mark = null
	var index: int = Attachments.get_part(_weapon.parts, "optic") - 1
	if index < 0:
		return
	var glass: Vector4 = GLASS[index] if index < GLASS.size() else _get_eyepiece(index)
	_mark = ShaderMaterial.new()
	_mark.shader = GLASS_SHADER
	_mark.set_shader_parameter("window", Vector2(glass.x, glass.y))
	_mark.set_shader_parameter("corner", glass.z)
	_mark.set_shader_parameter("kind", index if index < GLASS.size() else -1)
	_mark.set_shader_parameter("relief", _get_relief())
	_mark.set_shader_parameter("fov", FOV)
	var quad := QuadMesh.new()
	quad.size = Vector2(glass.x, glass.y)
	quad.material = _mark
	var pane := MeshInstance3D.new()
	pane.mesh = quad
	pane.position = _weapon.optic_mount + Vector3(0.0, Attachments.SIGHT_HEIGHT, glass.w)
	pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_model.add_child(pane)


## Окуляр ×4–×8: круглое стекло у задней кромки трубы.
func _get_eyepiece(index: int) -> Vector4:
	var part: Node3D = _model.find_child("optic%d" % (index + 1), true, false)
	var back: float = 0.0
	for mesh: MeshInstance3D in part.find_children("*", "MeshInstance3D", true, false) + ([part] if part is MeshInstance3D else []):
		back = maxf(back, mesh.get_aabb().end.z)
	return Vector4(0.056, 0.056, 0.028, back - 0.002)


## Сколько метров от глаза до прицела.
func _get_relief() -> float:
	var index: int = Attachments.get_part(_weapon.parts, "optic") - 1
	return RELIEFS[index] if index >= 0 and index < RELIEFS.size() else EYE_RELIEF


func fire(strength: float) -> void:
	_kick_speed += 9.0 + strength * 11.0
	_roll = randf_range(-1.0, 1.0) * minf(strength, 1.5)
	_side_speed += randf_range(-1.0, 1.0) * (0.5 + strength * 0.9)
	_spin_velocity = SPIN_SPEED
	_since_shot = 0.0
	_run = 0.0


func add_sway(mouse_delta: Vector2) -> void:
	_sway_speed = (_sway_speed + mouse_delta * 0.011).limit_length(1.4)


func update(speed: float, on_floor: bool, aim: float, reload: float, delta: float, way: Vector3 = Vector3.ZERO) -> void:
	_feel_floor(on_floor, way.y)
	_lean = lerpf(_lean, clampf(way.x / 6.0, -1.0, 1.0), 1.0 - exp(-7.0 * delta))
	_since_shot += delta
	_reload = reload
	_aim = smoothstep(0.0, 1.0, aim)
	var is_running: bool = speed > 6.5 and on_floor and aim <= 0.0 and reload <= 0.0 and _since_shot > 0.5
	_run = lerpf(_run, float(is_running), 1.0 - exp(-9.0 * delta))
	_bob = lerpf(_bob, minf(speed / 5.0, 1.5) if on_floor else 0.0, 1.0 - exp(-8.0 * delta))
	_step += delta * (5.0 + speed * 0.9)
	# Отдача — пружина: толкнули, вернулась и чуть качнулась.
	var steps: int = maxi(ceili(delta / 0.008), 1)
	var step: float = delta / steps
	_slide = lerpf(_slide, float(is_sliding), 1.0 - exp(-11.0 * delta))
	_low = lerpf(_low, float(is_lowered), 1.0 - exp(-14.0 * delta))
	# Лёгкая пушка дрожит часто, тяжёлая отходит назад медленно и весомо.
	var stiffness: float = lerpf(620.0, 300.0, _heft)
	var damping: float = lerpf(33.0, 21.0, _heft)
	for i in steps:
		_kick_speed += (-_kick * stiffness - _kick_speed * damping) * step
		_kick += _kick_speed * step
		_side_speed += (-_side * 380.0 - _side_speed * 20.0) * step
		_side += _side_speed * step
		_drop_speed += (-_drop * 170.0 - _drop_speed * 15.0) * step
		_drop += _drop_speed * step
		# Пушка догоняет взгляд и чуть проскакивает мимо.
		_sway_speed += (-_sway * 190.0 - _sway_speed * 19.0) * step
		_sway += _sway_speed * step
	_sway = _sway.limit_length(0.05)
	_switch = lerpf(_switch, 0.0, 1.0 - exp(-8.0 * delta))
	_climb = move_toward(_climb, float(is_climbing), delta * 7.0)
	_place_gun()
	_move_parts(delta)
	if _mark:
		_mark.set_shader_parameter("through", smoothstep(0.35, 0.9, aim))


## Оттолкнулись — пушка отстаёт, приземлились — проседает тем глубже, чем выше прыгали.
func _feel_floor(on_floor: bool, fall: float) -> void:
	if on_floor and not _was_on_floor:
		_drop_speed -= clampf(-_fall_speed * 0.09, 0.15, 1.3)
	elif not on_floor and _was_on_floor and fall > 1.0:
		_drop_speed -= 0.3
	_was_on_floor = on_floor
	_fall_speed = fall


func _place_gun() -> void:
	var run: float = _run * (1.0 - _slide)
	var calm: float = 1.0 - _aim * 0.85
	var swing := Vector3(sin(_step) * 0.013, -absf(cos(_step)) * 0.011, 0.0) * _bob * calm * (1.0 + run * 1.6)
	# Лёгкое дыхание, когда герой стоит.
	swing.y += sin(_step * 0.35) * 0.003 * calm
	var aim_place: Vector3 = AIM
	if _weapon.zoom > 0.0:
		# Глаз смотрит точно через прицел.
		aim_place = Vector3(0.0, -_weapon.optic_mount.y - Attachments.SIGHT_HEIGHT, -_get_relief() - _weapon.optic_mount.z)
		swing *= 1.0 - _aim
	# Перезарядка: пушка наклоняется и показывает магазин.
	var tilt: float = smoothstep(0.0, REACH_END, _reload) * (1.0 - smoothstep(BOLT_END, 1.0, _reload)) if _reload > 0.0 else 0.0
	var bump: float = _pulse(IN_END, 0.07) + _pulse(BOLT_END, 0.06) * 0.7
	var place: Vector3 = REST.lerp(RUN, run).lerp(aim_place, _aim)
	place += swing + Vector3(-_sway.x + _side * 0.12 * calm, _sway.y - _switch * 0.4 + _drop * calm, _kick * 0.13 * (1.0 - _aim * 0.45))
	place += Vector3(-0.03, 0.05, 0.03) * tilt + Vector3(0.0, 0.018, 0.0) * bump
	place += Vector3(0.05, -0.12, 0.04) * smoothstep(0.0, 1.0, _climb)
	place += Vector3(-0.05, -0.07, 0.12) * _low
	# В подкате пушку держим наискось и ближе к груди.
	place += Vector3(-0.03, 0.025, 0.05) * _slide * calm
	position = place
	var turn: Vector3 = RUN_TURN * run * (1.0 - _aim)
	turn += Vector3(0.3, -0.12, -0.42) * tilt + Vector3(0.05, 0.0, 0.03) * bump
	turn.x += _kick * 0.13 * (1.0 - _aim * 0.8) - _switch * 0.9 + _sway.y
	turn.x += _drop * 1.3 * calm
	turn.y += -_sway.x * 1.5 + _side * 0.5 * calm + 0.035 * (1.0 - _aim)
	turn.z += -_lean * 0.055 * calm + _side * 0.4 * calm
	turn.z += sin(_step) * 0.014 * _bob * calm + _kick * _roll * 0.07 * (1.0 - _aim * 0.7) + _switch * 0.35
	turn += Vector3(-0.25, 0.5, -0.5) * smoothstep(0.0, 1.0, _climb)
	turn += Vector3(-0.75, 0.45, 0.1) * _low
	turn += Vector3(0.05, 0.1, 0.42) * _slide * (1.0 - _aim)
	rotation = turn
	if _weapon.zoom > 0.0:
		# Прицел закреплён на линии глаза: от мыши и отдачи пушка только
		# отъезжает назад и чуть кренится вокруг прицела. Иначе метка и окно
		# расходятся, а в окно попадает ствол.
		var roll := Basis(Vector3.BACK, _kick * _roll * 0.05)
		var sight: Vector3 = _weapon.optic_mount + Vector3.UP * Attachments.SIGHT_HEIGHT
		var on_eye := Transform3D(roll, Vector3(0.0, 0.0, -_get_relief() + clampf(_kick * 0.07, -0.02, 0.09)) - roll * sight)
		transform = transform.interpolate_with(on_eye, _aim * (1.0 - tilt) * (1.0 - smoothstep(0.0, 1.0, _climb)))


## Магазин, затвор, стволы и левая рука.
func _move_parts(delta: float) -> void:
	if _spin:
		_spin_velocity = lerpf(_spin_velocity, 0.0, 1.0 - exp(-2.0 * delta))
		_spin.rotate_z(_spin_velocity * delta)
	# Магазин уходит вниз, а новый приходит оттуда же.
	var out: float = 0.0
	if _reload > 0.0:
		out = smoothstep(REACH_END, OUT_END, _reload) * (1.0 - smoothstep(IN_START, IN_END, _reload))
	_mag.position = _mag_rest + Vector3(-0.05, -0.42, 0.1) * out
	_mag.rotation = Vector3(0.5, 0.0, -0.25) * out

	var pull: float = 0.0
	if _reload > 0.0:
		pull = smoothstep(BOLT_START, BOLT_END - 0.05, _reload) * (1.0 - smoothstep(BOLT_END - 0.03, BOLT_END, _reload))
	elif _weapon.is_manual:
		# Передёргиваем после выстрела: назад и вперёд.
		var time: float = _since_shot / minf(_weapon.fire_interval, 0.9)
		pull = smoothstep(0.2, 0.42, time) * (1.0 - smoothstep(0.5, 0.75, time))
	else:
		pull = 1.0 - smoothstep(0.0, 0.07, _since_shot)
	_bolt.position.z = _weapon.bolt_travel * pull
	_left.transform = _get_left_place(pull)
	if _climb > 0.0:
		# Ладонь ложится на край перед глазами: место задано относительно камеры.
		var local: Transform3D = _arms.global_transform.affine_inverse() * (get_parent() as Node3D).global_transform * climb_hand
		_left.transform = _left.transform.interpolate_with(local.orthonormalized(), smoothstep(0.0, 1.0, _climb))


## Левая ладонь: на цевье, на магазине или у затвора.
func _get_left_place(pull: float) -> Transform3D:
	var hold := Transform3D(Basis.IDENTITY, _weapon.hand_mount)
	if _weapon.is_pump:
		hold.origin.z += _weapon.bolt_travel * pull
	if _reload <= 0.0:
		return hold
	var on_mag := Transform3D(Basis(Vector3.UP, -0.35), _mag.position + _weapon.cell_mount - _mag_rest + Vector3(0.0, -0.01, 0.01))
	var at_bolt := Transform3D(Basis(Vector3.RIGHT, 0.55) * Basis(Vector3.FORWARD, -0.1), Vector3(-0.07, 0.085, -0.13 + _bolt.position.z))
	if _weapon.is_pump:
		at_bolt = hold
	var place: Transform3D = hold.interpolate_with(on_mag, smoothstep(0.0, REACH_END, _reload))
	place = place.interpolate_with(at_bolt, smoothstep(IN_END + 0.02, BOLT_START, _reload))
	return place.interpolate_with(hold, smoothstep(BOLT_END, 1.0, _reload))


## Короткий толчок посреди перезарядки.
func _pulse(moment: float, width: float) -> float:
	return maxf(1.0 - absf(_reload - moment - width * 0.4) / width, 0.0) if _reload > 0.0 else 0.0


static func _get_near_material(source: Material, paint: int = 0) -> Material:
	if paint > 0 and paint < Paints.LIST.size() and Paints.is_metal(source):
		return Paints.get_material(source, paint, FOV)
	if not source is BaseMaterial3D:
		return source
	if source not in _materials:
		var copy: BaseMaterial3D = source.duplicate()
		copy.use_fov_override = true
		copy.fov_override = FOV
		# Пушка не протыкает стену, к которой подошли вплотную.
		copy.use_z_clip_scale = true
		copy.z_clip_scale = 0.3
		copy.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_DISABLED
		_materials[source] = copy
	return _materials[source]
