extends NavigationRegion3D
## Строит карту проходов для врагов при запуске уровня.
## В карту попадают узлы из группы «navigation_source», поэтому после
## перестановки блоков ничего пересчитывать вручную не нужно.
## В обороне карту строим заново после каждой новой башни.

var _is_again: bool = false


func _ready() -> void:
	# Роботами управляет сервер, игрокам карта проходов не нужна.
	if not Network.is_host():
		return
	add_to_group("navigation_area")
	bake_finished.connect(_on_baked)
	# Блокам нужно мгновение, чтобы создать свои столкновения.
	await get_tree().physics_frame
	await get_tree().physics_frame
	rebuild()


## Считает в отдельном потоке: игра не замирает, а роботы пока ходят по старой карте.
func rebuild() -> void:
	if is_baking():
		_is_again = true
	else:
		bake_navigation_mesh()


func _on_baked() -> void:
	if _is_again:
		_is_again = false
		rebuild()
