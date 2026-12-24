class_name GameSettings
extends RefCounted
## Настройки игрока. Хранятся в файле user://settings.cfg: у каждого
## компьютера свои, при обновлении игры не теряются.

const PATH: String = "user://settings.cfg"
const SECTION: String = "settings"

static var fullscreen: bool = false
static var vsync: bool = true
static var show_fps: bool = false
## Громкость от 0 до 1.
static var volume: float = 1.0
## Во сколько раз мышь быстрее обычной.
static var mouse_speed: float = 1.0


static func load_file() -> void:
	var file := ConfigFile.new()
	if file.load(PATH) != OK:
		return
	fullscreen = bool(file.get_value(SECTION, "fullscreen", fullscreen))
	vsync = bool(file.get_value(SECTION, "vsync", vsync))
	show_fps = bool(file.get_value(SECTION, "show_fps", show_fps))
	volume = clampf(float(file.get_value(SECTION, "volume", volume)), 0.0, 1.0)
	mouse_speed = clampf(float(file.get_value(SECTION, "mouse_speed", mouse_speed)), 0.2, 3.0)


static func save_file() -> void:
	var file := ConfigFile.new()
	file.set_value(SECTION, "fullscreen", fullscreen)
	file.set_value(SECTION, "vsync", vsync)
	file.set_value(SECTION, "show_fps", show_fps)
	file.set_value(SECTION, "volume", volume)
	file.set_value(SECTION, "mouse_speed", mouse_speed)
	file.save(PATH)


## Применяет настройки к окну и звуку. FPS и мышь читают их сами.
static func apply(window: Window) -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(volume))
	AudioServer.set_bus_mute(0, is_zero_approx(volume))
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED)
	# Когда игра запущена внутри редактора Godot, размером окна управляет он.
	if Engine.is_embedded_in_editor():
		return
	var is_full: bool = window.mode in [Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN]
	if fullscreen and not is_full:
		window.mode = Window.MODE_FULLSCREEN
	elif not fullscreen and is_full:
		window.mode = Window.MODE_WINDOWED
