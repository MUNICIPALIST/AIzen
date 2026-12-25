class_name BaseMenu
extends CanvasLayer
## Окно базы (H): уровень крепости слева, исследования справа.
## Всё покупается за общие кредиты команды и действует до конца боя.

@export var waves: DefenseWaves
@export var commander: Commander

const STAGE: PackedScene = preload("res://scenes/defense/model_stage.tscn")
const FORT: PackedScene = preload("res://assets/models/center_base/fort.glb")

var _rows: Dictionary[String, Array] = {}
var _stage: ModelStage
## База, за которой следим: у красных она своя.
var _town: CoreTown


func _ready() -> void:
	add_to_group("player_ui")
	%Window.hide()
	%Window.add_to_group("menu_window")
	for id: String in CoreTown.RESEARCH:
		_add_row(id)
	%LevelButton.pressed.connect(waves.request_base.bind("level"))
	%CloseButton.pressed.connect(close)
	commander.get_node("%BaseButton").pressed.connect(open)
	waves.all_waves_cleared.connect(close)
	waves.team_defeated.connect(close)
	waves.match_restarted.connect(close)


func watch(_hero: Player) -> void:
	pass


## Окно ловит Esc раньше меню паузы.
func _input(event: InputEvent) -> void:
	if not %Window.visible:
		return
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("base") or event.is_action_pressed("commander"):
		close()
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("base") and commander.is_controlled() and (commander.mode < Commander.Mode.TURRET or commander.mode == Commander.Mode.BRIDGE):
		open()


func open() -> void:
	if Player.find_local(get_tree()) == null or waves.outcome != WaveManager.Outcome.NONE:
		return
	if _town and _town.changed.is_connected(_on_changed):
		_town.changed.disconnect(_on_changed)
	_town = waves.get_own_core().town
	_town.changed.connect(_on_changed)
	%Window.show()
	commander.set_controlled(false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_stage = STAGE.instantiate()
	%View.add_child(_stage)
	_show_model()
	_update()


func close() -> void:
	if not %Window.visible:
		return
	%Window.hide()
	_town.changed.disconnect(_on_changed)
	# Закрытое окно не должно занимать видеокарту.
	_stage.queue_free()
	if waves.outcome == WaveManager.Outcome.NONE:
		commander.set_controlled(true)


func _process(_delta: float) -> void:
	if %Window.visible:
		_update()


func _on_changed() -> void:
	%BuySound.play()
	_show_model()
	_update()


## Крепость такой, какой она станет после покупки.
func _show_model() -> void:
	var model: Node3D = FORT.instantiate()
	var shown: int = mini(_town.level + 1, CoreTown.MAX_LEVEL)
	for i in range(1, 6):
		model.find_child("L%d" % i).visible = i <= shown
	model.find_child("Halo").visible = shown >= 5
	_stage.show_model(model)


func _add_row(id: String) -> void:
	var data: Array = CoreTown.RESEARCH[id]
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var texts := VBoxContainer.new()
	texts.custom_minimum_size.x = 310.0
	texts.add_theme_constant_override("separation", 0)
	texts.add_child(_make_label(data[0], 17, Color.WHITE))
	var hint: Label = _make_label("", 13, Color(0.75, 0.83, 0.92))
	texts.add_child(hint)
	row.add_child(texts)
	var steps: Label = _make_label("", 17, Color(1.0, 0.82, 0.3))
	steps.custom_minimum_size.x = 90.0
	row.add_child(steps)
	var button := Button.new()
	button.custom_minimum_size = Vector2(170, 40)
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 14)
	button.pressed.connect(waves.request_base.bind(id))
	row.add_child(button)
	%Rows.add_child(row)
	_rows[id] = [hint, steps, button]


func _make_label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label


func _update() -> void:
	var level: int = _town.level
	%Title.text = "База: уровень %d" % level
	%Money.text = "Кредиты: %d" % waves.credits
	%Steps.text = "★".repeat(level) + "☆".repeat(CoreTown.MAX_LEVEL - level)
	var is_last: bool = level == CoreTown.MAX_LEVEL
	var next: int = mini(level + 1, CoreTown.MAX_LEVEL)
	%Numbers.text = tr("Здоровье: %d → %d") % [_town.get_health(), _town.get_health(next)] + "\n" + tr("Доход в минуту: %d → %d") % [roundi(_town.get_income() * 60.0), roundi(_town.get_income(next) * 60.0)]
	%News.text = "Крепость построена полностью." if is_last else CoreTown.NEWS[next - 1]
	var price: int = _town.get_price("level")
	%LevelButton.text = "Лучший уровень" if is_last else "Улучшить базу: %d" % price
	%LevelButton.disabled = is_last or waves.credits < price
	for id: String in _rows:
		var rank: int = _town.ranks[id]
		var step: float = CoreTown.RESEARCH[id][3] * 100.0
		_rows[id][0].text = tr(CoreTown.RESEARCH[id][1]) + ": +%d%%" % roundi(step * rank) + ("" if rank == CoreTown.MAX_LEVEL else " → +%d%%" % roundi(step * (rank + 1)))
		_rows[id][1].text = "●".repeat(rank) + "○".repeat(CoreTown.MAX_LEVEL - rank)
		var problem: String = _town.get_problem(id)
		_rows[id][2].text = problem if problem else "Купить: %d" % _town.get_price(id)
		_rows[id][2].disabled = problem != "" or waves.credits < _town.get_price(id)
