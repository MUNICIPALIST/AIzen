extends NavigationRegion3D
## Строит карту проходов для врагов при запуске уровня.
## В карту попадают узлы из группы «navigation_source», поэтому после
## перестановки блоков ничего пересчитывать вручную не нужно.


func _ready() -> void:
	# Блокам нужно мгновение, чтобы создать свои столкновения.
	await get_tree().physics_frame
	await get_tree().physics_frame
	bake_navigation_mesh()
