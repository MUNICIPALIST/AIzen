class_name BestiaryPanel
extends Control
## Энциклопедия врагов: список, модель, которую крутят мышью, и советы.
## Тексты лежат в scripts/bestiary.gd, числа берутся из сцен врагов.

const STAGE: PackedScene = preload("res://scenes/defense/model_stage.tscn")
const DANGER_COLOR := Color(1.0, 0.42, 0.25)
const MARK_COLOR := Color(1.0, 0.16, 0.08, 0.5)
## Полоска заполнена целиком при таком числе. Здоровье у врагов
## отличается в сотню раз, поэтому его полоска растёт медленнее.
const FULL_HEALTH: float = 280.0
const FULL_DAMAGE: float = 8.0
const FULL_SPEED: float = 6.5
const FULL_RANGE: float = 40.0

signal closed

var _shown: String = ""
var _stage: ModelStage
var _player: AnimationPlayer
var _marks: Array[MeshInstance3D] = []
var _buttons: Dictionary[String, Button] = {}
## Движение, которое повторяется само. Остальные после конца возвращаются к нему.
var _rest_clip: String = ""


func _ready() -> void:
	hide()
	%BackButton.pressed.connect(close)
	%View.gui_input.connect(_on_view_input)
	%WeakButton.toggled.connect(_show_mark)
	_fill_list()


func open() -> void:
	show()
	_stage = STAGE.instantiate()
	%View.add_child(_stage)
	_show_enemy(_shown if _shown else Bestiary.LIST.keys()[0])
	_buttons[_shown].grab_focus(true)


func close() -> void:
	if not visible:
		return
	hide()
	# Закрытый экран не должен занимать видеокарту.
	_stage.queue_free()
	_player = null
	_marks.clear()
	closed.emit()


func _input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


func _fill_list() -> void:
	var group := ButtonGroup.new()
	for i in Bestiary.GROUPS.size():
		var head := Label.new()
		head.text = Bestiary.GROUPS[i]
		head.theme_type_variation = &"Caption"
		%List.add_child(head)
		var grid := GridContainer.new()
		grid.columns = 2
		%List.add_child(grid)
		for id: String in Bestiary.LIST:
			if Bestiary.LIST[id].group != i:
				continue
			var button := Button.new()
			button.text = Bestiary.LIST[id].title
			button.theme_type_variation = &"Slot"
			button.custom_minimum_size = Vector2(112, 25)
			button.add_theme_font_size_override("font_size", 12 if tr(button.text).length() < 14 else 10)
			button.clip_text = true
			button.toggle_mode = true
			button.button_group = group
			button.pressed.connect(_show_enemy.bind(id))
			grid.add_child(button)
			_buttons[id] = button


func _show_enemy(id: String) -> void:
	_shown = id
	_buttons[id].button_pressed = true
	var info: Dictionary = Bestiary.LIST[id]
	%EnemyTitle.text = info.title
	%Danger.text = "●".repeat(Bestiary.DANGER[id]) + "○".repeat(5 - Bestiary.DANGER[id])
	%About.text = info.about
	%Attack.text = info.attack
	%Weak.text = info.weak
	%Tip.text = info.tip
	var enemy: Robot = Bestiary.get_scene(id).instantiate()
	_show_numbers(enemy)
	_show_model(enemy)
	enemy.free()
	_fill_clips(info.clips)


func _show_numbers(enemy: Robot) -> void:
	var life: int = enemy.get_node("Health").maximum
	_set_bar(%HealthBar, %HealthNumber, sqrt(life / FULL_HEALTH), str(life))
	_set_bar(%DamageBar, %DamageNumber, enemy.damage / FULL_DAMAGE, str(enemy.damage))
	_set_bar(%SpeedBar, %SpeedNumber, enemy.walk_speed / FULL_SPEED, tr("%.1f м/с") % enemy.walk_speed)
	_set_bar(%RangeBar, %RangeNumber, enemy.attack_range / FULL_RANGE, tr("%d м") % roundi(enemy.attack_range))
	%Bounty.text = "Награда: %d" % enemy.bounty


func _set_bar(bar: ProgressBar, number: Label, share: float, text: String) -> void:
	bar.create_tween().tween_property(bar, "value", clampf(share, 0.03, 1.0) * 100.0, 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	number.text = text


## Берём из сцены врага только то, что видно. Думать и стрелять здесь некому.
func _show_model(enemy: Robot) -> void:
	var holder := Node3D.new()
	var model: Node3D = enemy.get_node("Visual/Model")
	model.get_parent().remove_child(model)
	model.owner = null
	holder.add_child(model)
	if enemy.rigid:
		enemy.rigid.apply(model)
	if enemy is Monster:
		enemy.paint_model(model)
		enemy.pose_model(model)
	_player = model.find_children("*", "AnimationPlayer", true, false)[0]
	_player.animation_finished.connect(_on_clip_finished)
	_stage.show_model(holder)
	# Метки и подставку добавляем позже: по ним кадр подгонять не нужно.
	_marks.clear()
	_marks.append(_make_mark(enemy.head_point, enemy.head_radius))
	if enemy is Boss:
		# Сначала отстреливают первые две детали.
		for i in 2:
			_marks.append(_make_mark(enemy.parts[i], enemy.part_radius))
	for mark in _marks:
		holder.add_child(mark)
	_show_mark(%WeakButton.button_pressed)
	if enemy.get("hover_height") == null or enemy.hover_height <= 0.0:
		holder.add_child(_make_floor(maxf(enemy.aim_height, 0.8)))


## Светлый круг под ногами: видно, что враг стоит, а не висит.
func _make_floor(size: float) -> MeshInstance3D:
	var disc := CylinderMesh.new()
	disc.top_radius = size * 0.95
	disc.bottom_radius = size
	disc.height = 0.04 * size
	disc.radial_segments = 72
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color(0.12, 0.12, 0.125)
	disc.material = material
	var stand := MeshInstance3D.new()
	stand.mesh = disc
	stand.position.y = -0.02 * size
	return stand


func _make_mark(point: Vector3, radius: float) -> MeshInstance3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.no_depth_test = true
	material.albedo_color = MARK_COLOR
	var ball := SphereMesh.new()
	ball.radius = radius
	ball.height = radius * 2.0
	ball.material = material
	var mark := MeshInstance3D.new()
	mark.mesh = ball
	mark.position = point
	return mark


func _show_mark(is_on: bool) -> void:
	for mark in _marks:
		mark.visible = is_on


func _fill_clips(clips: Array) -> void:
	for child: Node in %Clips.get_children():
		child.free()
	var group := ButtonGroup.new()
	_rest_clip = clips[0][1]
	for clip: Array in clips:
		var button := Button.new()
		button.text = clip[0]
		button.theme_type_variation = &"Segment"
		button.toggle_mode = true
		button.button_group = group
		button.add_theme_font_size_override("font_size", 12)
		button.pressed.connect(_play.bind(clip[1]))
		%Clips.add_child(button)
	%Clips.get_child(0).set_pressed_no_signal(true)
	_play(_rest_clip)


func _play(clip: String) -> void:
	_player.play(clip, 0.2)
	_player.seek(0.0)


## Ход повторяется, пока не выберут другое. Падение показываем ещё раз с начала.
func _on_clip_finished(clip: StringName) -> void:
	if clip == &"TurnOff":
		await get_tree().create_timer(0.9).timeout
	if is_instance_valid(_player) and _player.assigned_animation == clip:
		_play(clip)


func _on_view_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		_stage.drag(event.relative.x, event.relative.y)
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_stage.zoom(0.9)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_stage.zoom(1.11)
