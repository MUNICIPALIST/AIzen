class_name HeroJet
extends Node3D
## Джетпак: в воздухе держи пробел — герой летит вверх, пока есть топливо.
## На земле бак наполняется сам. Покупается в магазине, вторая ступень —
## бак больше и тяга сильнее. Товарищам по сети идёт только «сопла горят».

const TANK: Array[float] = [0.0, 1.7, 2.9]
const PUSH: Array[float] = [0.0, 34.0, 40.0]
const TOP_SPEED: Array[float] = [0.0, 7.0, 8.5]
## В полёте герой быстрее меняет направление.
const AIR_CONTROL: float = 26.0
const FLY_SPEED: float = 9.5
const REFILL_GROUND: float = 1.5
const REFILL_AIR: float = 0.25
## Выше этого над землёй карты тяга пропадает: улететь за край нельзя.
const CEILING: float = 24.0
const MODEL: PackedScene = preload("res://assets/models/hero_gear/jetpack.glb")
const LOOP: AudioStream = preload("res://assets/audio/jet_loop.wav")

var level: int = 0
var fuel: float = 0.0
var is_burning: bool = false

var _hold_time: float = 0.0
var _flames: Array[MeshInstance3D] = []
var _light: OmniLight3D
var _sound := AudioStreamPlayer3D.new()
var _heat: float = 0.0

@onready var _hero: Player = get_parent()


func _ready() -> void:
	_sound.stream = LOOP
	_sound.bus = &"SFX"
	_sound.unit_size = 9.0
	_sound.volume_db = -60.0
	add_child(_sound)


func set_level(value: int) -> void:
	if value > level:
		fuel = TANK[value]
	level = value


func get_fuel_share() -> float:
	return fuel / TANK[level] if level > 0 else 0.0


func stop() -> void:
	is_burning = false
	_hold_time = 0.0


## Полёт своего героя. Прибавляет скорость, остальное делает обычное движение.
func advance(delta: float) -> void:
	is_burning = false
	if level == 0:
		return
	if _hero.is_on_floor():
		fuel = minf(fuel + REFILL_GROUND * delta, TANK[level])
		_hold_time = 0.0
		return
	var wants: bool = _hero.is_controlled() and Input.is_action_pressed("jump") and not _hero.is_prone
	# Короткое нажатие — обычный прыжок, долгое включает сопла.
	_hold_time = _hold_time + delta if wants else 0.0
	if _hold_time < 0.16 or fuel <= 0.0:
		fuel = minf(fuel + REFILL_AIR * delta, TANK[level]) if not wants else fuel
		return
	is_burning = true
	fuel = maxf(fuel - delta, 0.0)
	_hero.velocity.y = maxf(_hero.velocity.y, -7.0)
	var top: float = TOP_SPEED[level] * clampf((CEILING - _hero.global_position.y) / 4.0, 0.0, 1.0)
	if _hero.velocity.y < top:
		_hero.velocity.y = minf(_hero.velocity.y + (PUSH[level] + _hero.get_gravity_force()) * delta, top)
	var input: Vector2 = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var wish: Vector3 = Vector3(input.x, 0.0, input.y).rotated(Vector3.UP, _hero.get_view_yaw()) * FLY_SPEED
	var flat: Vector3 = (_hero.velocity * Vector3(1, 0, 1)).move_toward(wish, AIR_CONTROL * delta)
	_hero.velocity = Vector3(flat.x, _hero.velocity.y, flat.z)


func _process(delta: float) -> void:
	if level == 0 or Network.mode == Network.Mode.SERVER:
		return
	_heat = move_toward(_heat, 1.0 if is_burning else 0.0, delta * 9.0)
	if _heat > 0.0 and not _sound.playing:
		_sound.play()
	elif _heat <= 0.0 and _sound.playing:
		_sound.stop()
	_sound.volume_db = lerpf(-40.0, -9.0, _heat)
	_flames = _flames.filter(func(flame: Variant) -> bool: return is_instance_valid(flame))
	for flame: MeshInstance3D in _flames:
		flame.visible = _heat > 0.02
		flame.scale = Vector3(1.0, _heat * randf_range(0.75, 1.25), 1.0)
	if _light:
		_light.visible = _heat > 0.02 and not Toaster.is_on
		_light.light_energy = _heat * randf_range(1.6, 2.4)


## Пламя под соплами. Модель вешает HeroGear, а пламя живёт вместе с ней.
func attach_flames(mount: Node3D) -> void:
	if Network.mode == Network.Mode.SERVER:
		return
	_flames.clear()
	for side: float in [-1.0, 1.0]:
		var flame := MeshInstance3D.new()
		var cone := CylinderMesh.new()
		cone.top_radius = 0.045
		cone.bottom_radius = 0.0
		cone.height = 0.55
		cone.radial_segments = 10
		var glow := StandardMaterial3D.new()
		glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		glow.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		glow.albedo_color = Color(1.2, 2.6, 6.0, 0.9)
		cone.material = glow
		flame.mesh = cone
		flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var holder := Node3D.new()
		holder.position = Vector3(side * 0.13, -0.19, 0.085)
		flame.position.y = -0.24
		holder.add_child(flame)
		mount.add_child(holder)
		_flames.append(flame)
	_light = OmniLight3D.new()
	_light.light_color = Color(0.45, 0.7, 1.0)
	_light.omni_range = 5.0
	_light.position = Vector3(0, -0.4, 0.1)
	mount.add_child(_light)
