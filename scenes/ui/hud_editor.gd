class_name HudEditor
extends Control
## Редактор экрана боя. Слева уменьшенный экран: части можно таскать мышью,
## колёсиком менять размер, правой кнопкой прятать. Справа то же списком.

var _stage: Control
var _sliders: Dictionary[String, HSlider] = {}
var _checks: Dictionary[String, CheckBox] = {}
var _plate: HSlider
var _full: CheckBox
## Что тащим и за какую точку.
var _held: String = ""


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0.01, 0.02, 0.03, 0.86)
	add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)
	_add_label(box, "Экран боя", 28)
	_add_label(box, "Тащи части мышью. Колёсико — размер, правая кнопка — спрятать.", 15)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 22)
	box.add_child(columns)
	_stage = Control.new()
	_stage.custom_minimum_size = Vector2(624, 351)
	_stage.clip_contents = true
	_stage.draw.connect(_draw_stage)
	_stage.gui_input.connect(_on_stage_input)
	columns.add_child(_stage)
	var rows := GridContainer.new()
	rows.columns = 2
	rows.add_theme_constant_override("h_separation", 10)
	columns.add_child(rows)
	for id: String in HudLayout.BLOCKS:
		var check := CheckBox.new()
		check.text = HudLayout.BLOCKS[id].title
		check.focus_mode = Control.FOCUS_NONE
		check.toggled.connect(func(is_on: bool) -> void:
			HudLayout.hidden[id] = not is_on
			_refresh())
		rows.add_child(check)
		_checks[id] = check
		_sliders[id] = _add_slider(rows, HudLayout.MIN_SIZE, HudLayout.MAX_SIZE, func(value: float) -> void:
			HudLayout.sizes[id] = value
			_refresh())
	var plate_label := Label.new()
	plate_label.text = "Подложка"
	rows.add_child(plate_label)
	_plate = _add_slider(rows, 0.0, 1.0, func(value: float) -> void:
		HudLayout.plate = value
		_refresh())
	_full = CheckBox.new()
	_full.text = "Подробный экран: клавиши и подсказки"
	_full.focus_mode = Control.FOCUS_NONE
	_full.toggled.connect(func(is_on: bool) -> void:
		HudLayout.is_full = is_on
		_refresh())
	box.add_child(_full)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 12)
	box.add_child(buttons)
	_add_button(buttons, "Как было", func() -> void:
		HudLayout.reset()
		_refresh())
	_add_button(buttons, "Готово", close)
	_refresh()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


func close() -> void:
	GameSettings.save_file()
	queue_free()


func _add_label(parent: Node, text: String, font_size: int) -> void:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	parent.add_child(label)


func _add_slider(parent: Node, low: float, high: float, action: Callable) -> HSlider:
	var slider := HSlider.new()
	slider.custom_minimum_size = Vector2(130, 24)
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.focus_mode = Control.FOCUS_NONE
	slider.min_value = low
	slider.max_value = high
	slider.step = 0.05
	slider.value_changed.connect(action)
	parent.add_child(slider)
	return slider


func _add_button(parent: Node, text: String, action: Callable) -> void:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(0, 42)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.pressed.connect(action)
	parent.add_child(button)


func _refresh() -> void:
	for id: String in _sliders:
		_sliders[id].set_value_no_signal(HudLayout.get_size(id))
		_checks[id].set_pressed_no_signal(not HudLayout.hidden.get(id, false))
	_plate.set_value_no_signal(HudLayout.plate)
	_full.set_pressed_no_signal(HudLayout.is_full)
	_stage.queue_redraw()
	HudLayout.refresh(get_tree())


## Части рисуем так, будто экран 1152 на 648, и уменьшаем.
func _get_shape(id: String) -> Rect2:
	var part: float = _stage.size.x / HudLayout.SCREEN.x
	var rect: Rect2 = HudLayout.get_rect(id, HudLayout.SCREEN)
	return Rect2(rect.position * part, rect.size * part)


func _draw_stage() -> void:
	_stage.draw_rect(Rect2(Vector2.ZERO, _stage.size), Color(0.09, 0.12, 0.15))
	_stage.draw_rect(Rect2(Vector2.ZERO, _stage.size), Color(0.35, 0.75, 0.95, 0.5), false, 1.0)
	var middle: Vector2 = _stage.size * 0.5
	_stage.draw_line(middle - Vector2(8, 0), middle + Vector2(8, 0), Color(1, 1, 1, 0.5))
	_stage.draw_line(middle - Vector2(0, 8), middle + Vector2(0, 8), Color(1, 1, 1, 0.5))
	var font: Font = get_theme_default_font()
	for id: String in HudLayout.BLOCKS:
		var shape: Rect2 = _get_shape(id)
		var is_on: bool = not HudLayout.hidden.get(id, false)
		var color: Color = Color(1.0, 0.78, 0.3) if id == _held else Color(0.35, 0.8, 1.0) if is_on else Color(0.5, 0.5, 0.5, 0.6)
		_stage.draw_rect(shape, Color(color, 0.22 if is_on else 0.06))
		_stage.draw_rect(shape, color, false, 1.5)
		_stage.draw_string(font, shape.position + Vector2(5, 14), tr(HudLayout.BLOCKS[id].title), HORIZONTAL_ALIGNMENT_LEFT, shape.size.x - 6, 11, color)


func _on_stage_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and _held:
		_move_by(_held, event.relative)
		return
	if event is not InputEventMouseButton:
		return
	if not event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			_held = ""
			_stage.queue_redraw()
		return
	var id: String = ""
	for each: String in HudLayout.BLOCKS:
		if _get_shape(each).grow(3.0).has_point(event.position):
			id = each
	if id.is_empty():
		return
	match event.button_index:
		MOUSE_BUTTON_LEFT:
			_held = id
		MOUSE_BUTTON_RIGHT:
			HudLayout.hidden[id] = not HudLayout.hidden.get(id, false)
		MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
			var step: float = 0.05 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -0.05
			HudLayout.sizes[id] = clampf(HudLayout.get_size(id) + step, HudLayout.MIN_SIZE, HudLayout.MAX_SIZE)
	_refresh()


## Двигает часть, не выпуская её за край экрана.
func _move_by(id: String, step: Vector2) -> void:
	var shape: Rect2 = _get_shape(id)
	var place: Vector2 = (shape.position + step).clamp(Vector2.ZERO, (_stage.size - shape.size).max(Vector2.ZERO))
	HudLayout.moves[id] = HudLayout.moves.get(id, Vector2.ZERO) + (place - shape.position) / _stage.size
	_refresh()
