class_name ExplosiveBarrel
extends StaticBody3D
## Взрывная бочка: пара попаданий, и она ранит всех рядом, своих тоже.
## Соседние бочки взрываются следом. Через время появляется новая.
## Взрыв решает сервер.

@export var radius: float = 5.0
@export var toughness: int = 2
@export var damage: int = 14
## Героя бочка ранит слабее: у него всего 10 здоровья.
@export var hero_damage: int = 4
@export var respawn_time: float = 35.0
@export var blast_size: float = 1.4
@export var title: String = "Взрывная бочка"

var _hits_left: int
var _wait: float = 0.0


func _ready() -> void:
	add_to_group("gadgets")
	add_to_group("barrels")
	_hits_left = toughness


func _physics_process(delta: float) -> void:
	if _wait <= 0.0 or not Network.is_host():
		return
	_wait -= delta
	if _wait <= 0.0:
		_restore.rpc()


## Вызывает бластер того, кто попал.
func take_damage(amount: int) -> void:
	_request_hit.rpc_id(1, clampi(amount, 1, toughness))


@rpc("any_peer", "call_local", "reliable")
func _request_hit(amount: int) -> void:
	if not Network.is_host() or _wait > 0.0:
		return
	_hits_left -= clampi(amount, 1, toughness)
	if _hits_left <= 0:
		explode()


func explode() -> void:
	if _wait > 0.0:
		return
	_wait = respawn_time
	_show_blast.rpc()
	var center: Vector3 = global_position + Vector3.UP * 0.6
	for robot: Robot in get_tree().get_nodes_in_group("enemies"):
		if robot.health.is_alive() and robot.get_aim_point().distance_to(center) < radius + 0.5:
			robot.knock_back(global_position)
			robot.take_damage(damage)
	Cover.hurt_all(get_tree(), center, radius, 60)
	for hero: Player in get_tree().get_nodes_in_group("player"):
		if hero.health.is_alive() and hero.get_aim_point().distance_to(center) < radius:
			hero.take_damage(hero_damage, Player.Source.SHOT, title)
	for barrel: ExplosiveBarrel in get_tree().get_nodes_in_group("barrels"):
		if barrel != self and barrel.global_position.distance_to(global_position) < radius:
			get_tree().create_timer(0.18).timeout.connect(barrel.explode)


@rpc("authority", "call_local", "reliable")
func _show_blast() -> void:
	_set_ready(false)
	if Network.mode == Network.Mode.SERVER:
		return
	Blast.burst(get_parent(), global_position + Vector3.UP * 0.5, blast_size)
	Debris.throw_plates(get_parent(), global_position + Vector3.UP * 0.6, int(4 + blast_size * 2.0), blast_size * 0.8, Color(0.75, 0.2, 0.12), Vector3.UP * 3.0)


@rpc("authority", "call_local", "reliable")
func _restore() -> void:
	_hits_left = toughness
	_set_ready(true)


func _set_ready(value: bool) -> void:
	$Model.visible = value
	$Shape.set_deferred("disabled", not value)
