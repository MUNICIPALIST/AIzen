class_name OrbitalStrike
extends Node3D
## Удар с орбиты: метка на земле, через секунду луч и большой взрыв.

const DELAY: float = 1.0
const RADIUS: float = 7.0
const DAMAGE: int = 30
const BLAST: PackedScene = preload("res://scenes/defense/blast.tscn")

## Кто ударил: своих луч не трогает. Базу он не пробивает.
var team: int = Team.BLUE


func _ready() -> void:
	$Beam.hide()
	$ChargeSound.play()
	# Кольцо сжимается к центру: видно, сколько осталось ждать.
	$Ring.scale = Vector3.ONE * RADIUS * 1.6
	var tween: Tween = create_tween()
	tween.tween_property($Ring, "scale", Vector3.ONE * RADIUS, DELAY).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tween.tween_callback(_strike)
	tween.tween_property($Beam, "scale", Vector3(0.02, 1.0, 0.02), 0.5).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tween.tween_callback($Beam.hide)
	tween.tween_interval(1.5)
	tween.tween_callback(queue_free)


func _strike() -> void:
	$Ring.hide()
	$Beam.show()
	for robot: Robot in get_tree().get_nodes_in_group("enemies"):
		var offset: Vector3 = robot.global_position - global_position
		# Луч бьёт сверху, поэтому достаёт и летающих.
		if Network.is_host() and Vector2(offset.x, offset.z).length() < RADIUS and robot.team != team and robot.health.is_alive():
			robot.take_damage(DAMAGE)
	if Network.is_host():
		Team.hurt_others(get_tree(), global_position, RADIUS, team, Team.MAX_HERO_HIT, DAMAGE, 0)
	var blast: Blast = BLAST.instantiate()
	get_parent().add_child(blast)
	blast.play(global_position, 2.4)
