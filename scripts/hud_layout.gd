class_name HudLayout
extends RefCounted
## Где и какого размера стоят части экрана боя. Игрок двигает их в настройках
## («Настроить экран»), а сцены только говорят, какие узлы к какой части
## относятся: HudLayout.bind("map", [узел]).

## Экран, для которого записаны места ниже.
const SCREEN := Vector2(1152, 648)
## Подпись, место на экране, к какому краю прижато и обычный размер.
const BLOCKS: Dictionary[String, Dictionary] = {
	"map": {"title": "Мини-карта", "rect": Rect2(20, 44, 204, 204), "side": Vector2(0, 0), "size": 0.8},
	"base": {"title": "База и волна", "rect": Rect2(400, 10, 352, 80), "side": Vector2(0.5, 0), "size": 0.85},
	"money": {"title": "Кредиты", "rect": Rect2(922, 10, 218, 48), "side": Vector2(1, 0), "size": 0.85},
	"mission": {"title": "Задание", "rect": Rect2(20, 256, 300, 66), "side": Vector2(0, 0), "size": 0.85},
	"army": {"title": "Армия", "rect": Rect2(20, 256, 204, 40), "side": Vector2(0, 0.4), "size": 0.9},
	"health": {"title": "Здоровье", "rect": Rect2(20, 566, 268, 62), "side": Vector2(0, 1), "size": 0.85},
	"tips": {"title": "Отсчёт волны", "rect": Rect2(376, 596, 400, 32), "side": Vector2(0.5, 1), "size": 0.9},
	"weapon": {"title": "Оружие", "rect": Rect2(892, 524, 248, 104), "side": Vector2(1, 1), "size": 0.85},
}
const MIN_SIZE: float = 0.5
const MAX_SIZE: float = 1.6
const GROUP: StringName = &"hud_block"

## Что сдвинул игрок: место, размер и показывать ли.
static var moves: Dictionary[String, Vector2] = {}
static var sizes: Dictionary[String, float] = {}
static var hidden: Dictionary[String, bool] = {}
## Насколько тёмные подложки под цифрами: от 0 до 1.
static var plate: float = 0.55
## Подробный экран: клавиши, список оружия и подсказки внизу.
static var is_full: bool = false


static func reset() -> void:
	moves.clear()
	sizes.clear()
	hidden.clear()
	plate = 0.55
	is_full = false


static func get_size(id: String) -> float:
	return sizes.get(id, BLOCKS[id].size)


## Прямоугольник части на экране такого размера: нужен редактору.
static func get_rect(id: String, screen: Vector2) -> Rect2:
	var block: Dictionary = BLOCKS[id]
	var side: Vector2 = block.side
	var own: Rect2 = block.rect
	var size: float = get_size(id)
	var place: Vector2 = side * screen + (own.position - side * SCREEN) * size + moves.get(id, Vector2.ZERO) * screen
	return Rect2(place, own.size * size)


## Узлы стоят на своих местах, а сдвиг и размер добавляются поверх.
static func bind(id: String, controls: Array) -> void:
	for control: Control in controls:
		control.set_meta(GROUP, id)
		control.add_to_group(GROUP)
		control.get_viewport().size_changed.connect(func() -> void: _place(control), CONNECT_DEFERRED)
		control.item_rect_changed.connect(func() -> void: _place(control))
		_place.call_deferred(control)


static func refresh(tree: SceneTree) -> void:
	for control: Control in tree.get_nodes_in_group(GROUP):
		_place(control)
	tree.call_group("hud_plate", "queue_redraw")


static func _place(control: Control) -> void:
	if not is_instance_valid(control) or not control.is_inside_tree():
		return
	var id: String = control.get_meta(GROUP)
	var screen: Vector2 = control.get_viewport_rect().size
	control.offset_transform_enabled = true
	control.offset_transform_visual_only = false
	control.offset_transform_pivot_ratio = Vector2.ZERO
	control.offset_transform_pivot = BLOCKS[id].side * screen - control.position
	control.offset_transform_scale = Vector2.ONE * get_size(id)
	# Скрытое уводим за край: видимостью узлов управляет сама игра.
	control.offset_transform_position = moves.get(id, Vector2.ZERO) * screen if not hidden.get(id, false) else Vector2(0, -9000)


static func save(file: ConfigFile) -> void:
	file.set_value("hud", "plate", plate)
	file.set_value("hud", "full", is_full)
	for id: String in BLOCKS:
		file.set_value("hud", id, [moves.get(id, Vector2.ZERO), get_size(id), hidden.get(id, false)])


static func load_from(file: ConfigFile) -> void:
	plate = clampf(float(file.get_value("hud", "plate", plate)), 0.0, 1.0)
	is_full = bool(file.get_value("hud", "full", is_full))
	for id: String in BLOCKS:
		var row: Variant = file.get_value("hud", id, [])
		if row is Array and row.size() == 3 and row[0] is Vector2:
			moves[id] = row[0]
			sizes[id] = clampf(float(row[1]), MIN_SIZE, MAX_SIZE)
			hidden[id] = bool(row[2])
