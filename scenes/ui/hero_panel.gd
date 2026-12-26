class_name HeroPanel
extends Control
## Экран «Боец» в главном меню: карусель бойцов и краски выбранного.
## Описания и цвета лежат в HeroSkins, выбор хранит GameSettings.

const CAROUSEL: PackedScene = preload("res://scenes/ui/hero_carousel.tscn")
## Мышь сдвинули меньше, чем на столько, — это нажатие, а не вращение.
const CLICK_MOVE: float = 6.0

signal closed

var _carousel: HeroCarousel
var _order: Array[int] = []
var _place: int = 0
var _colors: Array[Button] = []
var _glows: Array[Button] = []
var _patterns: Array[Button] = []
var _dots: Array[Button] = []
var _moved: float = 0.0


func _ready() -> void:
	hide()
	# Новые бойцы впереди, прежний робот в конце.
	for i in HeroSkins.LIST.size():
		_order.append((i + 1) % HeroSkins.LIST.size())
	%BackButton.pressed.connect(close)
	%ChooseButton.pressed.connect(_choose)
	%Previous.pressed.connect(_step.bind(-1))
	%Next.pressed.connect(_step.bind(1))
	%RandomButton.pressed.connect(_mix)
	%ResetButton.pressed.connect(_reset)
	%View.gui_input.connect(_on_view_input)
	resized.connect(_fit_view)
	for i in HeroSkins.COLORS.size():
		var row: Array = HeroSkins.COLORS[i]
		_colors.append(_add_swatch(%Colors, row[0], [row[1], row[2]], _change.bind("color", i)))
	for i in HeroSkins.GLOWS.size():
		var row: Array = HeroSkins.GLOWS[i]
		_glows.append(_add_swatch(%Glows, row[0], [row[1]], _change.bind("glow", i)))
	for i in HeroSkins.PATTERNS.size():
		var button := Button.new()
		button.text = HeroSkins.PATTERNS[i]
		button.toggle_mode = true
		button.focus_mode = Control.FOCUS_NONE
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.theme_type_variation = &"Segment"
		button.pressed.connect(_change.bind("pattern", i))
		%Patterns.add_child(button)
		_patterns.append(button)
	for i in _order.size():
		var dot := Button.new()
		dot.custom_minimum_size = Vector2(22, 8)
		dot.toggle_mode = true
		dot.focus_mode = Control.FOCUS_NONE
		dot.tooltip_text = HeroSkins.LIST[_order[i]].title
		dot.pressed.connect(_show_place.bind(i))
		for state: String in ["normal", "hover", "pressed", "hover_pressed"]:
			var box := StyleBoxFlat.new()
			box.bg_color = {"normal": Color(1, 1, 1, 0.2), "hover": Color(1, 1, 1, 0.45)}.get(state, Color(0.35, 0.8, 1.0))
			box.set_corner_radius_all(3)
			dot.add_theme_stylebox_override(state, box)
		%Dots.add_child(dot)
		_dots.append(dot)


func open() -> void:
	show()
	_place = _order.find(GameSettings.skin)
	_carousel = CAROUSEL.instantiate()
	_carousel.order = _order
	%View.add_child(_carousel)
	_fit_view()
	_carousel.open_at(_place)
	_refresh()
	%ChooseButton.grab_focus(true)


func close() -> void:
	if not visible:
		return
	hide()
	# Закрытый экран не должен занимать видеокарту.
	_carousel.queue_free()
	GameSettings.save_file()
	closed.emit()


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_cancel"):
		close()
	elif event.is_action_pressed("ui_left", true) or event.is_action_pressed("move_left"):
		_step(-1)
	elif event.is_action_pressed("ui_right", true) or event.is_action_pressed("move_right"):
		_step(1)
	else:
		return
	get_viewport().set_input_as_handled()


