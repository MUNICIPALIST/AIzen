class_name Blast
extends Node3D
## Взрыв: огненный шар, искры, кольцо по земле и поднятый снег.

const BIG_SOUND: AudioStream = preload("res://assets/audio/blast_big.wav")


## Сцену загружаем при первом взрыве, а не через preload: взрыв нужен многим
## скриптам, они ссылаются друг на друга, и Godot отдал бы пустую сцену.
static var _scene: PackedScene


static func burst(parent: Node, point: Vector3, size: float) -> void:
	if Network.mode == Network.Mode.SERVER:
		return
	if _scene == null:
		_scene = load("res://scenes/defense/blast.tscn")
	var blast: Blast = _scene.instantiate()
	parent.add_child(blast)
	blast.play(point, size)


func play(point: Vector3, size: float) -> void:
	global_position = point
	scale = Vector3.ONE * size
	reset_physics_interpolation()
	CameraShake.add(get_viewport().get_camera_3d(), point, 0.55 * size)
	if size > 1.8:
		$Sound.stream = BIG_SOUND
	if size >= 0.6:
		GroundMarks.add_crater(self, point, size)
	$Sparks.restart()
	$Snow.restart()
	$Sound.pitch_scale = randf_range(0.9, 1.1) / sqrt(size)
	$Sound.play()
	var tween: Tween = create_tween().set_parallel()
	tween.tween_property($Fireball, "scale", Vector3.ONE * 3.6, 0.28).from(Vector3.ONE * 0.6).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tween.tween_property($Fireball, "transparency", 1.0, 0.28)
	tween.tween_property($Ring, "scale", Vector3(7.0, 1.0, 7.0), 0.4).from(Vector3.ONE * 0.5).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tween.tween_property($Ring, "transparency", 1.0, 0.4)
	tween.tween_property($Light, "light_energy", 0.0, 0.4)
	tween.chain().tween_interval(2.0)
	tween.chain().tween_callback(queue_free)
