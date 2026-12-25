class_name HeroClimb
extends Node
## Залезание на стены и ящики: прыгни к краю и держи «вперёд». Герой
## цепляется рукой, подтягивается и встаёт наверху.
## Сначала ищем край невидимыми телами и лучами, потом ведём героя по дуге.

## Выше этого над ступнями герой не дотянется. С прыжком выходит около 3.4 м.
@export var reach: float = 2.15
## Ниже этого цепляться незачем: просто запрыгнет.
@export var min_height: float = 0.35
## Сколько секунд подтягиваться: постоянная часть и прибавка на каждый метр.
@export var base_time: float = 0.26
@export var time_per_meter: float = 0.17

## Как далеко от тела ищем стену.
const FIND_DISTANCE: float = 0.45
## Насколько глубоко за край встаём.
const STEP_IN: float = 0.14
## Стены и невидимая граница карты.
const LAYERS: int = 1 | 16

## Край, за который держимся.
var ledge: Vector3
var is_active: bool = false

var _from: Vector3
var _to: Vector3
var _time: float = 0.0
var _duration: float = 1.0

@onready var _hero: Player = get_parent()


## Ищет край впереди и, если на него можно залезть, начинает подъём.
func try_start(direction: Vector3) -> bool:
	direction.y = 0.0
	direction = direction.normalized()
	var top: Vector3 = find_ledge(direction)
	if top == Vector3.INF:
		return false
	_from = _hero.global_position
	_to = top + Vector3.UP * 0.03
	ledge = top - direction * STEP_IN
	_time = 0.0
	_duration = (base_time + time_per_meter * (_to.y - _from.y)) / (1.0 + HeroSkills.get_bonus(_hero.skills, "climb"))
	is_active = true
	return true


func stop() -> void:
	is_active = false


## Точка на краю, куда можно встать. INF — залезть некуда.
func find_ledge(direction: Vector3) -> Vector3:
	var space: PhysicsDirectSpaceState3D = _hero.get_world_3d().direct_space_state
	var feet: Vector3 = _hero.global_position
	var body := CapsuleShape3D.new()
	body.radius = 0.32
	body.height = _hero.crouch_height
	# Есть ли впереди стена и далеко ли до неё?
	var way: float = _cast(space, body, feet, direction * FIND_DISTANCE)
	if way >= 1.0:
		return Vector3.INF
	var place: Vector3 = feet + direction * (way * FIND_DISTANCE + body.radius + STEP_IN)
	# Луч сверху вниз находит верх стены.
	var ray := PhysicsRayQueryParameters3D.create(place + Vector3.UP * reach, place + Vector3.UP * min_height, LAYERS, [_hero.get_rid()])
	ray.hit_back_faces = false
	var hit: Dictionary = space.intersect_ray(ray)
	if hit.is_empty() or hit.normal.y < 0.8:
		return Vector3.INF
	# Свободен ли путь: сначала вверх, потом вперёд на край.
	var rise: Vector3 = Vector3.UP * (hit.position.y - feet.y + 0.06)
	if _cast(space, body, feet, rise) < 1.0 or _cast(space, body, feet + rise, (place - feet)) < 1.0:
		return Vector3.INF
	return hit.position


## Один шаг подъёма. Возвращает true, пока герой ещё лезет.
func advance(delta: float) -> bool:
	_time += delta
	var part: float = clampf(_time / _duration, 0.0, 1.0)
	# Сначала вверх, под конец — вперёд.
	var up: float = smoothstep(0.0, 0.8, part)
	var forward: float = smoothstep(0.5, 1.0, part)
	var point := Vector3(lerpf(_from.x, _to.x, forward), lerpf(_from.y, _to.y, up), lerpf(_from.z, _to.z, forward))
	# Скорость нужна анимации и товарищам в сети.
	_hero.velocity = (point - _hero.global_position) / delta
	_hero.global_position = point
	if part >= 1.0:
		is_active = false
		_hero.velocity = ((_to - _from) * Vector3(1, 0, 1)).normalized() * 2.5
	return is_active


## Какую часть пути тело пройдёт, не задев стену.
func _cast(space: PhysicsDirectSpaceState3D, body: CapsuleShape3D, feet: Vector3, motion: Vector3) -> float:
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = body
	query.transform.origin = feet + Vector3.UP * (body.height * 0.5 + 0.03)
	query.motion = motion
	query.collision_mask = LAYERS
	query.exclude = [_hero.get_rid()]
	return space.cast_motion(query)[0]