## Меню растянуто под экран, а модель рисуем в настоящих точках: иначе на
## большом мониторе она была бы мутной.
func _fit_view() -> void:
	var sharp: float = maxf(get_viewport().get_screen_transform().get_scale().x, 0.1)
	%View.scale = Vector2.ONE / sharp
	%View.size = size * sharp


func _step(way: int) -> void:
	_show_place(posmod(_place + way, _order.size()))


func _show_place(place: int) -> void:
	_place = place
	_carousel.show_place(place)
	_refresh()


func _get_skin() -> int:
	return _order[_place]


func _refresh() -> void:
	var skin: int = _get_skin()
	var look: int = GameSettings.get_look(skin)
	var row: Dictionary = HeroSkins.LIST[skin]
	%Name.text = row.title
	%Role.text = row.role
	%Text.text = row.text
	%Count.text = "%d / %d" % [_place + 1, _order.size()]
	_mark(_colors, HeroSkins.get_color(look))
	_mark(_glows, HeroSkins.get_glow(look))
	_mark(_patterns, HeroSkins.get_pattern(look))
	_mark(_dots, _place)
	%ColorName.text = HeroSkins.COLORS[HeroSkins.get_color(look)][0]
	%GlowName.text = HeroSkins.GLOWS[HeroSkins.get_glow(look)][0]
	# У прежнего робота своя готовая раскраска.
	var can_paint: bool = not row.file.is_empty()
	%Paint.visible = can_paint
	var is_chosen: bool = skin == GameSettings.skin
	%ChooseButton.text = "Выбран" if is_chosen else "Выбрать"
	%ChooseButton.disabled = is_chosen
	_carousel.set_glow(look)


func _mark(buttons: Array[Button], index: int) -> void:
	for i in buttons.size():
		buttons[i].set_pressed_no_signal(i == index)


func _change(part: String, value: int) -> void:
	var look: int = GameSettings.get_look(_get_skin())
	var parts: Dictionary = {"color": HeroSkins.get_color(look), "glow": HeroSkins.get_glow(look), "pattern": HeroSkins.get_pattern(look)}
	parts[part] = value
	_wear(HeroSkins.pack(_get_skin(), parts.color, parts.glow, parts.pattern))


func _mix() -> void:
	_wear(HeroSkins.pack(_get_skin(), randi() % HeroSkins.COLORS.size(), randi() % HeroSkins.GLOWS.size(), randi() % HeroSkins.PATTERNS.size()))


func _reset() -> void:
	_wear(HeroSkins.get_default(_get_skin()))


func _wear(look: int) -> void:
	GameSettings.set_look(_get_skin(), look)
	_carousel.paint(_place, look)
	_refresh()


func _choose() -> void:
	GameSettings.skin = _get_skin()
	GameSettings.save_file()
	_refresh()


## Протянуть — повернуть, колесо — ближе, нажать на соседа — выбрать его.
func _on_view_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		_moved += absf(event.relative.x)
		_carousel.drag(event.relative.x * %View.scale.x)
	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			_carousel.zoom(0.9)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			_carousel.zoom(1.1)
		elif event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_moved = 0.0
				return
			var side: float = event.position.x / %View.size.x - 0.5
			if _moved < CLICK_MOVE and absf(side) > 0.12:
				_step(signi(roundi(side * 100.0)))


## Кнопка-образец: цвет плит и полоска цвета вставок.
func _add_swatch(parent: Node, title: String, colors: Array, action: Callable) -> Button:
	var button := Button.new()
	button.custom_minimum_size = Vector2(44, 38)
	button.toggle_mode = true
	button.focus_mode = Control.FOCUS_NONE
	button.tooltip_text = title
	button.pressed.connect(action)
	for i in colors.size():
		var strip := ColorRect.new()
		strip.color = colors[i]
		strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		strip.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 5)
		if i == 1:
			strip.anchor_top = 0.68
			strip.offset_top = 0.0
		button.add_child(strip)
	parent.add_child(button)
	return button
