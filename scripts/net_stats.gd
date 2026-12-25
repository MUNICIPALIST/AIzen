class_name NetStats
extends RefCounted
## Как поживает связь с сервером: задержка, её дрожание, потери и объём.
## Считает сама сетевая библиотека ENet, мы только спрашиваем раз в четверть секунды.

## Задержка туда и обратно, мс.
var ping: int = 0
## Насколько задержка скачет, мс. Большое дрожание хуже большой задержки.
var jitter: int = 0
## Доля потерянных пакетов, проценты.
var loss: float = 0.0
## Килобайт в секунду.
var received: float = 0.0
var sent: float = 0.0
var is_connected: bool = false

var _asked_at: int = 0


func refresh(tree: SceneTree) -> void:
	is_connected = false
	if Network.mode != Network.Mode.CLIENT:
		return
	var peer: ENetMultiplayerPeer = tree.root.multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if peer == null or peer.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED:
		return
	var server: ENetPacketPeer = peer.get_peer(1)
	if server == null:
		return
	is_connected = true
	ping = int(server.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME))
	jitter = int(server.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME_VARIANCE))
	loss = server.get_statistic(ENetPacketPeer.PEER_PACKET_LOSS) * 100.0 / ENetPacketPeer.PACKET_LOSS_SCALE
	var now: int = Time.get_ticks_msec()
	var seconds: float = (now - _asked_at) / 1000.0
	var got: float = peer.host.pop_statistic(ENetConnection.HOST_TOTAL_RECEIVED_DATA) / 1024.0
	var gave: float = peer.host.pop_statistic(ENetConnection.HOST_TOTAL_SENT_DATA) / 1024.0
	if _asked_at > 0 and seconds < 5.0:
		received = lerpf(received, got / maxf(seconds, 0.01), 0.4)
		sent = lerpf(sent, gave / maxf(seconds, 0.01), 0.4)
	_asked_at = now


static func get_color(ping_now: int, loss_now: float) -> Color:
	if ping_now > 180 or loss_now > 5.0:
		return Color(1.0, 0.45, 0.38)
	if ping_now > 90 or loss_now > 1.0:
		return Color(1.0, 0.85, 0.4)
	return Color(0.6, 1.0, 0.6)
