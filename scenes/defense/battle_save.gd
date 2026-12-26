class_name BattleSave
extends Node
## Сохраняет бой одиночной обороны и продолжает его. Пишет сам: перед каждой
## волной и при выходе. Если выйти посреди волны, запоминаются враги, которые
## ещё живы, и потом придут только они.
##
## Правила боя описывает DefenseWaves, а свои вещи добавляют узлы группы
## battle_part: у них есть get_save() и load_save(state).

const GROUP: StringName = &"battle_part"

## Состояние перед последней волной: к нему возвращаемся после поражения.
var checkpoint: Dictionary = {}

var _waves: DefenseWaves
var _id: String = Saves.make_id()


func _init(waves: DefenseWaves) -> void:
	name = "BattleSave"
	_waves = waves


func _ready() -> void:
	_waves.team_defeated.connect(_on_defeated)
	_waves.all_waves_cleared.connect(func() -> void: Saves.remove(_id))
	if Saves.pending:
		var state: Dictionary = Saves.pending
		Saves.pending = {}
		# Остальные узлы уровня ещё готовятся.
		_resume.call_deferred(state)


func _notification(what: int) -> void:
	# Окно закрыли крестиком.
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		save()


## Сохранять есть что: бой идёт и уже что-то сделано.
func can_save() -> bool:
	return _waves.is_fighting() and (_waves.wave > 0 or not _waves.get_towers().is_empty())


func save() -> bool:
	if not can_save():
		return false
	var state: Dictionary = _describe()
	if checkpoint:
		state.checkpoint = checkpoint
	return Saves.write(_id, state)


## Волна отбита, началась передышка.
func save_checkpoint() -> void:
	checkpoint = _describe()
	Saves.write(_id, checkpoint.duplicate())


## Снова та волна, на которой проиграли.
func retry() -> void:
	Saves.prepare(checkpoint.duplicate(true))


func _on_defeated() -> void:
	if checkpoint:
		Saves.write(_id, checkpoint.duplicate())
	else:
		Saves.remove(_id)


func _describe() -> Dictionary:
	var state: Dictionary = _waves.describe_battle()
	state.id = _id
	state.parts = {}
	for part: Node in get_tree().get_nodes_in_group(GROUP):
		state.parts[str(part.name)] = part.call("get_save")
	return state.duplicate(true)


func _resume(state: Dictionary) -> void:
	_id = state.get("id", _id)
	checkpoint = state.get("checkpoint", state)
	# Своя копия: бой будет менять эти списки, а точка возврата не должна.
	state = state.duplicate(true)
	_waves.resume_battle(state)
	for part: Node in get_tree().get_nodes_in_group(GROUP):
		if state.parts.has(str(part.name)):
			part.call("load_save", state.parts[str(part.name)])
