class_name LoadingScreen
extends ColorRect
## Экран загрузки. Живёт в Overlay, поэтому не пропадает вместе с меню:
## закрывает картинку, пока мир не собран до конца, а потом уезжает под углом
## букв логотипа. Кто строит часть карты, на это время входит в группу PART.

const PART: StringName = &"loading_part"
## Мир готов, если столько кадров подряд прошли без рывка.
const SMOOTH_FRAMES: int = 10
const SMOOTH_TIME: float = 0.05
## Дольше этого после загрузки не ждём, что бы ни случилось.
const LONGEST: float = 15.0
const OPEN_TIME: float = 0.45
## Какую долю полоски занимает чтение файлов. Остальное — сборка мира.
const FILES_SHARE: float = 0.75

const TIPS: Array[String] = [
	"Попадание в голову убивает сразу. У шагателя и босса это слабое место.",
	"Присядь (Ctrl) перед выстрелом: разброс станет меньше.",
	"Красная бочка ранит всех рядом. Подпусти врагов ближе и стреляй.",
	"На верстаке (F) можно поставить прицел до ×8.",
	"Мортира не бьёт дронов: рядом нужен пулемёт.",
	"Крио замедляет врагов, и другие башни успевают больше.",
	"Прыгни к стене и держи вперёд: герой ухватится за край и залезет.",
	"Рисунок отдачи у каждой пушки свой и всегда одинаковый. Он виден на верстаке (F).",
	"Подрывник бежит прямо на тебя. Собьёшь его в толпе — взорвутся все.",
	"Красный круг на земле? Сейчас туда упадёт снаряд, отбегай.",
	"Щит реактора продаётся в магазине (B) и защищает всех, кто стоит внутри.",
	"Каждый день три новых задания. Они на кнопке с твоим уровнем в главном меню.",
	"Мало здоровья? Встань на зелёную ремонтную станцию.",
]

static var main: LoadingScreen

## Уровень уже на сцене, ждём, пока он соберётся.
var _is_building: bool = false
var _time: float = 0.0
var _smooth: int = 0
var _tween: Tween


func _ready() -> void:
	main = self
	hide()


## Показать сразу. Зови до загрузки уровня.
func open(title: String = "Загрузка") -> void:
	if _tween:
		_tween.kill()
	_is_building = false
	(material as ShaderMaterial).set_shader_parameter("cover", 1.0)
	$Content.modulate.a = 1.0
	%LoadingLabel.text = title
	%Tip.text = TIPS.pick_random()
	%LoadingBar.value = 0.0
	show()


func close() -> void:
	_is_building = false
	hide()


## Насколько прочитаны файлы уровня, от 0 до 1.
func set_progress(part: float) -> void:
	%LoadingBar.value = maxf(%LoadingBar.value, part * FILES_SHARE)


## Уровень появился на сцене: держим экран, пока он не готов.
func watch_level() -> void:
	if not visible or (_tween and _tween.is_running()):
		open()
	_is_building = true
	_time = 0.0
	_smooth = 0


func _process(delta: float) -> void:
	if not _is_building:
		return
	_time += delta
	%LoadingBar.value = lerpf(%LoadingBar.value, 1.0, 1.0 - exp(-1.5 * minf(delta, 0.1)))
	_smooth = _smooth + 1 if delta < SMOOTH_TIME and _is_world_ready() else 0
	if _smooth < SMOOTH_FRAMES and _time < LONGEST:
		return
	_is_building = false
	%LoadingBar.value = 1.0
	_tween = create_tween()
	_tween.tween_property($Content, "modulate:a", 0.0, 0.12)
	_tween.tween_method(func(value: float) -> void: (material as ShaderMaterial).set_shader_parameter("cover", value), 1.0, 0.0, OPEN_TIME).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_CUBIC)
	_tween.tween_callback(hide)


## Все части карты построены, и герой уже стоит на месте.
func _is_world_ready() -> bool:
	return get_tree().get_nodes_in_group(PART).is_empty() and Player.find_local(get_tree()) != null
