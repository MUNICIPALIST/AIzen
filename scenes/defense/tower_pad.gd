class_name TowerPad
extends Marker3D
## Место, где можно построить башню. Его можно двигать в редакторе.

const TURRET: PackedScene = preload("res://scenes/defense/turret.tscn")

const WRECK: PackedScene = preload("res://scenes/enemies/robot_wreck.tscn")
## Высота площадки: роботы на неё не заходят.
const HEIGHT: float = 0.4

var turret: Turret


func _ready() -> void:
	add_to_group("tower_pads")


func build(kind: Turret.Kind) -> Turret:
	turret = TURRET.instantiate()
	turret.kind = kind
	turret.spent = Turret.COSTS[kind]
	turret.position.y = HEIGHT
	add_child(turret)
	turret.health.died.connect(_on_turret_died)
	$Ring.hide()
	return turret


## Башню разрушили: место снова свободно, кредиты не возвращаются.
func _on_turret_died() -> void:
	var wreck: Node3D = WRECK.instantiate()
	wreck.position = turret.position
	add_child(wreck)
	CameraShake.add(get_viewport().get_camera_3d(), global_position, 0.6)
	sell()


func sell() -> void:
	turret.queue_free()
	turret = null
	$Ring.show()
