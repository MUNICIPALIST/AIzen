class_name Health
extends Node
## Запас здоровья. Подходит любому: и герою, и врагу.
## Сам ничего не рисует, а сообщает о событиях сигналами.

## Здоровье изменилось (урон или лечение).
signal changed(current: int, maximum: int)
## Здоровье кончилось. Приходит один раз.
signal died

@export var maximum: int = 10

var current: int


func _ready() -> void:
	current = maximum


func is_alive() -> bool:
	return current > 0


func take_damage(amount: int) -> void:
	if not is_alive():
		return
	current = maxi(current - amount, 0)
	changed.emit(current, maximum)
	if current == 0:
		died.emit()


func heal_fully() -> void:
	if not is_alive() or current == maximum:
		return
	current = maximum
	changed.emit(current, maximum)
