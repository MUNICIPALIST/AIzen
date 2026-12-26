extends Control
## Экран «Управление»: какая клавиша что делает.
## Один и тот же в главном меню и в меню паузы.

const GROUPS: Dictionary[String, Array] = {
	"Герой": [
		["W A S D", "идти"], ["Shift", "бег, в прицеле — задержать дыхание"], ["Ctrl", "присесть, на бегу — подкат"], ["C", "перекат: в нём не попасть"], ["X", "удар; к слабому врагу влетает и добивает"], ["Z", "лечь и встать"], ["Пробел", "прыжок; у стены держи W — залезешь"], ["Shift + прыжок", "вдоль стены — бег по стене"],
		["ЛКМ / ПКМ", "огонь / прицел"], ["R", "перезарядка"], ["V", "вид из глаз"], ["Esc", "меню"], ["F11", "полный экран"], ["F4", "все данные: сеть, FPS, место"],
		["В технике", "ЛКМ и ПКМ — два оружия, Shift — форсаж"], ["В небе", "Пробел и Ctrl — выше и ниже"],
	],
	"Оборона и две базы": [
		["Tab", "командир: вид сверху"], ["1 – 9, 0", "сменить оружие"], ["G", "граната"], ["N", "ядерный заряд из магазина"], ["Q", "способность"],
		["F", "верстак: прицелы и обвесы"], ["B", "магазин"], ["T", "прокачка"], ["H", "база: уровни и исследования"], ["M", "большая карта: где враги"], ["Пробел в воздухе", "держи — летишь на джетпаке"], ["E", "сесть в башню, в машину или вселиться в бойца"], ["Enter", "начать волну сразу"], ["F1 – F3", "взять усиление между волнами"], ["Ящик с неба", "постой рядом 3 секунды — награда всем"],
	],
	"Командир": [
		["1 – 7", "построить башню"], ["Клик", "выбрать и улучшить башню"], ["X", "продать башню"], ["R", "удар с орбиты"],
		["W A S D", "камера, колёсико — ближе"], ["5 – 9", "нанять бойцов, у героя с Alt"], ["C", "путь бойцов, у героя с Alt"], ["Y, U, I", "армии: в атаку, защищать базу, ко мне"],
		["E у базы", "командный мостик, со 2 уровня базы"], ["ЛКМ / ПКМ там", "пушки / держи — захват целей, отпусти — залп"], ["1 – 6, R там", "артобстрел, приказы, главное орудие"], ["Пробел там", "автонаведение"],
	],
}


func _ready() -> void:
	hide()
	%BackButton.pressed.connect(hide)
	for group: String in GROUPS:
		var column := VBoxContainer.new()
		column.add_theme_constant_override("separation", 7)
		%Columns.add_child(column)
		column.add_child(_make_label(group, 19, Color(1.0, 0.72, 0.35)))
		for line: Array in GROUPS[group]:
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 10)
			var key: Label = _make_label(line[0], 15, Color(0.5, 0.86, 1.0))
			key.custom_minimum_size.x = 96.0
			key.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			row.add_child(key)
			var text: Label = _make_label(line[1], 15, Color.WHITE)
			text.custom_minimum_size.x = 196.0
			text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			row.add_child(text)
			column.add_child(row)


## Esc закрывает этот экран, а не меню под ним.
func _input(event: InputEvent) -> void:
	if is_visible_in_tree() and event.is_action_pressed("ui_cancel"):
		hide()
		get_viewport().set_input_as_handled()


func _make_label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label
