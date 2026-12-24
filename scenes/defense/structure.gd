class_name Structure
extends StaticBody3D
## Постройка игрока: база или башня. Роботы могут её ломать.
## Урон приходит через take_robot_damage, а не take_damage:
## поэтому свой бластер постройкам не вредит.

## Насколько близко можно подойти: от центра до края, в метрах.
@export var radius: float = 1.0

@onready var health: Health = $Health


## Точка, в которую целятся роботы.
func get_aim_point() -> Vector3:
	return global_position + Vector3.UP * 1.2


func take_robot_damage(amount: int) -> void:
	health.take_damage(amount)
