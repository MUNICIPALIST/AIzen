class_name ServerQuery
extends Node
## Спрашивает у сервера, кто на нём играет, и сразу отключается. В бой при этом
## не входит: ответ приходит ещё до «рукопожатия», поэтому место не занимается.
## Отвечает на такой вопрос Session, см. там _on_auth.

## Ответ пришёл. Пустой словарь — сервер молчит.
signal answered(info: Dictionary)

const ASK: String = "info"
const JOIN: String = "join"
const TIMEOUT: float = 2.5

var _api: SceneMultiplayer
var _peer: ENetMultiplayerPeer
var _time: float = 0.0
var _sent_at: int = 0


func ask(address: String, port: int) -> void:
	stop()
	_peer = ENetMultiplayerPeer.new()
	if _peer.create_client(address, port) != OK:
		_peer = null
		answered.emit.call_deferred({})
		return
	_api = SceneMultiplayer.new()
	_api.root_path = get_path()
	_api.auth_callback = _on_answer
	_api.peer_authenticating.connect(_on_ready_to_ask)
	_api.multiplayer_peer = _peer
	_time = TIMEOUT


func stop() -> void:
	if _peer:
		_peer.close()
	_api = null
	_peer = null


func _process(delta: float) -> void:
	if _api == null:
		return
	_api.poll()
	_time -= delta
	if _api and _time <= 0.0:
		stop()
		answered.emit({})


func _exit_tree() -> void:
	stop()


func _on_ready_to_ask(id: int) -> void:
	_sent_at = Time.get_ticks_msec()
	_api.send_auth(id, ASK.to_utf8_buffer())


## Ответу чужого сервера не верим на слово: берём только то, что ждём.
func _on_answer(_id: int, data: PackedByteArray) -> void:
	var raw: Variant = JSON.parse_string(data.get_string_from_utf8())
	var info: Dictionary = {}
	if raw is Dictionary:
		var names: Array[String] = []
		var given: Variant = raw.get("names", [])
		if given is Array:
			for text: Variant in given.slice(0, Network.MAX_PLAYERS):
				names.append(Nickname.clean(str(text)))
		var kind: String = str(raw.get("kind", ""))
		info = {
			"protocol": str(raw.get("protocol", "")).left(12),
			"kind": kind if Network.KINDS.has(kind) else "defense",
			"names": names,
			"wave": clampi(int(raw.get("wave", 0)), 0, 9999),
			"time": clampi(int(raw.get("time", 0)), 0, 999999),
			"level": clampi(int(raw.get("level", 1)), 0, Difficulty.LEVELS.size() - 1),
			"ping": maxi(Time.get_ticks_msec() - _sent_at, 1),
		}
	# Нельзя закрыть связь, пока выполняется её же код.
	stop.call_deferred()
	answered.emit.call_deferred(info)
