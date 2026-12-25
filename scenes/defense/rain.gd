class_name Rain
extends Node3D
## Дождь целиком: капли, брызги, нити вдалеке, вода на стекле камеры,
## мокрая карта, гроза и звуки. Сколько лить, решает Weather.
##
## Капли сталкиваются с картой высот (узел Roofs), поэтому под крышей сухо,
## а брызги появляются там, куда капля упала: на земле, ящиках и крышах.
## Мокрый вид земле и стенам дают общие числа style_wet и style_rain.

## За сколько секунд карта промокает и высыхает.
const SOAK_TIME: float = 16.0
const DRY_TIME: float = 45.0
## Доля капель для каждого уровня «Мелочи на карте».
const DROPS: Array[float] = [0.25, 0.55, 0.85, 1.0]
## Пауза между молниями: в обычный дождь и в грозу, в секундах.
const CALM_PAUSE: Vector2 = Vector2(28.0, 55.0)
const STORM_PAUSE: Vector2 = Vector2(9.0, 18.0)

## Яркость вспышки молнии, её читает Weather.
var flash: float = 0.0
## Где на небе молния: угол и свой рисунок.
var bolt := Vector2.ZERO

var _amount: float = 0.0
var _storm: float = 0.0
var _indoors: float = 0.0
var _wet: float = -1.0
var _until_bolt: float = 14.0
var _flash_time: float = 9.0
var _sent := Vector2(-1.0, -1.0)

@onready var _drops: GPUParticles3D = $Drops
@onready var _splashes: GPUParticles3D = $Splashes
@onready var _roofs: GPUParticlesCollisionHeightField3D = $Roofs
@onready var _curtains: Array[MeshInstance3D] = [$Near, $Far]
@onready var _lens: ColorRect = $Glass/Lens
@onready var _sound: AudioStreamPlayer = $Sound
@onready var _roof_sound: AudioStreamPlayer = $RoofSound
@onready var _thunder: Array[AudioStreamPlayer] = [$ThunderNear, $ThunderFar]


func _ready() -> void:
	_roofs.size = Vector3(Network.get_map_radius() * 2.05, 40, Network.get_map_radius() * 2.05) if Network.is_round() else Vector3(90, 40, 120)
	_show()


func _exit_tree() -> void:
	# Числа общие на всю игру: в меню и на старой арене сухо.
	_send(0.0, 0.0)


## amount — сила дождя, storm — гроза, indoors — камера под крышей.
func pour(amount: float, storm: float, indoors: float, tint: Color) -> void:
	var was_dry: bool = _amount <= 0.02
	_amount = amount if amount > 0.02 else 0.0
	_storm = storm
	_indoors = indoors
	if _wet < 0.0:
		_wet = _amount
	if was_dry and _amount > 0.0:
		update_roofs()
	for curtain in _curtains:
		curtain.material_override.set_shader_parameter("color", tint)
	_show()


## Карта высот рисуется один раз. Построили дом или выросли вещи — снять заново.
func update_roofs() -> void:
	_roofs.position.y = 14.0 + (0.01 if _roofs.position.y <= 14.0 else 0.0)


func _show() -> void:
	var is_raining: bool = _amount > 0.0
	var detail: int = Graphics.values.detail
	_drops.emitting = is_raining
	_drops.visible = is_raining
	_splashes.visible = is_raining
	_roofs.visible = is_raining
	if is_raining:
		_drops.amount_ratio = clampf((0.25 + _amount * 0.75) * DROPS[detail], 0.05, 1.0)
	# Труба вокруг камеры шире комнаты, но в комнате её край всё же виден.
	_curtains[0].visible = is_raining and _indoors < 0.95
	_curtains[0].material_override.set_shader_parameter("amount", (0.08 + _amount * 0.16) * (1.0 - _indoors))
	_curtains[1].visible = is_raining and detail > 0
	_curtains[1].material_override.set_shader_parameter("amount", 0.06 + _amount * 0.14)
	_play(_sound, _amount * lerpf(0.55, 0.16, _indoors))
	_play(_roof_sound, _amount * _indoors * 0.6)


func _play(player: AudioStreamPlayer, volume: float) -> void:
	player.volume_db = linear_to_db(maxf(volume, 0.0001))
	if player.playing != (volume > 0.005):
		player.playing = volume > 0.005


func _process(delta: float) -> void:
	_wet = move_toward(_wet, minf(_amount * 1.8, 1.0), delta / (SOAK_TIME if _amount > 0.0 else DRY_TIME))
	_send(_wet, _amount)
	_strike(delta)
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null or _amount <= 0.0:
		_lens.visible = false
		return
	var eye: Vector3 = camera.global_position
	# Капли рождаются чуть впереди: сзади их всё равно не видно.
	var ahead := Vector3(-camera.global_basis.z.x, 0.0, -camera.global_basis.z.z) * 6.0
	_drops.global_position = eye + ahead + Vector3.UP * 10.0
	_splashes.global_position = eye
	for curtain in _curtains:
		curtain.global_position = Vector3(eye.x, eye.y + 4.0, eye.z)
	# Чем выше смотришь, тем больше воды на стекле. В здании стекло сухое.
	var up: float = smoothstep(-0.25, 0.6, -camera.global_basis.z.y)
	var water: float = _amount * (0.3 + up * 0.7) * (1.0 - _indoors) if Graphics.values.detail >= 2 and not Graphics.is_relieved else 0.0
	_lens.visible = water > 0.02
	if _lens.visible:
		_lens.material.set_shader_parameter("amount", water)
		_lens.material.set_shader_parameter("aspect", _lens.size.x / maxf(_lens.size.y, 1.0))


func _send(wet: float, rain: float) -> void:
	var now := Vector2(wet, rain).snappedf(0.004)
	if now != _sent:
		_sent = now
		RenderingServer.global_shader_parameter_set("style_wet", now.x)
		RenderingServer.global_shader_parameter_set("style_rain", now.y)


## Молния: одна мягкая вспышка с затуханием, гром приходит позже.
func _strike(delta: float) -> void:
	_flash_time += delta
	flash = exp(-_flash_time * 5.0) * (0.75 + 0.25 * cos(_flash_time * 40.0)) if _flash_time < 1.0 else 0.0
	if _amount <= 0.0:
		return
	_until_bolt -= delta
	if _until_bolt > 0.0:
		return
	var is_storm: bool = _storm > 0.3
	var pause: Vector2 = STORM_PAUSE if is_storm else CALM_PAUSE
	_until_bolt = randf_range(pause.x, pause.y)
	_flash_time = 0.0
	var camera: Camera3D = get_viewport().get_camera_3d()
	var ahead: float = atan2(-camera.global_basis.z.z, -camera.global_basis.z.x) if camera else 0.0
	bolt = Vector2(wrapf(ahead + randf_range(-1.1, 1.1), -PI, PI), randf() * 50.0)
	var player: AudioStreamPlayer = _thunder[0 if is_storm and randf() < 0.7 else 1]
	player.pitch_scale = randf_range(0.85, 1.1)
	var wait: Tween = create_tween()
	wait.tween_interval(randf_range(0.4, 1.4) if player == _thunder[0] else randf_range(1.6, 3.2))
	wait.tween_callback(player.play)
