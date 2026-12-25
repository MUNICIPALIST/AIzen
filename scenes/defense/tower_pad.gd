class_name TowerPad
extends Marker3D
## Башня вместе с основанием. Появляется там, где её поставил командир.
## Создаёт и убирает её DefenseWaves, сразу у всех игроков.

const TURRET: PackedScene = preload("res://scenes/defense/turret.tscn")
## Не preload: сцены ссылаются друг на друга по кругу, и он иногда даёт пустую.
const WRECK: String = "res://scenes/enemies/robot_wreck.tscn"
## Высота основания: роботы на него не заходят.
const HEIGHT: float = 0.4

## Номер башни, одинаковый у сервера и всех игроков.
var id: int = 0
## Пусто, если башню уже убрали и остались только обломки.
var turret: Turret


func _ready() -> void:
	add_to_group("tower_pads")


func build(kind: Turret.Kind, team: int = Team.BLUE) -> Turret:
	turret = TURRET.instantiate()
	turret.name = "Turret"
	turret.kind = kind
	turret.team = team
	turret.spent = Turret.COSTS[kind]
	turret.position.y = HEIGHT
	add_child(turret)
	return turret


## is_destroyed: башню сломали роботы, а не продал командир.
func remove(is_destroyed: bool) -> void:
	remove_from_group("tower_pads")
	turret.queue_free()
	turret = null
	$Body.queue_free()
	$Base.hide()
	if not is_destroyed:
		queue_free()
		return
	var wreck: Node3D = (load(WRECK) as PackedScene).instantiate()
	wreck.position.y = HEIGHT
	add_child(wreck)
	CameraShake.add(get_viewport().get_camera_3d(), global_position, 0.6)
	# Обломкам нужно время разлететься.
	await get_tree().create_timer(4.0, false).timeout
	queue_free()
