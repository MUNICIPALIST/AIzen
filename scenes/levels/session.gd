class_name Session
extends Node
## Сетевая игра на уровне: запускает сервер или подключается к нему,
## создаёт героев для вошедших и убирает ушедших.
## В одиночной игре ничего не делает.
## Дочерние узлы Marker3D — места, где появляются герои.

@export var waves: WaveManager
@export var spawner: MultiplayerSpawner

const HERO: PackedScene = preload("res://scenes/player/player.tscn")
## Сколько секунд ждём ответа сервера.
const CONNECT_TIMEOUT: float = 8.0

var _heroes: Dictionary[int, Player] = {}
var _is_joined: bool = false


func _ready() -> void:
	spawner.spawn_function = _create_hero
	match Network.mode:
		Network.Mode.SERVER:
			_start_server()
		Network.Mode.CLIENT:
			_connect_to_server()


# --- Сервер ---

func _start_server() -> void:
	var peer := ENetMultiplayerPeer.new()
	peer.set_bind_ip(Network.bind_address)
	var error: Error = peer.create_server(Network.port, Network.MAX_PLAYERS)
	if error != OK:
		printerr("Не удалось запустить сервер, порт %d: %s" % [Network.port, error_string(error)])
		get_tree().quit(1)
		return
	multiplayer.multiplayer_peer = peer
	multiplayer.peer_disconnected.connect(_on_peer_left)
	# Сервер ничего не рисует, больше 60 проходов в секунду ему не нужно.
	Engine.max_fps = 60
	print("Сервер запущен. Порт %d (UDP), версия %s" % [Network.port, Network.get_version()])


## Игрок загрузил уровень и просится в игру.
@rpc("any_peer", "call_remote", "reliable")
func _request_join(protocol: String) -> void:
	var id: int = multiplayer.get_remote_sender_id()
	if not multiplayer.is_server() or _heroes.has(id):
		return
	if protocol != Network.PROTOCOL:
		_refuse.rpc_id(id, "Версии не совпадают: на сервере %s, у тебя %s. Перезапусти игру, она обновится" % [Network.PROTOCOL, protocol])
		return
	var slot: int = _find_free_slot()
	var is_first: bool = _heroes.is_empty()
	_heroes[id] = spawner.spawn({"id": id, "slot": slot})
	print("Вошёл игрок %d. Всего: %d" % [slot + 1, _heroes.size()])
	waves.hero_joined(_heroes[id])
	if is_first:
		waves.restart_match()


func _on_peer_left(id: int) -> void:
	if not _heroes.has(id):
		return
	print("Вышел игрок %d. Осталось: %d" % [_heroes[id].slot + 1, _heroes.size() - 1])
	_heroes[id].queue_free()
	_heroes.erase(id)
	waves.hero_left(id)
	if _heroes.is_empty():
		waves.stop_match()


func _find_free_slot() -> int:
	var taken: Array = _heroes.values().map(func(hero: Player) -> int: return hero.slot)
	for slot in Network.MAX_PLAYERS:
		if slot not in taken:
			return slot
	return 0


# --- Игрок ---

func _connect_to_server() -> void:
	get_tree().call_group("player_ui", "show_status", "Подключаемся...")
	var peer := ENetMultiplayerPeer.new()
	if peer.create_client(Network.address, Network.port) != OK:
		_leave.call_deferred("Неверный адрес сервера")
		return
	multiplayer.multiplayer_peer = peer
	multiplayer.connected_to_server.connect(func() -> void: _request_join.rpc_id(1, Network.PROTOCOL))
	multiplayer.connection_failed.connect(_leave.bind("Не удалось подключиться"))
	multiplayer.server_disconnected.connect(_leave.bind("Связь с сервером потеряна"))
	await get_tree().create_timer(CONNECT_TIMEOUT).timeout
	if not _is_joined:
		_leave("Сервер не отвечает или в нём уже %d игрока" % Network.MAX_PLAYERS)


@rpc("authority", "call_remote", "reliable")
func _refuse(reason: String) -> void:
	_leave(reason)


func _leave(reason: String) -> void:
	# Откладываем: нельзя убрать уровень, пока выполняется его же код.
	Network.open_menu.call_deferred(get_tree(), reason)


# --- У всех ---

## Создаёт героя. Вызывается и на сервере, и у каждого игрока.
func _create_hero(data: Dictionary) -> Node:
	var hero: Player = HERO.instantiate()
	hero.name = "Hero%d" % data.id
	hero.peer_id = data.id
	hero.slot = data.slot
	hero.position = (get_child(data.slot) as Marker3D).position
	# Своё движение каждый игрок рассчитывает сам, поэтому нет задержки.
	hero.get_node("Motion").set_multiplayer_authority(data.id)
	if data.id == multiplayer.get_unique_id():
		_is_joined = true
	return hero
