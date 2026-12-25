class_name Graphics
extends RefCounted
## Качество картинки. Четыре готовых уровня, и каждую часть можно
## настроить отдельно. Что сколько стоит, замерено на GTX 1070 в 2560x1440.

## Ни один из готовых уровней: игрок выбрал сам.
const CUSTOM: int = 4
const LEVEL_NAMES: Array[String] = ["Низкое", "Среднее", "Высокое", "Ультра", "Своё", "Тостер"]
## Картинка для компьютера без видеокарты, см. Toaster.
const TOASTER: int = 5
const DEFAULT_LEVEL: int = 2
## Что можно менять: подпись и варианты от лёгкого к тяжёлому.
const OPTIONS: Dictionary[String, Array] = {
	"shadows": ["Тени", ["Простые", "Обычные", "Чёткие", "И от фонарей"]],
	"occlusion": ["Мягкие тени в углах", ["Нет", "Есть", "Лучшие", "С отсветами"]],
	"shafts": ["Лучи света в дымке", ["Нет", "Есть", "Густые"]],
	"reflections": ["Отражения", ["Только небо", "Всё вокруг"]],
	"smoothing": ["Гладкие края", ["Нет", "Лёгкие", "Хорошие", "Лучшие"]],
	"detail": ["Мелочи на карте", ["Мало", "Обычно", "Много", "Очень много"]],
}
const LEVELS: Array[Dictionary] = [
	{"shadows": 0, "occlusion": 0, "shafts": 0, "reflections": 0, "smoothing": 1, "detail": 0},
	{"shadows": 1, "occlusion": 0, "shafts": 1, "reflections": 0, "smoothing": 2, "detail": 1},
	{"shadows": 2, "occlusion": 1, "shafts": 1, "reflections": 0, "smoothing": 2, "detail": 2},
	{"shadows": 3, "occlusion": 2, "shafts": 2, "reflections": 1, "smoothing": 2, "detail": 3},
]
## Чёткость трёхмерной картинки для каждого уровня.
const SCALES: Array[float] = [0.6, 0.8, 0.85, 1.0]
## Какой FPS держать. Ноль — не следить.
const TARGETS: Array[int] = [0, 60, 90, 120, 144, 165, 180]
## Мельче этого картинку не делаем: станет мыльной.
const MIN_SCALE: float = 0.6
## Во сколько раз дальше видно камни, хлам и кабели.
const DETAIL_RANGE: Array[float] = [0.4, 0.8, 1.0, 1.7]
## Сколько снежинок в воздухе.
const SNOW_AMOUNT: Array[float] = [0.3, 0.8, 1.2, 2.0]
## Сколько луж замёрзло на дорогах.
const ICE_AMOUNT: Array[float] = [0.0, 0.35, 0.5, 1.0]
## До какого расстояния светят фонари.
const LAMP_RANGE: Array[float] = [18.0, 26.0, 34.0, 48.0]

static var values: Dictionary = LEVELS[DEFAULT_LEVEL].duplicate()
static var target_fps: int = 90
## Насколько игра сама уменьшила чёткость, чтобы удержать FPS.
static var auto_part: float = 1.0
## Кадров совсем мало: до конца боя тяжёлые эффекты выключены.
static var is_relieved: bool = false


## Качество части с учётом того, что игра могла её временно упростить.
static func get_now(id: String) -> int:
	if is_relieved:
		return mini(values[id], {"shadows": 1, "occlusion": 0, "shafts": 0, "reflections": 0}.get(id, 3))
	return values[id]


## Какой готовый уровень сейчас включён, или CUSTOM.
static func get_level() -> int:
	if Toaster.is_on:
		return TOASTER
	var index: int = LEVELS.find(values)
	return index if index >= 0 else CUSTOM


static func set_level(level: int) -> void:
	Toaster.is_on = level == TOASTER
	if Toaster.is_on:
		values = LEVELS[0].duplicate()
		values.smoothing = 0
		auto_part = 1.0
	if level < LEVELS.size():
		values = LEVELS[level].duplicate()
		GameSettings.render_scale = SCALES[level]
		auto_part = 1.0
	is_relieved = false


static func set_option(id: String, value: int) -> void:
	is_relieved = false
	values[id] = clampi(value, 0, OPTIONS[id][1].size() - 1)


static func apply_scale(window: Window) -> void:
	# «Тостер» рисует всё окно мелким и растягивает готовую картинку.
	window.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT if Toaster.is_on else Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	if Toaster.is_on:
		window.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
		window.scaling_3d_scale = clampf(Toaster.LINES / maxf(window.get_visible_rect().size.y, 1.0), 0.1, 1.0)
		return
	window.scaling_3d_scale = clampf(GameSettings.render_scale * auto_part, MIN_SCALE, 1.0)
	# Картинку, посчитанную мельче экрана, FSR увеличивает чётче обычного.
	window.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if window.scaling_3d_scale < 0.99 else Viewport.SCALING_3D_MODE_BILINEAR
	window.fsr_sharpness = 0.0
	# Текстуры берём чуть подробнее, чем просит уменьшенная картинка.
	window.texture_mipmap_bias = [-0.2, -0.4, -0.5, -0.5][values.detail]


