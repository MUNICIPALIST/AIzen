class_name Gunship
extends WarMachine
## Боевой вертолёт: кружит над героем, бьёт парами зарядов и даёт залп ракет.

var _rotor: Node3D
var _tail_rotor: Node3D


func _add_parts(shown: Node3D) -> void:
	_rotor = shown.find_child("RotorJoint")
	_tail_rotor = shown.find_child("TailRotorJoint")


func _move_parts(delta: float, _speed: float, _turned: float) -> void:
	_rotor.rotate_y(24.0 * delta)
	_tail_rotor.rotate_x(38.0 * delta)
