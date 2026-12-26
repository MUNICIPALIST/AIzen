class_name Weather
extends Node3D
## Время суток и погода. Каждая волна идёт в своё время: утро, день, закат,
## сумерки. Метель и затмение приходят вместе с условием волны (WaveTwist).
## Всё меняется плавно, за несколько секунд.

## Как быстро одно время сменяет другое.
const CHANGE_TIME: float = 7.0
## Солнце: цвет, сила. Небо: верх, середина, горизонт. Туман: цвет, густота.
## ambient — общий свет, snow — доля снежинок, gale — сила метели.
const LOOKS: Dictionary[String, Dictionary] = {
	"morning": {
		"sun": Color(1.0, 0.76, 0.54), "power": 2.3, "ambient": 0.5, "fog": Color(0.66, 0.74, 0.86), "mist": 0.0075,
		"zenith": Color(0.12, 0.24, 0.46), "middle": Color(0.42, 0.56, 0.74), "glow": Color(1.0, 0.62, 0.38), "snow": 0.45, "gale": 0.0,
	},
	"day": {
		"sun": Color(1.0, 0.94, 0.84), "power": 2.7, "ambient": 0.62, "fog": Color(0.72, 0.82, 0.93), "mist": 0.005,
		"zenith": Color(0.11, 0.3, 0.62), "middle": Color(0.5, 0.69, 0.88), "glow": Color(0.86, 0.9, 0.96), "snow": 0.25, "gale": 0.0,
	},
	"sunset": {
		"sun": Color(1.0, 0.6, 0.34), "power": 2.5, "ambient": 0.46, "fog": Color(0.6, 0.5, 0.54), "mist": 0.009,
		"zenith": Color(0.1, 0.15, 0.34), "middle": Color(0.42, 0.38, 0.5), "glow": Color(1.0, 0.46, 0.2), "snow": 0.4, "gale": 0.0,
	},
	"dusk": {
		"sun": Color(0.55, 0.62, 1.0), "power": 1.1, "ambient": 0.42, "fog": Color(0.28, 0.34, 0.52), "mist": 0.011,
		"zenith": Color(0.03, 0.05, 0.15), "middle": Color(0.14, 0.2, 0.38), "glow": Color(0.5, 0.32, 0.42), "snow": 0.6, "gale": 0.0,
	},
	"night": {
		"sun": Color(0.42, 0.55, 1.0), "power": 0.45, "ambient": 0.22, "fog": Color(0.08, 0.1, 0.19), "mist": 0.018,
		"zenith": Color(0.008, 0.012, 0.04), "middle": Color(0.03, 0.05, 0.12), "glow": Color(0.1, 0.13, 0.28), "snow": 0.5, "gale": 0.0,
	},
	"blizzard": {
		"sun": Color(0.8, 0.88, 1.0), "power": 0.7, "ambient": 0.75, "fog": Color(0.66, 0.74, 0.83), "mist": 0.042,
		"zenith": Color(0.38, 0.45, 0.54), "middle": Color(0.55, 0.63, 0.72), "glow": Color(0.62, 0.68, 0.76), "snow": 1.0, "gale": 1.0,
	},
	"boss": {
		"sun": Color(1.0, 0.66, 0.5), "power": 1.7, "ambient": 0.42, "fog": Color(0.2, 0.2, 0.27), "mist": 0.012,
		"zenith": Color(0.03, 0.035, 0.07), "middle": Color(0.14, 0.13, 0.2), "glow": Color(1.0, 0.24, 0.1), "snow": 0.7, "gale": 0.35,
	},
}
const HOURS: Array[String] = ["morning", "day", "sunset", "dusk"]

@export var waves: WaveManager
@export var environment: WorldEnvironment
@export var sun: DirectionalLight3D
@export var snowfall: GPUParticles3D
@export var wind: AudioStreamPlayer
## Стиль карты: у каждого свой свет, своё небо и своя буря.
@export var style: MapStyle

