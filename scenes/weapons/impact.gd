class_name Impact
extends Node3D
## Искры, короткая вспышка света и звук в точке попадания.

@onready var _sparks: GPUParticles3D = $Sparks
@onready var _light: OmniLight3D = $Light
@onready var _sound: AudioStreamPlayer3D = $Sound


func play(point: Vector3, normal: Vector3) -> void:
	var up: Vector3 = Vector3.RIGHT if absf(normal.y) > 0.99 else Vector3.UP
	# Чуть отступаем от поверхности, искры летят от неё.
	var origin: Vector3 = point + normal * 0.03
	look_at_from_position(origin, origin + normal, up)
	_sparks.restart()
	_sound.play()

	var tween: Tween = create_tween()
	tween.tween_property(_light, "light_energy", 0.0, 0.15)
	# Ждём и искры, и звук, иначе он оборвётся.
	tween.tween_interval(maxf(_sparks.lifetime, 0.6))
	tween.tween_callback(queue_free)
