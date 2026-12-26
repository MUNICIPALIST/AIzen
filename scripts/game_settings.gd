class_name GameSettings
extends RefCounted
## Настройки игрока. Хранятся в файле user://settings.cfg: у каждого
## компьютера свои, при обновлении игры не теряются.

const PATH: String = "user://settings.cfg"
const SECTION: String = "settings"

static var fullscreen: bool = false
static var vsync: bool = true
## Что писать сверху: 0 — ничего, 1 — FPS, 2 — ещё пинг и потери, 3 — всё.
static var stats: int = 0
## Трясти картинку при взрывах.
static var shake: bool = true
## Голос, который предупреждает о волнах и беде на базе.
static var voice: bool = true
## Насколько яркое светится вокруг себя: 0 — нет, 1 — сильно.
static var glow: float = 0.35
## Чёткость трёхмерной картинки: 0.5 — считаем вдвое меньше точек по ширине
## и высоте, FPS выше. Надписи и меню остаются чёткими.
static var render_scale: float = 1.0
## Громкость от 0 до 1.
static var volume: float = 1.0
## Громкость музыки, тоже от 0 до 1.
static var music_volume: float = 0.6
## Во сколько раз мышь быстрее обычной.
static var mouse_speed: float = 1.0
## Что выбрали в главном меню в прошлый раз.
static var last_mode: String = "defense"
static var last_team: int = -1
## Стиль карты (MapStyle) или «Меняется в бою».
static var map_style: int = StyleList.CHANGING
static var difficulty: int = Difficulty.NORMAL
## Как подписать героя для товарищей. Пусто — «Игрок 1».
static var nickname: String = ""
## Выбранный боец и вид каждого, см. HeroSkins.pack. У каждого свои цвета.
static var skin: int = HeroSkins.DEFAULT
static var looks: Array[int] = []
## Адреса серверов, которые игрок добавил сам.
static var servers: Array[String] = []
## Язык надписей: PhraseBook.RUSSIAN или PhraseBook.ENGLISH.
static var language: String = PhraseBook.RUSSIAN
## Какой ролик заставки игрок уже видел (Intro.PROMO_NUMBER).
static var promo_seen: int = 0


static func load_file() -> void:
	var file := ConfigFile.new()
	if file.load(PATH) != OK:
		language = PhraseBook.guess_language()
		return
	promo_seen = int(file.get_value(SECTION, "promo_seen", promo_seen))
	language = str(file.get_value(SECTION, "language", language))
	fullscreen = bool(file.get_value(SECTION, "fullscreen", fullscreen))
	vsync = bool(file.get_value(SECTION, "vsync", vsync))
	# До 0.23.0 был только счётчик FPS.
	stats = clampi(int(file.get_value(SECTION, "stats", 2 if bool(file.get_value(SECTION, "show_fps", false)) else 0)), 0, 3)
	shake = bool(file.get_value(SECTION, "shake", shake))
	voice = bool(file.get_value(SECTION, "voice", voice))
	render_scale = clampf(float(file.get_value(SECTION, "render_scale", render_scale)), 0.5, 1.0)
	glow = clampf(float(file.get_value(SECTION, "glow", glow)), 0.0, 1.0)
	HudLayout.load_from(file)
	volume = clampf(float(file.get_value(SECTION, "volume", volume)), 0.0, 1.0)
	music_volume = clampf(float(file.get_value(SECTION, "music_volume", music_volume)), 0.0, 1.0)
	mouse_speed = clampf(float(file.get_value(SECTION, "mouse_speed", mouse_speed)), 0.2, 3.0)
	last_mode = str(file.get_value(SECTION, "last_mode", last_mode))
	last_team = clampi(int(file.get_value(SECTION, "last_team", last_team)), -1, 3)
	servers.clear()
	var saved: Variant = file.get_value(SECTION, "servers", [])
	if saved is Array:
		for address: Variant in saved:
			servers.append(str(address))
	difficulty = clampi(int(file.get_value(SECTION, "difficulty", difficulty)), 0, Difficulty.LEVELS.size() - 1)
	# До 0.23.0 номер 4 значил «Меняется в бою», а на месте леса был город.
	var old_style: int = int(file.get_value(SECTION, "map_style", 4))
	map_style = clampi(int(file.get_value(SECTION, "style", StyleList.CHANGING if old_style >= 4 else old_style)), 0, StyleList.CHANGING)
	# Номера уровней поменялись в 0.16.1: старый выбор начинаем заново.
	if int(file.get_value("graphics", "set", 0)) < 2:
		Graphics.set_level(Graphics.DEFAULT_LEVEL)
		if file.has_section("graphics"):
			file.erase_section("graphics")
	Graphics.target_fps = maxi(int(file.get_value("graphics", "target_fps", Graphics.target_fps)), 0)
	for id: String in Graphics.OPTIONS:
		Graphics.set_option(id, int(file.get_value("graphics", id, Graphics.values[id])))
	if bool(file.get_value("graphics", "toaster", Toaster.is_needed())):
		Graphics.set_level(Graphics.TOASTER)
	skin = clampi(int(file.get_value(SECTION, "skin", skin)), 0, HeroSkins.LIST.size() - 1)
	var saved_looks: Variant = file.get_value(SECTION, "looks", [])
	looks.clear()
	for i in HeroSkins.LIST.size():
		var look: int = int(saved_looks[i]) if saved_looks is Array and i < saved_looks.size() else -1
		looks.append(HeroSkins.clean(look & ~7 | i) if look >= 0 else -1)
	nickname = Nickname.clean(str(file.get_value(SECTION, "nickname", nickname)))


