@tool
extends EditorPlugin
## Кнопка «Карты» в верхней строке редактора: открыть карту или сыграть на ней.
## В игру не попадает, это только удобство для работы.

const MAPS: Array[Array] = [
	["Круглая карта: оборона", "res://scenes/defense/defense_level.tscn"],
	["Плотина: оборона", "res://scenes/defense/dam_level.tscn"],
	["Две базы", "res://scenes/defense/two_bases_level.tscn"],
	["Четыре базы", "res://scenes/defense/four_bases_level.tscn"],
	["Старая арена", "res://scenes/levels/test_level.tscn"],
]
const PLAY: int = 100

var _menu: MenuButton


func _enter_tree() -> void:
	_menu = MenuButton.new()
	_menu.text = "Карты"
	_menu.flat = false
	_menu.tooltip_text = "Открыть карту в редакторе или сразу сыграть на ней"
	var list: PopupMenu = _menu.get_popup()
	list.add_separator("Открыть в редакторе")
	for i in MAPS.size():
		list.add_item(MAPS[i][0], i)
	list.add_separator("Сыграть на карте")
	for i in MAPS.size():
		list.add_item(MAPS[i][0], PLAY + i)
	list.id_pressed.connect(_on_chosen)
	add_control_to_container(CONTAINER_TOOLBAR, _menu)


func _exit_tree() -> void:
	remove_control_from_container(CONTAINER_TOOLBAR, _menu)
	_menu.queue_free()


func _on_chosen(id: int) -> void:
	if id >= PLAY:
		EditorInterface.play_custom_scene(MAPS[id - PLAY][1])
		return
	EditorInterface.open_scene_from_path(MAPS[id][1])
	EditorInterface.set_main_screen_editor("3D")
