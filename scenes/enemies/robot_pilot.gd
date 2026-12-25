class_name RobotPilot
extends Node
## Место пилота в бойце «Двух баз»: игрок вселяется и водит его сам.
## Двигает бойца сервер, а игрок только шлёт ему, что нажато и куда он целится.
## Узел есть у каждого бойца, пока внутри никого, он ничего не делает.

## Под управлением игрока боец быстрее ходит и чаще бьёт.
const SPEED: float = 1.3
const FIRE_SPEED: float = 0.55
## Если от игрока столько секунд ничего не слышно, боец останавливается.
const SILENCE: float = 0.6
const SEND_INTERVAL: float = 0.05

## Кто внутри. Ноль — боец думает сам.
var driver: int = 0
var way: Vector3
var aim: Vector3
var fires: bool = false
var jumps: bool = false
## Сервер не пустил: внутри уже кто-то есть, или титан ещё не приземлился.
var is_refused: bool = false

var _robot: CharacterBody3D
var _silence: float = 0.0
var _send_wait: float = 0.0


func _init(robot: CharacterBody3D) -> void:
	name = "Pilot"
	_robot = robot


func is_active() -> bool:
	return driver != 0


func request(value: bool) -> void:
	is_refused = false
	_ask.rpc_id(1, value)


@rpc("any_peer", "call_local", "reliable")
func _ask(value: bool) -> void:
	if not Network.is_host():
		return
	var peer: int = multiplayer.get_remote_sender_id() if Network.is_online() else 1
	if not value:
		if driver == peer:
			_set_driver.rpc(0)
		return
	var hero: Player = _find_hero(peer)
	if driver != 0 or hero == null or hero.team != _robot.team or not _robot.health.is_alive() \
			or (_robot.has_method("is_ready_to_fight") and not _robot.is_ready_to_fight()):
		_refuse.rpc_id(peer)
		return
	# Двумя бойцами сразу управлять нельзя.
	for other: Node in get_tree().get_nodes_in_group("enemies"):
		if other.pilot and other.pilot.driver == peer:
			other.pilot._set_driver.rpc(0)
	_silence = 0.0
	way = Vector3.ZERO
	fires = false
	aim = _robot.global_position - _robot.get_node("Visual").global_basis.z * 20.0
	_set_driver.rpc(peer)


@rpc("authority", "call_local", "reliable")
func _set_driver(peer: int) -> void:
	driver = peer


@rpc("authority", "call_local", "reliable")
func _refuse() -> void:
	is_refused = true


func _find_hero(peer: int) -> Player:
	for hero: Player in get_tree().get_nodes_in_group("player"):
		if hero.peer_id == peer:
			return hero
	return null


func _physics_process(delta: float) -> void:
	if driver == 0 or not Network.is_host():
		return
	_silence += delta
	if _silence > SILENCE:
		way = Vector3.ZERO
		fires = false
		if _find_hero(driver) == null:
			_set_driver.rpc(0)


## Зовёт компьютер игрока каждый шаг физики.
func send(new_way: Vector3, new_aim: Vector3, is_firing: bool, is_jumping: bool, delta: float) -> void:
	_send_wait -= delta
	if _send_wait > 0.0 and not is_jumping:
		return
	_send_wait = SEND_INTERVAL
	_steer.rpc_id(1, new_way, new_aim, is_firing, is_jumping)


@rpc("any_peer", "call_local", "unreliable_ordered")
func _steer(new_way: Vector3, new_aim: Vector3, is_firing: bool, is_jumping: bool) -> void:
	var peer: int = multiplayer.get_remote_sender_id() if Network.is_online() else 1
	if peer != driver or not new_way.is_finite() or not new_aim.is_finite():
		return
	_silence = 0.0
	way = (new_way * Vector3(1, 0, 1)).limit_length(1.0)
	aim = new_aim
	fires = is_firing
	jumps = jumps or is_jumping
