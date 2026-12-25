class_name BossIntro
extends CanvasLayer
## Короткая сцена появления титана: чёрные полосы, камера смотрит на него
## снизу вверх. Любой выстрел или прыжок её пропускает.

const TIME: float = 4.0
const BAR: float = 80.0

var _boss: Boss
var _hero: Player
var _camera := Camera3D.new()
var _time: float = 0.0
var _hidden: Array = []
var _from: Vector3
var _to: Vector3


static func start(boss: Boss, hero: Player) -> void:
	var scene := BossIntro.new()
	scene._boss = boss
	scene._hero = hero
	boss.get_tree().current_scene.add_child(scene)


func _ready() -> void:
	layer = 20
	for is_top: bool in [true, false]:
		var bar := ColorRect.new()
		bar.color = Color.BLACK
		bar.set_anchors_preset(Control.PRESET_TOP_WIDE if is_top else Control.PRESET_BOTTOM_WIDE)
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(bar)
		var tween: Tween = create_tween()
		tween.tween_property(bar, "offset_bottom" if is_top else "offset_top", BAR if is_top else -BAR, 0.3)
	_add_text("ТИТАН", 54, -190.0, Color(1.0, 0.35, 0.25))
	_add_text("Сначала отстрели два синих генератора на плечах", 20, -118.0, Color.WHITE)

	_hide_screen(true)
	add_child(_camera)
	_camera.fov = 62.0
	_camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var way: Vector3 = (_hero.global_position - _boss.global_position) * Vector3(1, 0, 1)
	way = way.normalized() if way.length() > 1.0 else Vector3.BACK
	_from = _find_free(way.rotated(Vector3.UP, 0.5) * 21.0 + Vector3.UP * 9.0)
	_to = _find_free(way.rotated(Vector3.UP, -0.1) * 13.0 + Vector3.UP * 7.5)
	_hero.set_controlled(false)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_camera.global_position = _from
	_camera.make_current()


## Камера не должна оказаться внутри скалы.
func _find_free(offset: Vector3) -> Vector3:
	var center: Vector3 = _boss.global_position + Vector3.UP * 4.0
	var point: Vector3 = _boss.global_position + offset
	var query := PhysicsRayQueryParameters3D.create(center, point, 1)
	var hit: Dictionary = _boss.get_world_3d().direct_space_state.intersect_ray(query)
	return hit.position.lerp(center, 0.12) if hit else point


func _add_text(text: String, size: int, top: float, color: Color) -> void:
	var label := Label.new()
	label.text = text
	label.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	label.offset_top = top
	label.offset_bottom = top + size * 1.5
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	label.add_theme_constant_override("outline_size", 8)
	label.modulate.a = 0.0
	add_child(label)
	var tween: Tween = label.create_tween()
	tween.tween_interval(1.9)
	tween.tween_property(label, "modulate:a", 1.0, 0.25)


func _process(delta: float) -> void:
	_time += delta
	if _time >= TIME or not is_instance_valid(_boss) or not _hero.health.is_alive():
		_finish()
		return
	_camera.global_position = _from.lerp(_to, smoothstep(0.0, 1.0, _time / TIME))
	# Пока титан падает, смотрим в небо.
	var eye: Vector3 = _boss.global_position + Vector3.UP * minf(4.0 + _boss._visual.position.y, 16.0)
	var shake := Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * 0.25 * clampf(1.0 - absf(_time - 2.0), 0.0, 1.0)
	_camera.look_at(eye + shake)


func _unhandled_input(event: InputEvent) -> void:
	if _time > 0.5 and (event.is_action_pressed("shoot") or event.is_action_pressed("jump")):
		get_viewport().set_input_as_handled()
		_finish()


## Убирает с экрана всё, кроме самой сцены.
func _hide_screen(value: bool) -> void:
	for node: Node in get_tree().get_nodes_in_group("player_ui"):
		var layers: Array[Node] = node.find_children("*", "CanvasLayer", true, false)
		layers.append(node)
		for item: Node in layers:
			if item is CanvasLayer and not item is GameMenu:
				if value and item.visible:
					item.hide()
					_hidden.append(item)
	if not value:
		for item: Variant in _hidden:
			if is_instance_valid(item):
				item.show()


func _exit_tree() -> void:
	_hide_screen(false)


func _finish() -> void:
	set_process(false)
	if is_instance_valid(_hero):
		_hero.get_camera().make_current()
		_hero.set_controlled(_hero.health.is_alive())
	queue_free()
