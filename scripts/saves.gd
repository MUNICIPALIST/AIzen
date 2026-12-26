class_name Saves
extends RefCounted
## Сохранённые бои на этом компьютере: файлы в user://saves, по одному на бой.
## Что именно записано, решает BattleSave, а здесь только файлы и список.

const FOLDER: String = "user://saves"
## Поменяй, если старые сохранения больше нельзя прочитать.
const FORMAT: int = 1
## Сколько боёв храним: самый старый уступает место новому.
const MAX_BATTLES: int = 8

## Бой, который надо продолжить, когда откроется уровень. Пусто — начинаем новый.
static var pending: Dictionary = {}


static func make_id() -> String:
	return "%d" % int(Time.get_unix_time_from_system() * 1000.0)


## Пишем в соседний файл и только потом заменяем старый: если выключится
## свет, прошлое сохранение уцелеет.
static func write(id: String, state: Dictionary) -> bool:
	DirAccess.make_dir_recursive_absolute(FOLDER)
	state.format = FORMAT
	state.id = id
	state.time = Time.get_unix_time_from_system()
	var path: String = _get_path(id)
	var file := FileAccess.open(path + ".new", FileAccess.WRITE)
	if file == null:
		return false
	var is_good: bool = file.store_var(state)
	file.close()
	if not is_good or DirAccess.rename_absolute(path + ".new", path) != OK:
		return false
	for old: Dictionary in get_list().slice(MAX_BATTLES):
		remove(old.id)
	return true


## Бои, свежие первыми: все или только одного режима. Испорченные файлы пропускаем.
static func get_list(kind: String = "") -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	if not DirAccess.dir_exists_absolute(FOLDER):
		return list
	for title: String in DirAccess.get_files_at(FOLDER):
		if title.get_extension() != "save":
			continue
		var state: Dictionary = _read(FOLDER.path_join(title))
		if state and (kind == "" or state.get("kind", "defense") == kind):
			state.id = title.get_basename()
			list.append(state)
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.time > b.time)
	return list


static func remove(id: String) -> void:
	if FileAccess.file_exists(_get_path(id)):
		DirAccess.remove_absolute(_get_path(id))


## Просит уровень продолжить этот бой. Сам уровень открывает тот, кто позвал.
static func prepare(state: Dictionary) -> void:
	pending = state
	Difficulty.level = clampi(state.difficulty, 0, Difficulty.LEVELS.size() - 1)


static func _get_path(id: String) -> String:
	return FOLDER.path_join(id.validate_filename() + ".save")


static func _read(path: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() < 8:
		return {}
	var state: Variant = file.get_var()
	if not state is Dictionary or state.get("format") != FORMAT:
		return {}
	return state if state.has_all(["time", "difficulty", "wave", "core", "towers"]) else {}