var look_name: String = "morning"

var _style: int = -1
var _now: Dictionary = {}
var _from: Dictionary = {}
var _part: float = 1.0
var _wind_volume: float = 0.0
var _boss_seen: bool = false
## Насколько сейчас светло от молнии.
var _flash: float = 0.0

@onready var _gale: GPUParticles3D = $Gale
@onready var _rain: Rain = $Rain
## Кадров до пробного взрыва, см. Blast.warm_up.
var _warm: int = 8
## Командир смотрит сверху, через всю дымку: для него она реже.
var _haze: float = 1.0
## 1 — камера под крышей: ни снега, ни дождя, и ветер глуше.
var _indoors: float = 0.0
var _flake: StandardMaterial3D
var _streak: StandardMaterial3D
@onready var _sky: ShaderMaterial = environment.environment.sky.sky_material


func _ready() -> void:
	if Network.mode == Network.Mode.SERVER:
		set_process(false)
		queue_free()
		return
	if Toaster.is_on:
		# В «Тостере» погоды нет. Включится, если игрок сменит качество.
		process_mode = Node.PROCESS_MODE_DISABLED
		add_to_group("toaster_asleep")
		return
	_start()


func wake_up() -> void:
	remove_from_group("toaster_asleep")
	process_mode = Node.PROCESS_MODE_INHERIT
	_start()


func _start() -> void:
	if wind:
		_wind_volume = wind.volume_db
	add_to_group("graphics_listener")
	Graphics.apply_world(environment)
	# Плёночные цвета: яркое не выгорает в белое пятно, тени глубже.
	var world: Environment = environment.environment
	world.tonemap_mode = Environment.TONE_MAPPER_AGX
	world.tonemap_exposure = 1.18
	world.adjustment_enabled = true
	world.adjustment_contrast = 1.18
	world.adjustment_saturation = 1.12
	_flake = (snowfall.draw_pass_1 as QuadMesh).material
	_streak = (_gale.draw_pass_1 as QuadMesh).material
	look_name = _choose()
	_style = style.style
	_now = MapStyle.get_look(_style, look_name)
	refresh_graphics()


## Игрок сменил качество картинки.
func refresh_graphics() -> void:
	var lamps: Array[Node] = []
	for root: String in ["Decor", "Crystals", "Gadgets"]:
		if get_parent().has_node(root):
			lamps.append_array(get_parent().get_node(root).find_children("*", "Light3D", true, false))
	Graphics.apply_lights(sun, lamps)
	_apply()


func _process(delta: float) -> void:
	var wanted: String = _choose()
	if wanted != look_name or style.style != _style:
		look_name = wanted
		_style = style.style
		_from = _now.duplicate()
		_part = 0.0
	if _part < 1.0:
		_part = minf(_part + delta / CHANGE_TIME, 1.0)
		var weight: float = smoothstep(0.0, 1.0, _part)
		var look: Dictionary = MapStyle.get_look(_style, look_name)
		for id: String in _now:
			_now[id] = lerp(_from[id], look[id], weight)
		_apply()
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera:
		_shelter(camera.global_position, delta)
		var haze: float = lerpf(1.0, 0.22, smoothstep(14.0, 60.0, camera.global_position.y))
		if absf(haze - _haze) > 0.01:
			_haze = haze
			_apply()
		if _warm > 0:
			_warm -= 1
			if _warm == 0:
				Blast.warm_up(get_tree(), camera.global_position - camera.global_basis.z * 3.0)
	if camera and _gale.emitting:
		_gale.global_position = camera.global_position
	if _rain.flash != _flash:
		_flash = _rain.flash
		_light_up()


