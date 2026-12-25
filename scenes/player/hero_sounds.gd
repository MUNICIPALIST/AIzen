class_name HeroSounds
extends Node3D
## Шаги, прыжок и приземление героя. Кнопок не читает, поэтому одинаково
## работает и для своего героя, и для товарищей из сети.

## Медленнее этого шагов не слышно, метров в секунду.
const MIN_STEP_SPEED: float = 1.0
## Насколько одна стопа должна быть ниже другой, чтобы считать, что на неё встали.
const FOOT_DIFFERENCE: float = 0.02
## Приземление слышно, только если герой падал быстрее.
const MIN_LAND_SPEED: float = 3.0
const TOE_BONES: Array[String] = ["toe.L", "toe.R"]

const MOVE_SOUNDS: Dictionary[HeroMoves.Kind, AudioStream] = {
	HeroMoves.Kind.SLIDE: preload("res://assets/audio/hero_slide.wav"),
	HeroMoves.Kind.ROLL: preload("res://assets/audio/hero_roll.wav"),
	HeroMoves.Kind.MELEE: preload("res://assets/audio/hero_melee.wav"),
	HeroMoves.Kind.FINISH: preload("res://assets/audio/hero_melee.wav"),
}

@export var skeleton: Skeleton3D

var _speed: float = 0.0
var _fall_speed: float = 0.0
var _on_floor: bool = true
var _lower_foot: int = 0
var _toes: Array[int] = []

var _move := AudioStreamPlayer3D.new()

@onready var _step: AudioStreamPlayer3D = $Step
@onready var _jump: AudioStreamPlayer3D = $Jump
@onready var _land: AudioStreamPlayer3D = $Land


func _ready() -> void:
	_move.bus = &"SFX"
	_move.unit_size = 6.0
	add_child(_move)
	for bone: String in TOE_BONES:
		_toes.append(skeleton.find_bone(bone))
	# Сигнал приходит, когда поза кадра готова: звук совпадёт с ногой.
	skeleton.skeleton_updated.connect(_check_step)


## Подкат, перекат или удар вблизи.
func play_move(kind: HeroMoves.Kind) -> void:
	if kind in MOVE_SOUNDS and Network.mode != Network.Mode.SERVER:
		_move.stream = MOVE_SOUNDS[kind]
		_move.play()


## Схватился за край.
func grab() -> void:
	_land.play()


func update(velocity: Vector3, on_floor: bool) -> void:
	_speed = Vector2(velocity.x, velocity.z).length()
	if _on_floor and not on_floor and velocity.y > 1.0:
		_jump.play()
	elif not _on_floor and on_floor and _fall_speed > MIN_LAND_SPEED:
		_land.play()
	_on_floor = on_floor
	_fall_speed = -velocity.y


## Шаг — это момент, когда ниже оказалась другая стопа.
func _check_step() -> void:
	var difference: float = _get_height(0) - _get_height(1)
	if absf(difference) < FOOT_DIFFERENCE:
		return
	var foot: int = 0 if difference < 0.0 else 1
	if foot == _lower_foot:
		return
	_lower_foot = foot
	if _on_floor and _speed > MIN_STEP_SPEED:
		_step.play()
		var toe: Vector3 = skeleton.global_transform * skeleton.get_bone_global_pose(_toes[foot]).origin
		GroundMarks.add_step(self, toe, global_rotation.y)


func _get_height(foot: int) -> float:
	return skeleton.get_bone_global_pose(_toes[foot]).origin.y
