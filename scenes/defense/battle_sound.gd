class_name BattleSound
extends AudioStreamPlayer
## Музыка и голос боя. В передышке музыка звучит глухо, как из-за стены,
## с волной раскрывается, а под титана играет своя мелодия.
## Ещё этот узел слышит, где герой: под крышей у выстрелов появляется эхо.

const BOSS_TRACK: AudioStream = preload("res://assets/audio/music_boss.wav")
## Ниже этой частоты музыка слышна в передышке, Гц.
const QUIET_CUTOFF: float = 650.0
const OPEN_CUTOFF: float = 18000.0
## Те же фразы для английского диктора: русский есть не в каждой Windows.
const ENGLISH: Dictionary[String, String] = {
	"Победа. База спасена": "Victory. The base is safe",
	"База потеряна": "The base is lost",
	"Щит пробит!": "Shield is down!",
	"База гибнет!": "Base critical!",
	"База повреждена наполовину": "Base at half strength",
	"База под ударом": "The base is under attack",
}
## Между фразами голоса, секунд.
const VOICE_GAP: float = 5.0

@export var waves: DefenseWaves

## Напряжение боя от 0 до 1.
var tension: float = 0.0

var _volume: float
var _boss_mix: float = 0.0
var _boss_player: AudioStreamPlayer
var _filter: AudioEffectLowPassFilter
var _echo: AudioEffectReverb
var _tick: float = 0.0
var _is_under_roof: bool = false
var _voice: String = ""
var _is_russian: bool = true
var _voice_wait: float = 0.0
var _last_health: int = 0
var _said: Dictionary[String, bool] = {}


func _ready() -> void:
	if Network.mode == Network.Mode.SERVER:
		set_process(false)
		return
	_volume = volume_db
	_filter = AudioServer.get_bus_effect(AudioServer.get_bus_index("Music"), 0) as AudioEffectLowPassFilter
	_echo = AudioServer.get_bus_effect(AudioServer.get_bus_index("SFX"), 0) as AudioEffectReverb
	_boss_player = AudioStreamPlayer.new()
	_boss_player.stream = BOSS_TRACK
	_boss_player.bus = &"Music"
	_boss_player.volume_db = -80.0
	add_child(_boss_player)
	# Голос — обычный диктор Windows. Нет русского — говорит английский.
	if ProjectSettings.get_setting("audio/general/text_to_speech", false):
		var voices: PackedStringArray = DisplayServer.tts_get_voices_for_language("ru")
		_is_russian = not voices.is_empty()
		if voices.is_empty():
			voices = DisplayServer.tts_get_voices_for_language("en")
		if voices:
			_voice = voices[0]
	waves.wave_started.connect(_on_wave_started)
	waves.match_restarted.connect(func() -> void: _said.clear())
	waves.all_waves_cleared.connect(say.bind("Победа. База спасена", true))
	waves.team_defeated.connect(say.bind("База потеряна", true))


func _exit_tree() -> void:
	# Эффекты общие на всю игру: в меню музыка должна звучать чисто.
	if _filter:
		_filter.cutoff_hz = OPEN_CUTOFF
	if _echo:
		_echo.wet = 0.0
	if _voice:
		DisplayServer.tts_stop()