## Снег идёт только вокруг камеры, а под крышей его нет.
func _shelter(point: Vector3, delta: float) -> void:
	if Network.is_round():
		snowfall.global_position = Vector3(point.x, maxf(point.y, 0.0) + 15.0, point.z)
	var is_inside: bool = Building.covers(get_tree(), point)
	var before: float = _indoors
	_indoors = move_toward(_indoors, float(is_inside), delta * 2.0)
	if before != _indoors:
		_apply()


func _choose() -> String:
	if not Network.is_bases and waves is DefenseWaves:
		if get_tree().get_nodes_in_group("enemies").any(func(robot: Robot) -> bool: return robot is Boss):
			return "boss"
		match waves.twist:
			WaveTwist.Kind.BLIZZARD:
				return "blizzard"
			WaveTwist.Kind.NIGHT:
				return "night"
		return HOURS[maxi(waves.wave - 1, 0) % HOURS.size()]
	# В «Двух базах» время идёт само: четыре времени суток за бой.
	return HOURS[int(waves.fight_time / 150.0) % HOURS.size()]


## Молния освещает и карту, и небо.
func _light_up() -> void:
	sun.light_energy = _now.power * 1.2 + _flash * 1.6
	environment.environment.ambient_light_energy = _now.ambient * 0.85 + _flash * 0.9
	_sky.set_shader_parameter("lightning", _flash)
	_sky.set_shader_parameter("bolt", _rain.bolt)


func _apply() -> void:
	var world: Environment = environment.environment
	sun.light_color = _now.sun
	_light_up()
	world.fog_light_color = _now.fog
	world.fog_sun_scatter = 0.05
	# С лучами света часть дымки становится объёмной: обычной нужно меньше.
	var has_shafts: bool = world.volumetric_fog_enabled
	world.fog_density = _now.mist * _haze * (lerpf(0.55, 1.0, _now.gale) if has_shafts else 1.0)
	world.volumetric_fog_density = (0.004 + _now.mist * 0.4) * _haze * (1.5 if Graphics.values.shafts == 2 else 1.0)
	world.volumetric_fog_albedo = (_now.fog as Color).lightened(0.4)
	# Большое число собирает весь свет дымки вокруг солнца, и оно слепит.
	world.volumetric_fog_anisotropy = 0.2
	world.volumetric_fog_length = 80.0
	world.volumetric_fog_ambient_inject = 0.35
	world.volumetric_fog_sky_affect = 0.25
	sun.light_volumetric_fog_energy = 0.6
	# В метель небо тоже тонет в снегу.
	world.fog_sky_affect = _now.gale * 0.85
	for id: String in ["zenith", "middle", "glow"]:
		_sky.set_shader_parameter(id, _now[id])
	_sky.set_shader_parameter("mountains", _now.middle.darkened(0.2))
	_sky.set_shader_parameter("clouds", (_now.fog as Color).lightened(0.35 * clampf(_now.power, 0.0, 1.0)))
	for id: String in ["mesas", "alien", "lava", "smoke"]:
		_sky.set_shader_parameter(id, _now[id])
	# Одни и те же хлопья — снег, пепел или пыль: меняется только цвет.
	_flake.albedo_color = Color(_now.dust, 0.8)
	_streak.albedo_color = Color((_now.dust as Color).lerp(Color(0.92, 0.96, 1.0), 0.15), 0.55)
	_rain.pour(_now.rain, _now.gale, _indoors, (_now.fog as Color).lightened(0.45))
	snowfall.visible = _now.flakes > 0.02 and _indoors < 0.5
	snowfall.amount_ratio = minf(_now.flakes * Graphics.SNOW_AMOUNT[Graphics.values.detail], 1.0)
	snowfall.speed_scale = 1.0 + _now.gale * 2.2
	_gale.emitting = _now.gale > 0.05
	_gale.visible = _indoors < 0.5
	_gale.amount_ratio = clampf(_now.gale, 0.05, 1.0)
	if wind:
		wind.volume_db = _wind_volume + _now.gale * 9.0 - _indoors * 10.0
		wind.pitch_scale = 1.0 + _now.gale * 0.25
