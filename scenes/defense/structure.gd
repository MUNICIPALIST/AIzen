class_name Structure
extends StaticBody3D
## Постройка игрока: база или башня. Роботы могут её ломать.
## Урон приходит через take_robot_damage, а не take_damage:
## поэтому свой бластер постройкам не вредит.

## Насколько близко можно подойти: от центра до края, в метрах.
@export var radius: float = 1.0
## Чья постройка, см. Team.
@export var team: int = Team.BLUE

## В «Двух базах» бойцы ломают постройки во столько раз быстрее:
## иначе башни держали бы любую атаку.
const SIEGE_FACTOR: int = 3

@onready var health: Health = $Health

## Щит и другая защита. Есть только у базы.
var guard: CoreGuard
## Уровень базы и исследования. Тоже только у базы.
var town: CoreTown


## Создаёт защиту базы. Имя у узла одинаковое у всех: по нему сервер находит её по сети.
func add_guard() -> void:
	guard = CoreGuard.new()
	add_child(guard)


func add_town(waves: Node) -> void:
	town = CoreTown.new()
	town.waves = waves
	add_child(town)


## Точка, в которую целятся роботы.
func get_aim_point() -> Vector3:
	return global_position + Vector3.UP * 1.2


func take_robot_damage(amount: int) -> void:
	_lose(amount * (SIEGE_FACTOR if Network.is_bases else 1))


## Сначала удар принимает щит, остальное достаётся самой постройке.
func _lose(amount: int) -> void:
	if guard:
		amount = guard.absorb(amount)
	if amount > 0:
		health.take_damage(amount)


## Чужой герой попал в постройку. Бывает только в режиме «Две базы».
func hit_by_player(amount: int) -> void:
	if Network.is_host():
		_lose(amount)
	else:
		_request_hit.rpc_id(1, amount)


@rpc("any_peer", "call_remote", "reliable")
func _request_hit(amount: int) -> void:
	if not Network.is_host() or not Network.is_bases:
		return
	for hero: Player in get_tree().get_nodes_in_group("player"):
		if hero.peer_id == multiplayer.get_remote_sender_id() and hero.team != team:
			_lose(clampi(amount, 0, 60))
