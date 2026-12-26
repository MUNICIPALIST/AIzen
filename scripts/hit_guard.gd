class_name HitGuard
extends RefCounted
## Проверка попаданий на сервере. Попал ли игрок, решает его компьютер: так нет
## задержки. Но верить любому числу нельзя, поэтому сервер смотрит, есть ли такой
## игрок в бою, жив ли он, чужая ли цель и не слишком ли часто он попадает.
## Кто играет честно, этих правил не заметит.

## Запас попаданий и сколько их возвращается в секунду. Один взрыв задевает
## десятки врагов сразу, поэтому запас большой, а долгий поток не пройдёт.
const STOCK: float = 260.0
const PER_SECOND: float = 90.0
## Ракета или граната павшего ещё летит: столько миллисекунд засчитываем.
const AFTER_DEATH: int = 8000

## Для каждого игрока: сколько осталось и когда считали.
static var _left: Dictionary[int, float] = {}
static var _time: Dictionary[int, int] = {}
static var _fallen: Dictionary[int, int] = {}


## Кто прислал попадание. null — не засчитываем.
## victim_team: команда цели, минус один — ничья вещь.
static func find_shooter(victim: Node, victim_team: int = -1) -> Player:
	var peer: int = victim.multiplayer.get_remote_sender_id()
	for hero: Player in victim.get_tree().get_nodes_in_group("player"):
		if hero.peer_id == peer:
			return hero if hero.team != victim_team and _is_able(hero) and _spend(peer) else null
	return null


## Игрок вышел: его счёт больше не нужен.
static func forget(peer: int) -> void:
	_left.erase(peer)
	_time.erase(peer)
	_fallen.erase(peer)


static func _is_able(hero: Player) -> bool:
	if hero.health.is_alive():
		_fallen.erase(hero.peer_id)
		return true
	var now: int = Time.get_ticks_msec()
	return now - _fallen.get_or_add(hero.peer_id, now) < AFTER_DEATH


static func _spend(peer: int) -> bool:
	var now: int = Time.get_ticks_msec()
	var rest: float = minf(_left.get(peer, STOCK) + (now - _time.get(peer, now)) * 0.001 * PER_SECOND, STOCK)
	_time[peer] = now
	_left[peer] = maxf(rest - 1.0, 0.0)
	return rest >= 1.0
