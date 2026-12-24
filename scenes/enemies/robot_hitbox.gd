extends AnimatableBody3D
## Точная форма робота для попаданий: корпус, щиты и пушка.
## Поворачивается вместе с моделью и передаёт урон самому роботу.

@export var robot: Robot


func take_damage(amount: int) -> void:
	robot.take_damage(amount)
