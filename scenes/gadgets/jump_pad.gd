class_name JumpPad
extends Node3D
## Прыжковая платформа: бросает героя в точку Target по дуге.
## Каждый игрок двигает своего героя сам, поэтому сеть здесь не нужна.
## Роботы ею не пользуются.

const RADIUS: float = 1.0
const PAUSE: float = 0.8

## На сколько метров дуга поднимается над самой высокой точкой пути.
@export var arc: float = 3.0

var _wait: float = 0.0


func _ready() -> void:
	add_to_group("gadgets")
	add_to_group("jump_pad")
	# Плоская платформа тени почти не даёт, а видеокарту занимает.
	for mesh: MeshInstance3D in $Model.find_children("*", "MeshInstance3D", true, false):
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _physics_process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	var hero: Player = Player.find_local(get_tree())
	if hero == null or not hero.health.is_alive() or not hero.is_on_floor():
		return
	var offset: Vector3 = hero.global_position - global_position
	if Vector2(offset.x, offset.z).length() < RADIUS and absf(offset.y) < 0.6:
		_wait = PAUSE
		hero.launch(get_launch_velocity(hero.global_position, hero.get_gravity_force()))
		$Sound.play()


## Школьная задача про брошенный камень: с какой скоростью бросить,
## чтобы он поднялся на нужную высоту и упал точно в цель.
func get_launch_velocity(from: Vector3, gravity: float) -> Vector3:
	var to: Vector3 = $Target.global_position
	var top: float = maxf(from.y, to.y) + arc
	var up: float = sqrt(2.0 * gravity * (top - from.y))
	var time: float = up / gravity + sqrt(2.0 * (top - to.y) / gravity)
	return Vector3((to.x - from.x) / time, up, (to.z - from.z) / time)
