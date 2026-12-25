class_name TrooperShield
extends AnimatableBody3D
## Щит солдата: ловит выстрелы вместо хозяина, пока не разлетится.
## Обойди щитоносца сбоку или разбей щит.

@export var owner_body: Trooper


func take_damage(amount: int) -> void:
	owner_body.feel_hit(Robot.Part.LEFT_SHIELD, Vector3.ZERO, amount)
