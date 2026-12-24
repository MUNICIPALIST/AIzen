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
## Разброс в градусах: с бедра и с прицелом.
@export var spread: float = 0.0
@export var aim_spread: float = 0.0
## Скольких врагов подряд пробивает луч.
@export var pierce: int = 1

@export_group("Ощущение")
## На сколько градусов выстрел подбрасывает прицел.
@export var kick: float = 0.0
## Угол обзора с зажатой правой кнопкой. Ноль — как у бластера.
@export var aim_fov: float = 0.0
@export var sound: AudioStream
@export var volume_db: float = -6.0

@export_group("Вид")
@export var model: PackedScene
## Расстояние от кисти до конца ствола.
@export var barrel_length: float = 0.32
## Показывать насадку на руке. У бластера она своя, в модели героя.
@export var has_module: bool = true
@export var beam_material: Material
@export var beam_width: float = 1.0
@export var flash_color: Color = Color(1.0, 0.3, 0.2)
