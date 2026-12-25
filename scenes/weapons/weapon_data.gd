class_name WeaponData
extends Resource
## Описание оружия: всё, чем одна пушка отличается от другой.
## Файлы лежат в scenes/weapons/data, их можно открыть и менять в «Инспекторе».

@export var title: String = "Бластер"
@export var hint: String = ""
## Цена в магазине обороны.
@export var price: int = 0

@export_group("Стрельба")
@export var damage: int = 1
@export var fire_interval: float = 0.16
@export var max_range: float = 100.0
## Сколько лучей за один выстрел.
@export var pellets: int = 1
## Во сколько раз обвесы увеличили урон.
@export var damage_factor: float = 1.0
## Во сколько раз больнее попадание в голову. Ноль — смерть с одного выстрела.
@export var head_factor: float = 0.0
## Дальше первого расстояния урон слабеет, после второго остаётся эта доля.
@export var falloff_start: float = 60.0
@export var falloff_end: float = 100.0
@export var falloff_min: float = 1.0
## Разброс в градусах: с бедра и с прицелом.
@export var spread: float = 0.0
@export var aim_spread: float = 0.0
## Сколько выстрелов подряд за одно нажатие и пауза между ними.
@export var burst: int = 1
@export var burst_interval: float = 0.07
## Радиус взрыва в точке попадания. Ноль — не взрывается.
@export var blast_radius: float = 0.0
## Во сколько раз взрыв больнее стенам и вещам на карте, чем врагам.
@export var ruin: float = 5.0
## Чем стреляет: лучом или снарядом, который летит и взрывается.
@export_enum("Луч", "Ракета", "Граната") var shell: int = 0
## Убивает с одного попадания в тело. Великанов ранит обычным уроном.
@export var is_one_shot: bool = false
## Скольких врагов подряд пробивает луч.
@export var pierce: int = 1
## Сколько разброса добавляет ходьба, каждый выстрел и сколько всего.
@export var move_spread: float = 0.9
@export var bloom: float = 0.12
@export var max_bloom: float = 1.0

@export_group("Магазин")
@export var magazine: int = 24
@export var reload_time: float = 1.4

@export_group("Ощущение")
## На сколько градусов выстрел подбрасывает прицел и водит его вбок.
@export var kick: float = 0.0
@export var kick_side: float = 0.0
## Рисунок отдачи: куда дёргает каждый выстрел подряд. x — вбок (доля от
## kick_side), y — вверх (доля от kick). После последней точки повторяется
## вторая половина. Пусто — обычный рисунок.
@export var pattern: PackedVector2Array
## За сколько секунд поднимается прицел.
@export var aim_time: float = 0.16
## Кратность прицела. Ноль — прицела нет, камера просто приближается.
@export var zoom: float = 0.0
## Во сколько раз меньше отдача и разброс, когда герой присел или лежит.
@export var low_factor: float = 1.0
## Во сколько раз меньше дрожит сильная оптика.
@export var sway_factor: float = 1.0
## Лазерная точка, дальномер и глушитель.
@export var has_pointer: bool = false
@export var has_ranger: bool = false
@export var is_silent: bool = false
@export var sound: AudioStream
@export var volume_db: float = -6.0

@export_group("Вид")
@export var model: PackedScene
## Конец ствола относительно рукояти: вправо, вверх, назад.
@export var barrel_tip: Vector3 = Vector3(0.0, 0.146, -0.735)
## Насколько насадка на ствол выдвигает его конец.
@export var barrel_extra: float = 0.0
## Место левой ладони.
@export var hand_mount: Vector3 = Vector3(0.0, 0.072, -0.4)
## Куда на модели ставить обвесы и во сколько раз больше насадка на ствол.
@export var optic_mount: Vector3 = Vector3(0.0, 0.196, -0.07)
@export var grip_mount: Vector3 = Vector3(0.0, 0.099, -0.475)
@export var cell_mount: Vector3 = Vector3(0.0, -0.152, -0.18)
@export var side_mount: Vector3 = Vector3(0.0, 0.2, -0.45)
@export var muzzle_size: float = 1.0
## Как движется затвор: у дробовика это цевьё, у снайперки — ручка.
@export var bolt_travel: float = 0.05
## Затвор передёргивают руками после каждого выстрела.
@export var is_manual: bool = false
## Цевьё двигается вместе с левой рукой.
@export var is_pump: bool = false
## Обвесы, которые стоят сразу. Номера упакованы, см. Attachments.
@export var parts: int = 0
## Раскраска: номер из Paints.LIST.
@export var paint: int = 0
@export var beam_material: Material
@export var beam_width: float = 1.0
@export var flash_color: Color = Color(1.0, 0.3, 0.2)


## Рисунок у пушек, для которых своего нет: вверх, потом вправо и влево.
const USUAL_PATTERN: Array[Vector2] = [
	Vector2(0.0, 1.2), Vector2(0.1, 1.15), Vector2(-0.1, 1.1), Vector2(0.3, 1.0), Vector2(0.6, 0.9),
	Vector2(0.9, 0.7), Vector2(1.0, 0.55), Vector2(0.7, 0.5), Vector2(-0.2, 0.5), Vector2(-0.9, 0.5),
	Vector2(-1.1, 0.5), Vector2(-1.0, 0.5), Vector2(-0.5, 0.5), Vector2(0.5, 0.5), Vector2(1.0, 0.5), Vector2(0.8, 0.5),
]


## На сколько градусов уводит прицел выстрел с этим номером: вбок и вверх.
## Всегда одинаково, поэтому рисунок можно выучить и гасить мышью.
func get_recoil(shot: int) -> Vector2:
	var points: Array = Array(pattern) if pattern else USUAL_PATTERN
	if shot >= points.size():
		var half: int = points.size() / 2
		shot = half + (shot - half) % (points.size() - half)
	return points[shot] * Vector2(kick_side, kick)


## Выстрелов в секунду с учётом очередей.
func get_rate() -> float:
	return burst / (fire_interval + (burst - 1) * burst_interval)


func get_tip() -> Vector3:
	return barrel_tip + Vector3.FORWARD * barrel_extra
