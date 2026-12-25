class_name Blast
extends Node3D
## Взрыв: вспышка, клубы огня, дым, искры, комья земли, кольцо пыли и ударная
## волна. Как это выглядит, настроено в blast.tscn. Пыль берёт цвет у земли.
## Узлы взрыва не создаются каждый раз заново, а ждут следующего: так нет рывков.

enum Look { FIRE, PLASMA, VOID }

const BIG_SOUND: AudioStream = preload("res://assets/audio/blast_big.wav")
## Больше взрывов сразу не бывает: новый забирает самый старый.
const MAX_COUNT: int = 9
## Дальше этого расстояния мелочь не видно, рисуем только огонь и дым.
const FAR: float = 70.0
## Горячий цвет, остывающий, дым.
const COLORS: Dictionary[int, Array] = {
	Look.PLASMA: [Color(0.55, 0.9, 1.0), Color(0.05, 0.3, 1.0), Color(0.12, 0.15, 0.2)],
	Look.VOID: [Color(0.95, 0.6, 1.0), Color(0.35, 0.05, 0.95), Color(0.07, 0.05, 0.11)],
}

## Сцену загружаем при первом взрыве, а не через preload: взрыв нужен многим
## скриптам, они ссылаются друг на друга, и Godot отдал бы пустую сцену.
static var _scene: PackedScene
static var _pool: Array = []
static var _materials: Dictionary = {}

var _look: int = Look.FIRE
var _tween: Tween
var _small_sound: AudioStream
var _volume: float

@onready var _flash: MeshInstance3D = $Flash
@onready var _shock: MeshInstance3D = $Shock
@onready var _light: OmniLight3D = $Light
@onready var _sound: AudioStreamPlayer3D = $Sound


static func burst(parent: Node, point: Vector3, size: float, look: Look = Look.FIRE) -> void:
	if Network.mode == Network.Mode.SERVER or parent == null or not parent.is_inside_tree():
		return
	_take(parent.get_tree()).play(point, size, look)


## Готовит взрывы заранее, пока игрок ещё ничего не делает: видеокарта
## собирает шейдеры при первом показе, и в бою это был бы рывок.
static func warm_up(tree: SceneTree, point: Vector3) -> void:
	if Network.mode == Network.Mode.SERVER or tree.current_scene == null:
		return
	for look: Look in [Look.FIRE, Look.PLASMA, Look.VOID]:
		_take(tree)._show(point, 0.01, look)


static func _take(tree: SceneTree) -> Blast:
	_pool = _pool.filter(func(old: Variant) -> bool: return is_instance_valid(old) and old.is_inside_tree())
	var blast: Blast = null
	if _pool.size() < MAX_COUNT and not _pool.any(func(old: Blast) -> bool: return not old.is_busy()):
		if _scene == null:
			_scene = load("res://scenes/defense/blast.tscn")
		blast = _scene.instantiate()
		tree.current_scene.add_child(blast)
	else:
		for old: Blast in _pool:
			if not old.is_busy():
				blast = old
				break
		if blast == null:
			blast = _pool[0]
		_pool.erase(blast)
	_pool.append(blast)
	return blast


func _ready() -> void:
	_small_sound = _sound.stream
	_volume = _sound.volume_db


func is_busy() -> bool:
	return _tween != null and _tween.is_running()


func play(point: Vector3, size: float, look: Look = Look.FIRE) -> void:
	CameraShake.add(get_viewport().get_camera_3d(), point, 0.55 * size)
	if size >= 0.6:
		GroundMarks.add_crater(self, point, size)
		get_tree().call_group("map_style", "shake_at", point, size)
	_show(point, size, look)
	_sound.stream = BIG_SOUND if size > 1.8 else _small_sound
	_sound.pitch_scale = randf_range(0.9, 1.1) / sqrt(size)
	_sound.play()


func _show(point: Vector3, size: float, look: int) -> void:
	global_position = point
	scale = Vector3.ONE * size
	_set_look(look)
	var camera: Camera3D = get_viewport().get_camera_3d()
	var is_far: bool = camera != null and camera.global_position.distance_to(point) > FAR * maxf(size, 0.6)
	var share: float = [0.45, 0.7, 1.0, 1.0][Graphics.values.detail] * (0.6 if is_far else 1.0)
	var has_ground: bool = size < 0.05 or _is_near_ground(point, size)
	for puff: GPUParticles3D in ([] if Toaster.is_on else find_children("*", "GPUParticles3D", false)):
		var is_small: bool = puff.name in ["Rocks", "Embers", "Sparks", "Jets"]
		if (is_far and is_small) or (not has_ground and puff.name in ["Dust", "Jets", "Rocks"]):
			puff.emitting = false
			puff.hide()
			continue
		puff.show()
		puff.amount_ratio = share
		puff.restart()
	if _tween:
		_tween.kill()
	_flash.show()
	_flash.set_instance_shader_parameter("fade", 1.0)
	_shock.set_instance_shader_parameter("fade", 1.0)
	_flash.set_instance_shader_parameter("seed", randf() * TAU)
	_shock.visible = not is_far and Graphics.values.detail >= 1 and size >= 0.6 or (size < 0.05 and not Toaster.is_on)
	_light.visible = not is_far and not Toaster.is_on
	_light.omni_range = clampf(9.0 * sqrt(size), 5.0, 22.0)
	# Без частиц взрыв — это одна вспышка, зато подольше.
	var flash_time: float = 0.4 if Toaster.is_on else 0.16
	_tween = create_tween().set_parallel()
	_tween.tween_property(_flash, "scale", Vector3.ONE * 9.0, flash_time).from(Vector3.ONE * 4.0).set_ease(Tween.EASE_OUT)
	_tween.tween_property(_flash, "instance_shader_parameters/fade", 0.0, flash_time)
	_tween.tween_property(_shock, "scale", Vector3.ONE * 13.0, 0.38).from(Vector3.ONE).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	_tween.tween_property(_shock, "instance_shader_parameters/fade", 0.0, 0.38)
	_tween.tween_property(_light, "light_energy", 0.0, 0.55).from(9.0).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	_tween.chain().tween_callback(func() -> void:
		_flash.hide()
		_shock.hide()
		_light.hide())
	_tween.chain().tween_interval(3.0)


func _is_near_ground(point: Vector3, size: float) -> bool:
	var query := PhysicsRayQueryParameters3D.create(point + Vector3.UP * 0.5, point + Vector3.DOWN * 1.6 * size, 1)
	return not get_world_3d().direct_space_state.intersect_ray(query).is_empty()


## Огонь, плазма или пустота: те же частицы, другие цвета.
func _set_look(look: int) -> void:
	if _look == look:
		return
	_look = look
	for node: GeometryInstance3D in [$Fire, $Smoke, $Sparks, $Embers, $Flash]:
		if look == Look.FIRE:
			node.material_override = null
			continue
		var key: String = "%s %d" % [node.name, look]
		if not _materials.has(key):
			var mesh: Mesh = node.draw_pass_1 if node is GPUParticles3D else node.mesh
			var material: ShaderMaterial = (mesh as QuadMesh).material.duplicate()
			material.set_shader_parameter("hot", COLORS[look][0])
			material.set_shader_parameter("cool", COLORS[look][1])
			material.set_shader_parameter("color", COLORS[look][0])
			material.set_shader_parameter("smoke", COLORS[look][2])
			_materials[key] = material
		node.material_override = _materials[key]
	_light.light_color = Color(1, 0.55, 0.25) if look == Look.FIRE else (COLORS[look][0] as Color).lerp(COLORS[look][1], 0.4)