## Как выглядит боец с этим номером. Минус один в списке — игрок его не менял.
static func get_look(index: int = skin) -> int:
	return looks[index] if index < looks.size() and looks[index] >= 0 else HeroSkins.get_default(index)


static func set_look(index: int, look: int) -> void:
	while looks.size() < HeroSkins.LIST.size():
		looks.append(-1)
	looks[index] = look


static func save_file() -> void:
	var file := ConfigFile.new()
	file.set_value(SECTION, "fullscreen", fullscreen)
	file.set_value(SECTION, "vsync", vsync)
	file.set_value(SECTION, "stats", stats)
	file.set_value(SECTION, "shake", shake)
	file.set_value(SECTION, "voice", voice)
	file.set_value(SECTION, "render_scale", render_scale)
	file.set_value(SECTION, "glow", glow)
	HudLayout.save(file)
	file.set_value(SECTION, "volume", volume)
	file.set_value(SECTION, "music_volume", music_volume)
	file.set_value(SECTION, "mouse_speed", mouse_speed)
	file.set_value(SECTION, "last_mode", last_mode)
	file.set_value(SECTION, "last_team", last_team)
	file.set_value(SECTION, "servers", servers)
	file.set_value(SECTION, "difficulty", difficulty)
	file.set_value(SECTION, "style", map_style)
	file.set_value(SECTION, "nickname", nickname)
	file.set_value(SECTION, "skin", skin)
	file.set_value(SECTION, "looks", looks)
	file.set_value(SECTION, "language", language)
	file.set_value(SECTION, "promo_seen", promo_seen)
	file.set_value("graphics", "set", 2)
	file.set_value("graphics", "toaster", Toaster.is_on)
	file.set_value("graphics", "target_fps", Graphics.target_fps)
	for id: String in Graphics.OPTIONS:
		file.set_value("graphics", id, Graphics.values[id])
	file.save(PATH)


## Применяет настройки к окну и звуку. FPS и мышь читают их сами.
static func apply(window: Window) -> void:
	Graphics.apply(window)
	AudioServer.set_bus_volume_db(0, linear_to_db(volume))
	AudioServer.set_bus_mute(0, is_zero_approx(volume))
	var music: int = AudioServer.get_bus_index("Music")
	AudioServer.set_bus_volume_db(music, linear_to_db(music_volume))
	AudioServer.set_bus_mute(music, is_zero_approx(music_volume))
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED)
	# Когда игра запущена внутри редактора Godot, размером окна управляет он.
	if Engine.is_embedded_in_editor():
		return
	var is_full: bool = window.mode in [Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN]
	if fullscreen and not is_full:
		window.mode = Window.MODE_FULLSCREEN
	elif not fullscreen and is_full:
		window.mode = Window.MODE_WINDOWED