func _process(delta: float) -> void:
	_voice_wait -= delta
	_tick -= delta
	if _tick <= 0.0:
		_tick = 0.25
		_look_around()
	var weight: float = 1.0 - exp(-1.2 * delta)
	var is_boss: bool = _has_boss()
	_boss_mix = move_toward(_boss_mix, float(is_boss), delta / 2.5)
	if is_boss and not _boss_player.playing:
		_boss_player.play()
	elif not is_boss and _boss_mix <= 0.0 and _boss_player.playing:
		_boss_player.stop()
	volume_db = linear_to_db(maxf(db_to_linear(_volume - 5.0 + 6.0 * tension) * cos(_boss_mix * PI / 2.0), 0.0001))
	_boss_player.volume_db = linear_to_db(maxf(db_to_linear(_volume + 2.0) * sin(_boss_mix * PI / 2.0), 0.0001))
	if _filter:
		var open: float = maxf(smoothstep(0.0, 0.45, tension), _boss_mix)
		_filter.cutoff_hz = lerpf(_filter.cutoff_hz, QUIET_CUTOFF * pow(OPEN_CUTOFF / QUIET_CUTOFF, open), weight)
	if _echo:
		_echo.wet = lerpf(_echo.wet, 0.24 if _is_under_roof else 0.04, weight * 3.0)
		_echo.room_size = lerpf(_echo.room_size, 0.42 if _is_under_roof else 0.85, weight * 3.0)


func _has_boss() -> bool:
	return get_tree().get_nodes_in_group("enemies").any(func(robot: Robot) -> bool: return robot is Boss and robot.health.is_alive())


## Четыре раза в секунду: сколько врагов рядом, цела ли база, есть ли крыша.
func _look_around() -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return
	var team: int = waves.get_team()
	var core: Structure = waves.get_core(team)
	var crowd: float = 0.0
	for robot: Robot in get_tree().get_nodes_in_group("enemies"):
		if robot.team != team and robot.health.is_alive():
			crowd += 0.045 + 0.07 * clampf(1.0 - robot.global_position.distance_to(core.global_position) / 30.0, 0.0, 1.0)
	var part: float = float(core.health.current) / core.health.maximum
	var goal: float = clampf(crowd + (0.25 if crowd > 0.0 else 0.0) + (1.0 - part) * 0.25, 0.0, 1.0)
	if waves.is_preparing() or waves.outcome != WaveManager.Outcome.NONE:
		goal = 0.0
	tension = lerpf(tension, goal, 0.12)
	var from: Vector3 = camera.global_position
	var query := PhysicsRayQueryParameters3D.create(from, from + Vector3.UP * 7.0, 1)
	_is_under_roof = not get_world_hit(query).is_empty()
	_watch_core(core, part)


func get_world_hit(query: PhysicsRayQueryParameters3D) -> Dictionary:
	return get_viewport().world_3d.direct_space_state.intersect_ray(query)


func _watch_core(core: Structure, part: float) -> void:
	var guard: CoreGuard = core.guard
	if guard and guard.levels.shield > 0:
		if guard.dome.power <= 0:
			_say_once("shield", "Щит пробит!")
		elif guard.dome.power >= guard.dome.max_power:
			_said.erase("shield")
	if core.health.current < _last_health:
		if part <= 0.25:
			_say_once("core25", "База гибнет!", true)
		elif part <= 0.5:
			_say_once("core50", "База повреждена наполовину")
		else:
			_say_once("core", "База под ударом")
	_last_health = core.health.current


func _on_wave_started(_number: int, total: int) -> void:
	_said.erase("core")
	if total > 0:
		var title: String = WaveTwist.KINDS[waves.twist].title
		say("Волна %d%s" % [waves.wave, ". " + title if title else ""] if _is_russian else "Wave %d. %s" % [waves.wave, WaveTwist.Kind.find_key(waves.twist).to_lower() if title else "Get ready"], true)


func _say_once(id: String, text: String, is_urgent: bool = false) -> void:
	if not _said.get(id, false):
		_said[id] = true
		say(text, is_urgent)


## Говорит вслух. Срочное перебивает, остальное ждёт тишины и пропадает.
func say(text: String, is_urgent: bool = false) -> void:
	if _voice.is_empty() or not GameSettings.voice or GameSettings.volume <= 0.0 or (_voice_wait > 0.0 and not is_urgent):
		return
	_voice_wait = VOICE_GAP
	DisplayServer.tts_speak(text if _is_russian else ENGLISH.get(text, text), _voice, roundi(70.0 * GameSettings.volume), 0.9, 1.1, 0, true)
