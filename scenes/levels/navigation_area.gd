extends NavigationRegion3D
## Строит карту проходов для врагов при запуске уровня.
## В карту попадают узлы из группы «navigation_source», поэтому после
## перестановки блоков ничего пересчитывать вручную не нужно.
## В обороне карту строим заново после каждой новой башни и дыры в стене.
## Чтобы игра при этом не дёргалась, форма каждого предмета запоминается,
## и заново читаются только те, что изменились.

const SOURCE_GROUP: StringName = &"navigation_source"
## Сюда попадают предметы, форму которых пора прочитать заново.
const FRESH_GROUP: StringName = &"navigation_fresh"
## Дольше стольких кадров блоки не ждём.
const BLOCK_FRAMES: int = 120

var _is_building: bool = false
var _is_again: bool = false
## По номеру предмета: [сам предмет, его части, их состояние, прочитанная форма].
var _known: Dictionary[int, Array] = {}


func _ready() -> void:
	# Роботами управляет сервер, игрокам карта проходов не нужна.
	if not Network.is_host():
		return
	add_to_group("navigation_area")
	add_to_group(LoadingScreen.PART)
	# Блокам нужно мгновение, чтобы создать свои столкновения.
	await get_tree().physics_frame
	await get_tree().physics_frame
	# На долгой загрузке шаги физики идут подряд, а блоки ещё не построены.
	var frames: int = 0
	while not _are_blocks_built() and frames < BLOCK_FRAMES:
		frames += 1
		await get_tree().process_frame
	rebuild()


func _are_blocks_built() -> bool:
	for source: Node in get_tree().get_nodes_in_group(SOURCE_GROUP):
		for part: Node in _get_parts(source):
			if part is CSGShape3D and not _is_built(part):
				return false
	return true


## Блок строит себя не сразу. Пока не построил, в карту проходов он не попадёт.
func _is_built(block: CSGShape3D) -> bool:
	return not block.is_root_shape() or block.get_meshes().size() > 1


## Считает в отдельном потоке: игра не замирает, а роботы пока ходят по старой карте.
func rebuild() -> void:
	if _is_building:
		_is_again = true
		return
	_is_building = true
	var fresh: NavigationMesh = navigation_mesh.duplicate()
	NavigationServer3D.bake_from_source_geometry_data_async(fresh, _collect(), _on_built.bind(fresh))


func _on_built(fresh: NavigationMesh) -> void:
	if not is_inside_tree():
		return
	_is_building = false
	navigation_mesh = fresh
	if is_in_group(LoadingScreen.PART):
		remove_from_group(LoadingScreen.PART)
	if _is_again:
		_is_again = false
		rebuild()


## Складывает форму карты из запомненных кусков.
func _collect() -> NavigationMeshSourceGeometryData3D:
	var whole := NavigationMeshSourceGeometryData3D.new()
	var still: Dictionary[int, Array] = {}
	for source: Node in get_tree().get_nodes_in_group(SOURCE_GROUP):
		if source.is_queued_for_deletion():
			continue
		var id: int = source.get_instance_id()
		var entry: Array = _known.get(id, [])
		if entry.is_empty() or entry[1].any(func(part: Variant) -> bool: return not is_instance_valid(part)) or entry[2] != _get_state(entry[1]):
			var parts: Array[Node] = _get_parts(source)
			entry = [source, parts, _get_state(parts), _read(source)]
		still[id] = entry
		whole.merge(entry[3])
	_known = still
	return whole


## Части, от которых зависит проход.
func _get_parts(source: Node) -> Array[Node]:
	var parts: Array[Node] = [source]
	for part: Node in source.find_children("*", "Node3D", true, false):
		if part is CollisionShape3D or part is CSGShape3D or part is CollisionObject3D:
			parts.append(part)
	return parts


## Число, которое меняется, если часть сдвинули, выключили или добавили.
func _get_state(parts: Array) -> int:
	var state: Array = []
	for part: Node3D in parts:
		state.append(part.global_transform)
		state.append(part.get_child_count())
		if part is CollisionShape3D:
			state.append(part.disabled)
		elif part is CSGShape3D:
			state.append(part.use_collision)
			state.append(_is_built(part))
		elif part is CollisionObject3D:
			state.append(part.collision_layer)
	return state.hash()


func _read(source: Node) -> NavigationMeshSourceGeometryData3D:
	var settings: NavigationMesh = navigation_mesh.duplicate()
	settings.geometry_source_group_name = FRESH_GROUP
	var data := NavigationMeshSourceGeometryData3D.new()
	source.add_to_group(FRESH_GROUP)
	NavigationServer3D.parse_source_geometry_data(settings, data, self)
	source.remove_from_group(FRESH_GROUP)
	return data
