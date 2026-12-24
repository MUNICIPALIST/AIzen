class_name ViewModel
extends Node3D
## Рука с пушкой, которую видно от первого лица. Качается при ходьбе,
## отстаёт от мыши и дёргается при выстреле. На стрельбу не влияет.

## Где рука относительно глаз: обычно и при прицеливании.
const REST := Vector3(0.25, -0.23, -0.44)
const AIM := Vector3(0.12, -0.18, -0.42)
const SPIN_SPEED: float = 30.0

var _model: Node3D
var _tip: Node3D
var _spin: Node3D
var _spin_velocity: float = 0.0
var _step: float = 0.0
var _bob: float = 0.0
var _aim: float = 0.0
var _recoil: float = 0.0
var _switch: float = 0.0
var _sway: Vector2 = Vector2.ZERO


func set_weapon(weapon: WeaponData) -> void:
	if _model:
		_model.queue_free()
	_model = weapon.model.instantiate()
	add_child(_model)
	_tip = _model.find_child("Tip")
	_spin = _model.find_child("Spin")
	for mesh: MeshInstance3D in _model.find_children("*", "MeshInstance3D"):
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Новая пушка поднимается снизу.
	_switch = 1.0


func get_barrel_tip() -> Vector3:
	return _tip.global_position


func fire(strength: float) -> void:
	_recoil = minf(_recoil + strength, 1.6)
	_spin_velocity = SPIN_SPEED


func add_sway(mouse_delta: Vector2) -> void:
	_sway = (_sway + mouse_delta * 0.0004).limit_length(0.05)


func update(speed: float, on_floor: bool, is_aiming: bool, delta: float) -> void:
	_aim = lerpf(_aim, float(is_aiming), 1.0 - exp(-14.0 * delta))
	_bob = lerpf(_bob, minf(speed / 5.0, 1.5) if on_floor else 0.0, 1.0 - exp(-8.0 * delta))
	_step += delta * (5.0 + speed * 0.9)
	_recoil = lerpf(_recoil, 0.0, 1.0 - exp(-13.0 * delta))
	_sway = _sway.lerp(Vector2.ZERO, 1.0 - exp(-9.0 * delta))
	_switch = lerpf(_switch, 0.0, 1.0 - exp(-9.0 * delta))
	var calm: float = 1.0 - _aim * 0.8
	var swing := Vector3(sin(_step) * 0.014, -absf(cos(_step)) * 0.012, 0.0) * _bob * calm
	# Лёгкое дыхание, когда герой стоит.
	swing.y += sin(_step * 0.35) * 0.003 * calm
	position = REST.lerp(AIM, _aim) + swing + Vector3(-_sway.x, _sway.y - _switch * 0.35, _recoil * 0.07)
	rotation = Vector3(_recoil * 0.09 - _switch * 0.8 + _sway.y, -_sway.x * 1.5 + 0.05 * (1.0 - _aim), sin(_step) * 0.012 * _bob * calm)
	if _spin:
		_spin_velocity = lerpf(_spin_velocity, 0.0, 1.0 - exp(-2.0 * delta))
		_spin.rotate_z(_spin_velocity * delta)
