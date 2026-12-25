class_name ModelStage
extends SubViewport
## Маленькая сцена со своим светом и камерой: показывает одну модель.
## Нужна магазину и кнопкам стройки. Картинку берут через get_texture().

## Насколько модель меньше кадра.
const MARGIN: float = 1.12

## Сама крутится, пока её не трогают мышью.
var is_spinning: bool = true
## Куда повернуть модель сначала, в радианах.
var start_yaw: float = 0.6

var _model: Node3D
var _rest: float = 0.0


func _process(delta: float) -> void:
	_rest -= delta
	if is_spinning and _rest <= 0.0:
		$Turntable.rotation.y += delta * 0.5


func has_model() -> bool:
	return _model != null


## Ставит модель так, чтобы она целиком была в кадре.
func show_model(model: Node3D, yaw: float = start_yaw) -> void:
	if _model:
		_model.queue_free()
	_model = model
	$Turntable.add_child(model)
	$Turntable.rotation.y = yaw
	var box: AABB = _measure(model)
	model.position = -box.get_center()
	# Крутим вокруг вертикали, поэтому важна самая широкая сторона.
	var width: float = Vector2(box.size.x, box.size.z).length() * minf(1.0, float(size.y) / size.x)
	var fit: float = maxf(box.size.y, width) * 0.5 * MARGIN
	$Camera.position.z = fit / tan(deg_to_rad($Camera.fov * 0.5)) + box.size.z * 0.25
	$Camera.position.y = $Camera.position.z * 0.22
	$Camera.look_at_from_position($Camera.position, Vector3.ZERO)


## Для фигур с костями: размеры в файле не совпадают с тем, как они стоят.
func show_figure(model: Node3D, height: float, yaw: float) -> void:
	_model = model
	$Turntable.add_child(model)
	$Turntable.rotation.y = yaw
	model.position.y = -height * 0.5
	$Camera.position = Vector3(0.0, 0.25, height * 0.5 * MARGIN / tan(deg_to_rad($Camera.fov * 0.5)) + 0.3)
	$Camera.look_at_from_position($Camera.position, Vector3.ZERO)


func turn_to(yaw: float) -> void:
	_rest = 3.0
	create_tween().tween_property($Turntable, "rotation:y", $Turntable.rotation.y + angle_difference($Turntable.rotation.y, yaw), 0.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


## Второе число наклоняет модель: можно заглянуть сверху и снизу.
func drag(pixels: float, tilt: float = 0.0) -> void:
	_rest = 2.5
	$Turntable.rotation.y += pixels * 0.012
	$Turntable.rotation.x = clampf($Turntable.rotation.x + tilt * 0.008, -0.6, 0.9)


## Меньше единицы — ближе.
func zoom(factor: float) -> void:
	_rest = 2.5
	$Camera.fov = clampf($Camera.fov * factor, 9.0, 40.0)


## Один снимок для кнопки. Потом сцена со светом и камерой удаляется сама:
## иначе полтора десятка таких сцен держат 150 МБ видеопамяти.
func take_picture(model: Node3D, side: int) -> Texture2D:
	size = Vector2i(side, side)
	is_spinning = false
	set_process(false)
	show_model(model)
	render_target_update_mode = SubViewport.UPDATE_ONCE
	var picture := ImageTexture.create_from_image(Image.create_empty(side, side, false, Image.FORMAT_RGBA8))
	_keep_picture(picture)
	return picture


func _keep_picture(picture: ImageTexture) -> void:
	if DisplayServer.get_name() != "headless":
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		if not is_inside_tree():
			return
		var image: Image = get_texture().get_image()
		if image and not image.is_empty():
			image.convert(Image.FORMAT_RGBA8)
			picture.update(image)
	queue_free()


func _measure(root: Node3D) -> AABB:
	var box := AABB()
	for mesh: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		var place := Transform3D.IDENTITY
		var node: Node3D = mesh
		var is_shown: bool = true
		while node != root:
			is_shown = is_shown and node.visible
			place = node.transform * place
			node = node.get_parent()
		if not is_shown:
			continue
		var part: AABB = place * mesh.mesh.get_aabb()
		box = part if box.size == Vector3.ZERO else box.merge(part)
	return box
