class_name NukeBlast
extends Node3D
## Ядерный взрыв: белая вспышка, волна взрывов кругами и столб дыма с шапкой.
## Только картинка и тряска. Урон наносит снаряд, см. MortarShell.

const RINGS: Array[Array] = [[0.12, 5, 5.0, 2.4], [0.3, 7, 10.5, 2.1]]
const COLUMN: Array[float] = [3.5, 8.0, 12.5, 17.0]


static func show_at(parent: Node, point: Vector3) -> void:
	if Network.mode == Network.Mode.SERVER:
		return
	var nuke := NukeBlast.new()
	parent.add_child(nuke)
	nuke.global_position = point


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var middle: Vector3 = global_position
	Blast.burst(get_parent(), middle, 5.0)
	CameraShake.add(get_viewport().get_camera_3d(), middle, 3.0)
	_shine(middle)
	var tween: Tween = create_tween().set_parallel()
	for ring: Array in RINGS:
		for i: int in ring[1]:
			var spot: Vector3 = middle + (Vector3.FORWARD * ring[2]).rotated(Vector3.UP, TAU * (i + randf() * 0.4) / ring[1])
			tween.tween_callback(Blast.burst.bind(get_parent(), spot, ring[3])).set_delay(ring[0] + randf() * 0.08)
	for i in COLUMN.size():
		tween.tween_callback(Blast.burst.bind(get_parent(), middle + Vector3.UP * COLUMN[i], 2.4 if i < 3 else 4.5)).set_delay(0.5 + i * 0.13)
	tween.chain().tween_interval(2.0)
	tween.chain().tween_callback(queue_free)


## Вспышка освещает всю округу и медленно гаснет.
func _shine(middle: Vector3) -> void:
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.82, 0.55)
	light.omni_range = 60.0
	light.omni_attenuation = 0.7
	add_child(light)
	light.global_position = middle + Vector3.UP * 7.0
	create_tween().tween_property(light, "light_energy", 0.0, 1.6).from(26.0).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
