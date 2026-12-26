class_name HeroAnimation
extends AnimationTree
## Подбирает движения героя по тому, что он делает: скорость, прыжок, прицел.
## Сам ничего не решает и кнопки не читает, поэтому подойдёт любому герою,
## в том числе такому, которым управляет другой игрок.

## С какой скоростью герой перемещается в самой анимации, метров в секунду.
## Делим на неё настоящую скорость, чтобы ступни не скользили.
const RUN_CLIP_SPEED: float = 3.2
const GUN_RUN_CLIP_SPEED: float = 3.6
const STRAFE_CLIP_SPEED: float = 1.8
## Как делим большую скорость между частотой и длиной шага:
## 0 — растёт только длина, 1 — только частота (ноги мельтешат).
const CADENCE_SHARE: float = 0.4
## Шире этого шаг выглядит неестественно.
const MAX_STRETCH: float = 1.7
## Как быстро одна поза переходит в другую.
const BLEND_SPEED: float = 10.0

## Узел, который доворачивает руку по прицелу.
@export var hero_aim: HeroAim
## Узел, который удлиняет шаг.
@export var hero_stride: HeroStride

## Узел, который сгибает ноги в приседе.
@export var hero_crouch: HeroCrouch

## Узел с позой подката.
@onready var _slide: HeroSlide = hero_crouch.get_parent().get_node("Slide")

var _move: float = 0.0
var _aim: float = 0.0
var _air: float = 0.0
var _stretch: float = 1.0
var _strafe: Vector2 = Vector2.ZERO
var _was_on_floor: bool = true


func _ready() -> void:
	set("parameters/Eyes/blend_amount", 1.0)


## local_velocity: скорость относительно фигуры героя (минус Z — вперёд).
## pitch: наклон прицела в радианах, вверх — плюс.
func update(local_velocity: Vector3, on_floor: bool, aiming: bool, pitch: float, delta: float, crouching: bool = false, prone: bool = false, grip: Vector3 = Vector3.INF) -> void:
	var slides: bool = _slide.amount > 0.3
	if slides:
		# Ноги заняты подкатом: шаги и присед под ним только мешали бы.
		local_velocity = Vector3(0.0, local_velocity.y, 0.0)
		crouching = false
		on_floor = true
		if not aiming and grip == Vector3.INF:
			grip = _slide.get_hand_place()
	hero_aim.set_grip(grip, delta)
	var weight: float = 1.0 - exp(-BLEND_SPEED * delta)
	var ground_velocity := Vector2(local_velocity.x, -local_velocity.z)
	var speed: float = ground_velocity.length()

	_move = lerpf(_move, clampf(speed / RUN_CLIP_SPEED, 0.0, 1.0), weight)
	_aim = lerpf(_aim, float(aiming), weight)
	_air = lerpf(_air, float(not on_floor), weight)
	hero_crouch.amount = lerpf(hero_crouch.amount, float(crouching), weight)
	hero_crouch.prone = lerpf(hero_crouch.prone, float(prone), 1.0 - exp(-7.0 * delta))
	_strafe = _strafe.lerp((ground_velocity / STRAFE_CLIP_SPEED).limit_length(), weight)

	set("parameters/Move/blend_amount", _move)
	set("parameters/RunSpeed/scale", _get_cadence(speed / RUN_CLIP_SPEED))
	set("parameters/Strafe/blend_position", _strafe)
	# Бег вперёд с пушкой записан быстрее, чем шаги вбок и назад.
	var clip_speed: float = lerpf(STRAFE_CLIP_SPEED, GUN_RUN_CLIP_SPEED, clampf(_strafe.y, 0.0, 1.0))
	set("parameters/StrafeSpeed/scale", _get_cadence(speed / clip_speed))
	_update_stride(ground_velocity, speed / lerpf(RUN_CLIP_SPEED, clip_speed, _aim), weight)
	set("parameters/AirPose/blend_amount", clampf(-local_velocity.y / 4.0, 0.0, 1.0))
	set("parameters/Air/blend_amount", _air)
	_apply_aim(pitch)

	# Приседает после прыжка на месте. На бегу это выглядело бы как заминка.
	if on_floor and not _was_on_floor and speed < 1.0:
		set("parameters/Land/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
	_was_on_floor = on_floor


## Мгновенно поднимает пушку: выстрел не ждёт, пока рука поднимется плавно.
func raise_gun(pitch: float) -> void:
	_aim = 1.0
	_apply_aim(pitch)
	advance(0.0)


## Отдача: руки и плечо вздрагивают.
func kick(strength: float) -> void:
	hero_aim.kick(strength)


## Прячет голову, когда смотрим глазами героя.
func set_head_hidden(value: bool) -> void:
	hero_aim.is_head_hidden = value


## Даёт герою в руки выбранное оружие.
func set_weapon(weapon: WeaponData) -> void:
	HeroGear.hold(hero_aim.get_skeleton(), weapon)


## Надевает броню и модули.
func wear(levels: Dictionary[String, int]) -> void:
	HeroGear.wear(hero_aim.get_skeleton(), levels)


## Конец ствола в мире: отсюда рисуем лазер.
func get_barrel_tip() -> Vector3:
	return hero_aim.get_barrel_tip()


## Во сколько раз ускорить анимацию. ratio: настоящая скорость к записанной.
func _get_cadence(ratio: float) -> float:
	return pow(ratio, CADENCE_SHARE) if ratio > 1.0 else maxf(ratio, 0.6)


## Остаток скорости, который не покрыла частота, добираем длиной шага.
func _update_stride(ground_velocity: Vector2, ratio: float, weight: float) -> void:
	var target: float = clampf(ratio / _get_cadence(ratio), 1.0, MAX_STRETCH)
	# В воздухе шагов нет.
	_stretch = lerpf(_stretch, lerpf(target, 1.0, _air), weight)
	hero_stride.stretch = _stretch
	if ground_velocity.length() > 0.5:
		# Модель повёрнута к герою спиной, поэтому знаки обратные.
		hero_stride.direction = Vector3(-ground_velocity.x, 0.0, ground_velocity.y).normalized()


func _apply_aim(pitch: float) -> void:
	# Лёжа пушка всегда у плеча: опускать её некуда.
	hero_aim.weight = maxf(_aim, hero_crouch.prone)
	hero_aim.pitch = pitch
	set("parameters/Aim/blend_amount", _aim)
	# В прыжке ноги прыгают, а верх тела целится.
	set("parameters/AirAim/blend_amount", _aim * _air)