static func apply(window: Window) -> void:
	apply_scale(window)
	var shadows: int = get_now("shadows")
	RenderingServer.directional_shadow_atlas_set_size([2048, 4096, 4096, 4096][shadows], true)
	RenderingServer.directional_soft_shadow_filter_set_quality([1, 2, 2, 3][shadows])
	RenderingServer.positional_soft_shadow_filter_set_quality([1, 2, 2, 2][shadows])
	window.positional_shadow_atlas_size = [1024, 2048, 2048, 4096][shadows]
	var smoothing: int = values.smoothing
	window.screen_space_aa = [Viewport.SCREEN_SPACE_AA_DISABLED, Viewport.SCREEN_SPACE_AA_FXAA, Viewport.SCREEN_SPACE_AA_SMAA, Viewport.SCREEN_SPACE_AA_SMAA][smoothing]
	window.msaa_3d = Viewport.MSAA_2X if smoothing == 3 else Viewport.MSAA_DISABLED
	window.mesh_lod_threshold = Toaster.COARSE if Toaster.is_on else [4.0, 2.0, 1.5, 1.0][values.detail]
	window.anisotropic_filtering_level = [Viewport.ANISOTROPY_2X, Viewport.ANISOTROPY_4X, Viewport.ANISOTROPY_8X, Viewport.ANISOTROPY_16X][values.detail]
	var quality: int = maxi(int(get_now("occlusion")) - 1, 0)
	RenderingServer.environment_set_ssao_quality([RenderingServer.ENV_SSAO_QUALITY_LOW, RenderingServer.ENV_SSAO_QUALITY_MEDIUM, RenderingServer.ENV_SSAO_QUALITY_MEDIUM][quality], true, 0.5, 2, 45.0, 120.0)
	RenderingServer.environment_set_ssil_quality(RenderingServer.ENV_SSIL_QUALITY_LOW, true, 0.5, 3, 45.0, 120.0)
	if get_now("shafts") == 2:
		RenderingServer.environment_set_volumetric_fog_volume_size(96, 64)
	else:
		RenderingServer.environment_set_volumetric_fog_volume_size(64, 56)
	var tree: SceneTree = window.get_tree()
	if tree and tree.current_scene:
		for world: WorldEnvironment in tree.current_scene.find_children("*", "WorldEnvironment", true, false):
			apply_world(world)
		tree.call_group("graphics_listener", "refresh_graphics")


## Настраивает свет одного уровня. Меню без уровня это не касается.
static func apply_world(world: WorldEnvironment) -> void:
	var environment: Environment = world.environment
	if environment == null:
		return
	if Toaster.is_on:
		Toaster.strip_world(world)
		return
	environment.ssao_enabled = get_now("occlusion") > 0
	environment.ssao_radius = 1.5
	environment.ssao_intensity = 3.0
	environment.ssao_power = 1.7
	environment.ssao_light_affect = 0.12
	environment.ssil_enabled = get_now("occlusion") == 3
	environment.ssil_radius = 4.0
	environment.ssil_intensity = 0.8
	environment.ssr_enabled = get_now("reflections") > 0
	environment.ssr_max_steps = 48
	environment.ssr_fade_in = 0.1
	environment.ssr_fade_out = 1.5
	# Светится только по-настоящему яркое: лампы, лазеры, но не снег и не песок.
	environment.glow_enabled = GameSettings.glow > 0.01
	environment.glow_intensity = GameSettings.glow * 0.9
	environment.glow_hdr_threshold = 1.6
	environment.glow_hdr_luminance_cap = 5.0
	environment.volumetric_fog_enabled = get_now("shafts") > 0
	# Густоту в обороне потом уточняет погода.
	environment.volumetric_fog_density = 0.008


static func get_detail_range() -> float:
	return DETAIL_RANGE[values.detail]


## Солнце и фонари: у каждого уровня свои тени и своя дальность.
static func apply_lights(sun: DirectionalLight3D, lamps: Array[Node]) -> void:
	if Toaster.is_on:
		return
	var shadows: int = get_now("shadows")
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL if shadows == 0 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = [38.0, 70.0, 80.0, 110.0][shadows]
	var reach: float = LAMP_RANGE[values.detail]
	for lamp: Light3D in lamps:
		lamp.distance_fade_enabled = true
		lamp.distance_fade_begin = reach
		lamp.distance_fade_length = 10.0
		lamp.distance_fade_shadow = 20.0
		lamp.shadow_enabled = shadows == 3
		# В густой дымке вокруг фонарей видно сияние.
		lamp.light_volumetric_fog_energy = 2.2 if get_now("shafts") == 2 else 1.0
		if lamp is OmniLight3D:
			lamp.omni_shadow_mode = OmniLight3D.SHADOW_DUAL_PARABOLOID
