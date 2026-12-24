class_name HealStation
extends Node3D
## Ремонтная станция: постой на ней, и здоровье восстановится.
## Запас общий на всех и сам пополняется. Лечит сервер.

const RADIUS: float = 1.5
const HEAL_INTERVAL: float = 0.5

@export var capacity: int = 8
## Через столько секунд после опустошения станция снова полна.
@export var refill_time: float = 25.0

var charge: int = 0

var _tick: float = 0.0
var _refill: float = 0.0


func _ready() -> void:
	add_to_group("gadgets")
	# Плоская платформа тени почти не даёт, а видеокарту занимает.
	for mesh: MeshInstance3D in $Model.find_children("*", "MeshInstance3D", true, false):
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	charge = capacity


func _physics_process(delta: float) -> void:
	if not Network.is_host():
		return
	if charge <= 0:
		_refill -= delta
		if _refill <= 0.0:
			_set_charge.rpc(capacity)
		return
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = HEAL_INTERVAL
	for hero: Player in get_tree().get_nodes_in_group("player"):
		if charge > 0 and hero.health.is_alive() and hero.health.current < hero.health.maximum and hero.global_position.distance_to(global_position) < RADIUS:
			hero.health.current += 1
			_set_charge.rpc(charge - 1)


@rpc("authority", "call_local", "reliable")
func _set_charge(value: int) -> void:
	if value < charge and Network.mode != Network.Mode.SERVER:
		$Sound.play()
	charge = value
	if charge <= 0:
		_refill = refill_time
	# Пустая станция гаснет.
	$Model.find_child("Glow").visible = charge > 0
	$Light.visible = charge > 0
