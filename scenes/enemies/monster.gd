class_name Monster
extends Robot
## Остальные мобы: паук, дрон, шагатель и босс. Думают как обычный робот,
## но по-своему двигаются, бьют и погибают. Различия вынесены в настройки сцен.

## Босс просит выпустить подмогу.
signal called_help(count: int)

@export_group("Повадки")
## Бьёт вплотную, а не стреляет.
@export var is_melee: bool = false
## Сколько зарядов выпускает за раз.
@export var bolts: int = 1
## Расстояние между зарядами.
@export var bolt_spacing: float = 0.8
## Больше нуля — летает на этой высоте.
@export var hover_height: float = 0.0
## Не отвлекается на героя, идёт ломать башни и базу.
@export var ignores_heroes: bool = false
## Сколько пауков зовёт на помощь. Ноль — никого.
@export var help_count: int = 0
@export var help_interval: float = 14.0

@export_group("Вид")
@export var walk_clip: String = "Walk"
## Скорость моба, при которой анимация ходьбы идёт без ускорения.
@export var walk_clip_speed: float = 2.0
@export var tint: Color = Color.WHITE
@export var blast_size: float = 0.8

const BLAST: PackedScene = preload("res://scenes/defense/blast.tscn")
## Анимации, которые повторяются по кругу.
const LOOPS: Array[String] = ["Walk", "Run", "Idle"]

var _player: AnimationPlayer
var _age: float = randf() * 10.0
var _side: float = [-1.0, 1.0].pick_random()
var _help_time: float = 6.0
var _stomp_time: float = 0.0


func _physics_process(delta: float) -> void:
	_age += delta
	if state != State.DEAD:
		if is_flying and Network.is_host():
			var height: float = hover_height + sin(_age * 2.0) * 0.4
			velocity.y = clampf((height - global_position.y) * 2.5, -5.0, 5.0)
		if help_count > 0 and state != State.IDLE and Network.is_host():
			_help_time -= delta
			if _help_time <= 0.0:
				_help_time = help_interval
				_play_once("Look")
				called_help.emit(help_count)
		if help_count > 0:
			_stomp(delta)
	super(delta)


## От шагов босса дрожит земля.
func _stomp(delta: float) -> void:
	_stomp_time -= delta
	if _stomp_time <= 0.0 and Vector2(velocity.x, velocity.z).length() > 0.5:
		_stomp_time = 0.75
		CameraShake.add(get_viewport().get_camera_3d(), global_position, 0.38)


func _can_reach(other: Robot) -> bool:
	return not is_melee or not other.is_flying


func _paint_team() -> void:
	# Свой оттенок мешал бы: титан бурый, и синего не отличить от красного.
	tint = Color.WHITE.lerp(Team.COLORS[team], 0.75)
	Team.add_ring(self, team, clampf(aim_height * 0.75, 0.7, 2.2))


func _prepare_model() -> void:
	is_flying = hover_height > 0.0
	_player = $Visual/Model.find_child("AnimationPlayer")
	for clip: String in LOOPS:
		if _player.has_animation(clip):
			_player.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	for mesh: MeshInstance3D in $Visual/Model.find_children("*", "MeshInstance3D"):
		mesh.material_overlay = _flash_material
		if tint != Color.WHITE:
			var material: StandardMaterial3D = mesh.mesh.surface_get_material(0).duplicate()
			material.albedo_color = tint
			mesh.set_surface_override_material(0, material)


func _choose_target() -> void:
	if ignores_heroes and goal:
		var rival: Robot = _find_rival()
		_target = rival if rival else _find_structure()
	else:
		super()


## Дрон летит напрямик, слегка виляя: так в него труднее попасть.
func _direction_along_path(delta: float) -> Vector3:
	if not is_flying:
		return super(delta)
	var direction: Vector3 = _get_destination() - global_position
	direction.y = 0.0
	direction = direction.normalized()
	return (direction + direction.cross(Vector3.UP) * sin(_age * 1.7) * 0.7).normalized()


## В бою дрон не висит на месте, а кружит.
func _move(direction: Vector3, delta: float) -> void:
	super(direction, delta)
	if is_flying and state == State.ATTACK and _target:
		var around: Vector3 = (_target.global_position - global_position).cross(Vector3.UP)
		around.y = 0.0
		var drift: Vector3 = around.normalized() * _side * walk_speed * 0.45 * _speed_factor
		velocity.x = drift.x
		velocity.z = drift.z


func _shoot() -> void:
	_show_attack.rpc()
	if is_melee:
		if _target is Structure:
			_target.take_robot_damage(damage)
		elif _target is Player:
			_target.take_damage(damage, Player.Source.MELEE)
		elif _target is Robot:
			_target.take_damage(damage)
		return
	var side: Vector3 = _visual.global_basis.x.normalized() * bolt_spacing
	var body_point := Vector3(global_position.x, _muzzle.global_position.y, global_position.z)
	for i in bolts:
		var offset: Vector3 = side * (i - (bolts - 1) * 0.5)
		_launch_bolt.rpc(body_point + offset, _muzzle.global_position + offset, _target.get_aim_point() + offset * 0.4)


@rpc("authority", "call_local", "unreliable")
func _show_attack() -> void:
	_play_once("Attack")
	if is_melee:
		$ShotSound.play()


func _animate(is_warning: bool) -> void:
	var speed: float = Vector2(velocity.x, velocity.z).length()
	var is_walking: bool = speed > 0.3 and not is_flying
	if is_walking and not _walk_sound.playing:
		_walk_sound.play(randf() * _walk_sound.stream.get_length())
	elif not is_walking:
		_walk_sound.stop()

	_charge.visible = is_warning and not is_melee
	if _charge.visible:
		_charge_time += get_physics_process_delta_time()
		_charge.scale = Vector3.ONE * clampf(_charge_time / WARNING_TIME, 0.1, 1.0)
	else:
		_charge_time = 0.0

	# Дрон наклоняется туда, куда летит.
	if is_flying:
		var tilt: Vector3 = _visual.global_basis.inverse() * Vector3(velocity.x, 0.0, velocity.z)
		$Visual/Model.rotation.x = lerpf($Visual/Model.rotation.x, tilt.z * 0.06, 0.1)
	if _player.is_playing() and not _player.current_animation in LOOPS:
		return
	_player.play(walk_clip if is_walking else "Idle", 0.15, speed / walk_clip_speed if is_walking else 1.0)


## Короткое движение: удар, вздрагивание. Потом снова ходьба.
func _play_once(clip: String) -> void:
	if _player.has_animation(clip):
		_player.play(clip, 0.05)


func _show_death() -> void:
	if not is_flying and _player.has_animation("TurnOff"):
		# Сначала падает, потом взрывается.
		_player.play("TurnOff", 0.05, 1.6)
		await get_tree().create_timer(0.55, false).timeout
	_visual.hide()
	var blast: Blast = BLAST.instantiate()
	get_parent().add_child(blast)
	blast.play(get_aim_point() if is_flying else global_position, blast_size)
