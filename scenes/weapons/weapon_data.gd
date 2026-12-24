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
## За сколько секунд поднимается прицел.
@export var aim_time: float = 0.16
## Кратность прицела. Ноль — прицела нет, камера просто приближается.
@export var zoom: float = 0.0
@export var sound: AudioStream
@export var volume_db: float = -6.0

@export_group("Вид")
@export var model: PackedScene
## Расстояние от кисти до конца ствола.
@export var barrel_length: float = 0.32
## Показывать насадку на руке. У бластера она своя, в модели героя.
@export var has_module: bool = true
## Куда на модели ставить обвесы и насколько велик срез ствола.
@export var optic_mount: Vector3 = Vector3(0.0, 0.092, -0.04)
@export var grip_mount: Vector3 = Vector3(0.0, -0.085, -0.05)
@export var cell_mount: Vector3 = Vector3(-0.085, 0.0, -0.05)
@export var muzzle_size: float = 0.92
## Обвесы, которые стоят сразу. Номера упакованы, см. Attachments.
@export var parts: int = 0
@export var beam_material: Material
@export var beam_width: float = 1.0
@export var flash_color: Color = Color(1.0, 0.3, 0.2)
