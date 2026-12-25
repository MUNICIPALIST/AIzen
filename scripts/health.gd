class_name Health
extends Node
## Запас здоровья. Подходит любому: и герою, и врагу.
## Сам ничего не рисует, а сообщает о событиях сигналами.
## В сетевой игре здоровье меняет только сервер, а число current
## само приходит к игрокам и вызывает те же сигналы.

## Здоровье изменилось (урон или лечение).
signal changed(current: int, maximum: int)
## Здоровье кончилось. Приходит один раз.
signal died
## Погибший снова жив.
signal revived

@export var maximum: int = 10

## Минус один — ещё не задано.
var current: int = -1:
	set(value):
		if value == current:
			return
		var was_alive: bool = current > 0
		current = value
		if not is_node_ready():
			return
		changed.emit(current, maximum)
		if was_alive and current == 0:
			died.emit()
		elif not was_alive and current > 0:
			revived.emit()


func _ready() -> void:
	# Если игрок подключился посреди боя, здоровье уже пришло с сервера.
	if current < 0:
		current = maximum


func is_alive() -> bool:
	return current > 0


func take_damage(amount: int) -> void:
	if is_alive():
		current = maxi(current - amount, 0)


## Лечит часть здоровья. Погибшему уже не поможет.
func restore_part(amount: int) -> void:
	if is_alive():
		current = mini(current + amount, maximum)


## Лечит полностью. Погибшего возвращает в бой.
func restore() -> void:
	current = maximum
