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
## Запас соединений сверх игроков: через них смотрят, кто на сервере.
const GUESTS: int = 16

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
	var error: Error = peer.create_server(Network.port, Network.MAX_PLAYERS + GUESTS)
	if error != OK:
		printerr("Не удалось запустить сервер, порт %d: %s" % [Network.port, error_string(error)])
		get_tree().quit(1)
		return
	(multiplayer as SceneMultiplayer).auth_callback = _on_auth
	multiplayer.multiplayer_peer = peer
	multiplayer.peer_disconnected.connect(_on_peer_left)
	# Сервер ничего не рисует, больше 60 проходов в секунду ему не нужно.
	Engine.max_fps = 60
	print("Сервер запущен. Порт %d (UDP), версия %s" % [Network.port, Network.get_version()])


## Гость либо спрашивает, кто играет, либо хочет войти. До ответа он ничего
## о бое не знает, поэтому окно «Серверы» в главном меню ничего не ломает.
func _on_auth(id: int, data: PackedByteArray) -> void:
	var api: SceneMultiplayer = multiplayer
	match data.get_string_from_utf8():
		ServerQuery.JOIN:
			api.complete_auth(id)
		ServerQuery.ASK:
			api.send_auth(id, JSON.stringify(_describe()).to_utf8_buffer())


func _describe() -> Dictionary:
	return {
		"protocol": Network.PROTOCOL,
		"kind": Network.get_kind(),
		"names": _heroes.values().map(func(hero: Player) -> String: return hero.nickname if hero.nickname else "Игрок %d" % (hero.slot + 1)),
		"wave": waves.wave,
		"time": int(waves.fight_time) if waves is DefenseWaves else 0,
		"level": Difficulty.level,
	}


## Игрок загрузил уровень и просится в игру.
@rpc("any_peer", "call_remote", "reliable")
func _request_join(protocol: String, kind: String = "defense", wished_team: int = -1, nickname: String = "", difficulty: int = Difficulty.NORMAL) -> void:
	var id: int = multiplayer.get_remote_sender_id()
	if not multiplayer.is_server() or _heroes.has(id):
		return
	if protocol != Network.PROTOCOL:
		_refuse.rpc_id(id, "Версии не совпадают: на сервере %s, у тебя %s. Перезапусти игру, она обновится" % [Network.PROTOCOL, protocol])
		return
	if _heroes.size() >= Network.MAX_PLAYERS:
		_refuse.rpc_id(id, "На сервере уже нет мест")
		return
	if not Network.KINDS.has(kind):
		return
	if kind != Network.get_kind():
		if not _heroes.is_empty():
			_refuse.rpc_id(id, "На сервере уже идёт другой режим: «%s». Выбери его или подожди" % Network.KINDS[Network.get_kind()].title)
		elif _is_retrying:
			# Друзья нажали кнопку одновременно: второй тоже зайдёт ещё раз.
			_retry_join.rpc_id(id)
		else:
			_is_retrying = true
			_retry_join.rpc_id(id)
			print("Меняем режим: ", Network.KINDS[kind].title)
			await get_tree().create_timer(0.5).timeout
			Network.switch_server.call_deferred(get_tree(), kind)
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
	HitGuard.forget(id)
	waves.hero_left(id)
	if _heroes.is_empty():
		waves.stop_match()


## Команды садятся по кругу: в «Двух базах» чётные места у синих, нечётные
## у красных, в «Четырёх базах» у каждого своя.
func _find_free_slot(wished_team: int) -> int:
	var taken: Array = _heroes.values().map(func(hero: Player) -> int: return hero.slot)
	if Network.is_bases:
		var free: Array[int] = []
		for slot in Network.MAX_PLAYERS:
			if slot not in taken:
				free.append(slot)
		var sizes: Array[int] = []
		sizes.resize(Network.get_team_count())
		sizes.fill(0)
		for slot: int in taken:
			sizes[slot % sizes.size()] += 1
		var team: int = wished_team if wished_team >= 0 and wished_team < sizes.size() else sizes.find(sizes.min())
		for slot: int in free:
			if slot % sizes.size() == team:
				return slot
		return free[0] if free else 0
	for slot in Network.MAX_PLAYERS:
		if slot not in taken:
			return slot
	return 0


# --- Игрок ---

func _connect_to_server() -> void:
	get_tree().call_group("player_ui", "show_status", "Подключаемся...")
	multiplayer.connected_to_server.connect(func() -> void: _request_join.rpc_id(1, Network.PROTOCOL, Network.get_kind(), Network.wished_team, GameSettings.nickname, Difficulty.level))
	var api: SceneMultiplayer = multiplayer
	api.auth_callback = func(_id: int, _data: PackedByteArray) -> void: pass
	api.peer_authenticating.connect(func(id: int) -> void:
		api.send_auth(id, ServerQuery.JOIN.to_utf8_buffer())
		api.complete_auth(id))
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
		_leave("Сервер не отвечает")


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
	hero.team = data.slot % Network.get_team_count() if Network.is_bases else Team.BLUE
	hero.position = (get_child(data.slot) as Marker3D).position
	# Своё движение каждый игрок рассчитывает сам, поэтому нет задержки.
	hero.get_node("Motion").set_multiplayer_authority(data.id)
	if data.id == multiplayer.get_unique_id():
		_is_joined = true
	return hero
