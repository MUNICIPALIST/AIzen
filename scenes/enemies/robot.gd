class_name Robot
extends CharacterBody3D
## Робот-враг. Его «мозг» — машина состояний: в каждый момент он делает
## что-то одно, а правила в _think решают, когда переключиться.

enum State {
	IDLE, ## Стоит и ждёт, пока не увидит героя.
	CHASE, ## Идёт к герою в обход препятствий.
	ATTACK, ## Стоит и стреляет.
	DEAD, ## Погиб.
}

@export_group("Движение")
@export var walk_speed: float = 3.2
@export var acceleration: float = 20.0
@export var turn_speed: float = 8.0

@export_group("Бой")
## С какого расстояния замечает героя.
@export var sight_range: float = 16.0
## С какого расстояния начинает стрелять.
@export var attack_range: float = 11.0
## Пауза между выстрелами в секундах.
@export var attack_interval: float = 1.5
@export var damage: int = 2

const BOLT: PackedScene = preload("res://scenes/enemies/robot_bolt.tscn")
const WRECK: PackedScene = preload("res://scenes/enemies/robot_wreck.tscn")
const MATERIAL: StandardMaterial3D = preload("res://assets/models/robot/robot_material.tres")
## За сколько секунд до выстрела загораются глаза и шар у дула: это подсказка игроку.
const WARNING_TIME: float = 0.45
## Как часто прокладывать путь заново. Каждый кадр не нужно, это дорого.
const REPATH_INTERVAL: float = 0.2
const WAKE_UP_FRAMES: int = 4
const EYE_HEIGHT: float = 1.6
const EYE_GLOW: float = 2.0
const EYE_WARNING_GLOW: float = 24.0
## Во сколько раз ускорить анимацию ходьбы на полной скорости робота.
const WALK_ANIMATION_SPEED: float = 3.5
## Номер слоя физики «мир»: стены и герой, но не другие роботы.
const WORLD_LAYER: int = 1

var state: State = State.IDLE

var _player: Player
var _attack_timer: float = 0.0
var _repath_timer: float = 0.0
var _flash_tween: Tween

@onready var health: Health = $Health
@onready var _agent: NavigationAgent3D = $NavigationAgent3D
@onready var _visual: Node3D = $Visual
@onready var _muzzle: Marker3D = $Visual/Muzzle
## Шар энергии у дула: растёт перед самым выстрелом.
@onready var _charge: MeshInstance3D = $Visual/Muzzle/Charge
@onready var _animation: AnimationTree = $AnimationTree
## Своя копия материала: иначе глаза вспыхивали бы сразу у всех роботов.
@onready var _material: StandardMaterial3D = MATERIAL.duplicate()
## Светлая плёнка поверх модели, видна только в момент попадания.
@onready var _flash_material: StandardMaterial3D = _create_flash_material()


func _ready() -> void:
	_prepare_model()
	_player = get_tree().get_first_node_in_group("player")
	health.died.connect(_die)
	# Стены уровня появляются в физике не сразу. Ждём несколько кадров,
	# иначе робот в первое мгновение увидит героя сквозь них.
	set_physics_process(false)
	for i in WAKE_UP_FRAMES:
		await get_tree().physics_frame
	set_physics_process(true)


func _physics_process(delta: float) -> void:
	if state == State.DEAD:
		return
	if not is_on_floor():
		velocity += get_gravity() * delta
	_think(delta)
	move_and_slide()
	_animate()


## Этот метод вызывает бластер, как и у мишени.
func take_damage(amount: int) -> void:
	health.take_damage(amount)
	_flash()
	# Если в робота попали, он знает, что герой рядом.
	if state == State.IDLE:
		state = State.CHASE


## Решает, что делать прямо сейчас.
func _think(delta: float) -> void:
	if _player == null or not _player.health.is_alive():
		state = State.IDLE
		_move(Vector3.ZERO, delta)
		return

	var distance: float = global_position.distance_to(_player.global_position)
	var sees_player: bool = _can_see_player()
	match state:
		State.IDLE:
			_move(Vector3.ZERO, delta)
			if sees_player and distance <= sight_range:
				state = State.CHASE
		State.CHASE:
			_move(_direction_along_path(delta), delta)
			if sees_player and distance <= attack_range:
				state = State.ATTACK
				# Даём игроку мгновение, прежде чем выстрелить.
				_attack_timer = maxf(_attack_timer, WARNING_TIME + 0.2)
		State.ATTACK:
			_move(Vector3.ZERO, delta)
			_turn_to(_player.global_position - global_position, delta)
			_attack_timer -= delta
			# Запас в 2 метра, чтобы робот не метался на границе.
			if not sees_player or distance > attack_range + 2.0:
				state = State.CHASE
			elif _attack_timer <= 0.0:
				_shoot()
				_attack_timer = attack_interval * randf_range(0.8, 1.2)


