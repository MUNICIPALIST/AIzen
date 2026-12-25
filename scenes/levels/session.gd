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
## Столько секунд сервер меняет карту, потом подключаемся снова.
const RETRY_DELAY: float = 3.0

var _heroes: Dictionary[int, Player] = {}
var _is_joined: bool = false
## Сервер меняет карту: обрыв связи сейчас ожидаем.
var _is_retrying: bool = false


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
func _request_join(protocol: String, bases: bool = false, wished_team: int = -1, nickname: String = "", difficulty: int = Difficulty.NORMAL) -> void:
	var id: int = multiplayer.get_remote_sender_id()
	if not multiplayer.is_server() or _heroes.has(id):
		return
	if protocol != Network.PROTOCOL:
		_refuse.rpc_id(id, "Версии не совпадают: на сервере %s, у тебя %s. Перезапусти игру, она обновится" % [Network.PROTOCOL, protocol])
		return
	if bases != Network.is_bases:
		if not _heroes.is_empty():
			_refuse.rpc_id(id, "На сервере уже идёт другой режим: «%s». Выбери его или подожди" % ("Две базы" if Network.is_bases else "Оборона базы"))
		elif _is_retrying:
			# Друзья нажали кнопку одновременно: второй тоже зайдёт ещё раз.
			_retry_join.rpc_id(id)
		else:
			_is_retrying = true
			_retry_join.rpc_id(id)
			print("Меняем режим: ", "Две базы" if bases else "Оборона")
			await get_tree().create_timer(0.5).timeout
			Network.switch_server.call_deferred(get_tree(), bases)
		return
	var slot: int = _find_free_slot(wished_team)
	var is_first: bool = _heroes.is_empty()
	if is_first:
		# Сложность выбирает тот, кто пришёл первым.
		Difficulty.level = clampi(difficulty, 0, Difficulty.LEVELS.size() - 1)
	_heroes[id] = spawner.spawn({"id": id, "slot": slot, "name": Nickname.clean(nickname)})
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


## В «Двух базах» чётные места у синих, нечётные у красных.
func _find_free_slot(wished_team: int) -> int:
	var taken: Array = _heroes.values().map(func(hero: Player) -> int: return hero.slot)
	if Network.is_bases:
		var free: Array[int] = []
		for slot in Network.MAX_PLAYERS:
			if slot not in taken:
				free.append(slot)
		var sizes: Array[int] = [0, 0]
		for slot: int in taken:
			sizes[slot % 2] += 1
		var team: int = wished_team if wished_team in [0, 1] else (0 if sizes[0] <= sizes[1] else 1)
		for slot: int in free:
			if slot % 2 == team:
				return slot
		return free[0] if free else 0
	for slot in Network.MAX_PLAYERS:
		if slot not in taken:
			return slot
	return 0


# --- Игрок ---

func _connect_to_server() -> void:
	get_tree().call_group("player_ui", "show_status", "Подключаемся...")
	multiplayer.connected_to_server.connect(func() -> void: _request_join.rpc_id(1, Network.PROTOCOL, Network.is_bases, Network.wished_team, GameSettings.nickname, Difficulty.level))
	multiplayer.connection_failed.connect(_leave.bind("Не удалось подключиться"))
	multiplayer.server_disconnected.connect(_leave.bind("Связь с сервером потеряна"))
	_open_connection()


func _open_connection() -> void:
	var peer := ENetMultiplayerPeer.new()
	if peer.create_client(Network.address, Network.port) != OK:
		_leave.call_deferred("Неверный адрес сервера")
		return
	multiplayer.multiplayer_peer = peer
	await get_tree().create_timer(CONNECT_TIMEOUT).timeout
	# За это время могли переподключиться: тогда ждёт уже другая попытка.
	if not _is_joined and multiplayer.multiplayer_peer == peer:
		_leave("Сервер не отвечает или в нём уже %d игрока" % Network.MAX_PLAYERS)


@rpc("authority", "call_remote", "reliable")
func _refuse(reason: String) -> void:
	_leave(reason)


## Сервер был пуст и сейчас открывает нужную нам карту. Подключимся ещё раз.
@rpc("authority", "call_remote", "reliable")
func _retry_join() -> void:
	_is_retrying = true
	get_tree().call_group("player_ui", "show_status", "Сервер открывает карту...")
	multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	await get_tree().create_timer(RETRY_DELAY).timeout
	_is_retrying = false
	_open_connection()


func _leave(reason: String) -> void:
	if _is_retrying:
		return
	# Откладываем: нельзя убрать уровень, пока выполняется его же код.
	Network.open_menu.call_deferred(get_tree(), reason)


# --- У всех ---

## Создаёт героя. Вызывается и на сервере, и у каждого игрока.
func _create_hero(data: Dictionary) -> Node:
	var hero: Player = HERO.instantiate()
	hero.name = "Hero%d" % data.id
	hero.peer_id = data.id
	hero.slot = data.slot
	hero.nickname = data.name
	hero.team = data.slot % 2 if Network.is_bases else Team.BLUE
	hero.position = (get_child(data.slot) as Marker3D).position
	# Своё движение каждый игрок рассчитывает сам, поэтому нет задержки.
	hero.get_node("Motion").set_multiplayer_authority(data.id)
	if data.id == multiplayer.get_unique_id():
		_is_joined = true
	return hero
