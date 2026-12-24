class_name Target
extends StaticBody3D
## Мишень: мигает от попаданий, падает и через пару секунд встаёт.

@export var max_health: int = 3
## Сколько секунд мишень лежит.
@export var down_time: float = 2.0

var health: int

var _flash_tween: Tween

@onready var _visual: Node3D = $Visual
@onready var _collision: CollisionShape3D = $CollisionShape3D
@onready var _material: StandardMaterial3D = ($Visual/Board as MeshInstance3D).material_override


func _ready() -> void:
	health = max_health


## Этот метод вызывает бластер.
func take_damage(amount: int) -> void:
	_hit.rpc(amount)


## Мишень падает сразу у всех игроков.
@rpc("any_peer", "call_local", "reliable")
func _hit(amount: int) -> void:
	if health <= 0:
		return
	health -= amount
	_flash()
	if health <= 0:
		_fall()


func _flash() -> void:
	if _flash_tween:
		_flash_tween.kill()
	_material.emission_energy_multiplier = 2.0
	_flash_tween = create_tween()
	_flash_tween.tween_property(_material, "emission_energy_multiplier", 0.0, 0.2)


func _fall() -> void:
	# Физику нельзя менять посреди её расчёта, поэтому откладываем до его конца.
	_collision.set_deferred("disabled", true)
	var tween: Tween = create_tween()
	tween.tween_property(_visual, "rotation:x", -PI / 2.0, 0.35).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tween.tween_interval(down_time)
	tween.tween_property(_visual, "rotation:x", 0.0, 0.3)
	tween.tween_callback(_stand_up)


func _stand_up() -> void:
	health = max_health
	_collision.disabled = false