## Пускает невидимый луч от глаз к герою: не мешает ли стена?
func _can_see_player() -> bool:
	var eyes: Vector3 = global_position + Vector3.UP * EYE_HEIGHT
	var query := PhysicsRayQueryParameters3D.create(eyes, _player.get_aim_point(), WORLD_LAYER)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	return not hit.is_empty() and hit.collider == _player


## Спрашивает у навигации, куда сделать следующий шаг.
func _direction_along_path(delta: float) -> Vector3:
	# Сразу после запуска карта проходов ещё не готова.
	if NavigationServer3D.map_get_iteration_id(_agent.get_navigation_map()) == 0:
		return Vector3.ZERO
	_repath_timer -= delta
	if _repath_timer <= 0.0:
		_repath_timer = REPATH_INTERVAL
		_agent.target_position = _player.global_position
	if _agent.is_navigation_finished():
		return Vector3.ZERO
	var direction: Vector3 = _agent.get_next_path_position() - global_position
	direction.y = 0.0
	return direction.normalized()


func _move(direction: Vector3, delta: float) -> void:
	var horizontal := Vector3(velocity.x, 0.0, velocity.z)
	horizontal = horizontal.move_toward(direction * walk_speed, acceleration * delta)
	velocity.x = horizontal.x
	velocity.z = horizontal.z
	if not direction.is_zero_approx():
		_turn_to(direction, delta)


func _turn_to(direction: Vector3, delta: float) -> void:
	var target_angle: float = atan2(-direction.x, -direction.z)
	_visual.rotation.y = lerp_angle(_visual.rotation.y, target_angle, 1.0 - exp(-turn_speed * delta))


func _shoot() -> void:
	var bolt: RobotBolt = BOLT.instantiate()
	# Заряд живёт отдельно от робота: робот может погибнуть раньше.
	get_parent().add_child(bolt)
	var body_point := Vector3(global_position.x, _muzzle.global_position.y, global_position.z)
	bolt.launch(body_point, _muzzle.global_position, _player.get_aim_point(), damage, get_rid())
	_animation.set("parameters/Shoot/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)


func _animate() -> void:
	# Чем быстрее идёт робот, тем заметнее и быстрее шаг.
	var walk: float = clampf(Vector2(velocity.x, velocity.z).length() / walk_speed, 0.0, 1.0)
	_animation.set("parameters/Move/blend_amount", walk)
	_animation.set("parameters/WalkSpeed/scale", WALK_ANIMATION_SPEED * walk)

	var is_warning: bool = state == State.ATTACK and _attack_timer <= WARNING_TIME
	_material.emission_energy_multiplier = EYE_WARNING_GLOW if is_warning else EYE_GLOW
	_charge.visible = is_warning
	if is_warning:
		_charge.scale = Vector3.ONE * clampf(1.0 - _attack_timer / WARNING_TIME, 0.1, 1.0)


## Робот белеет на мгновение и вздрагивает.
func _flash() -> void:
	if _flash_tween:
		_flash_tween.kill()
	_flash_material.albedo_color.a = 0.3
	_flash_tween = create_tween()
	_flash_tween.tween_property(_flash_material, "albedo_color:a", 0.0, 0.2)
	# Не начинаем заново, пока он ещё вздрагивает, иначе он застынет.
	if not _animation.get("parameters/Hit/active"):
		_animation.set("parameters/Hit/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)


func _die() -> void:
	state = State.DEAD
	# Сквозь погибшего робота можно ходить и стрелять.
	$CollisionShape3D.set_deferred("disabled", true)
	$Visual/Hitbox.queue_free()
	_visual.hide()
	_animation.active = false

	var wreck: RobotWreck = WRECK.instantiate()
	wreck.transform = Transform3D(_visual.global_basis, global_position)
	# Обломки живут отдельно: сам робот сразу исчезает.
	get_parent().add_child(wreck)
	wreck.reset_physics_interpolation()

	var tween: Tween = create_tween()
	tween.tween_interval(1.0)
	tween.tween_callback(queue_free)


## Надевает на модель собственный материал и плёнку для вспышки.
func _prepare_model() -> void:
	for mesh: MeshInstance3D in $Visual/Model.find_children("*", "MeshInstance3D"):
		mesh.material_overlay = _flash_material
		for i in mesh.mesh.get_surface_count():
			if mesh.mesh.surface_get_material(i) == MATERIAL:
				mesh.set_surface_override_material(i, _material)


func _create_flash_material() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = Color(1.0, 0.75, 0.6, 0.0)
	return material
