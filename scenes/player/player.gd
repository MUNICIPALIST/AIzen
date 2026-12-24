class_name Player
extends CharacterBody3D
## Герой от третьего лица: ходьба, бег, прыжок, камера за спиной и стрельба.
## В сетевой игре так выглядят все герои. Своим управляем с клавиатуры,
## а чужие (is_local = false) повторяют то, что пришло по сети.
##
## Переменные с @export видны в редакторе: выбери узел Player и меняй их
## в панели «Инспектор» справа, код трогать не нужно.

@export_group("Движение")
## Скорость шага, метров в секунду.
@export var walk_speed: float = 5.0
## Скорость бега (с зажатым Shift).
@export var sprint_speed: float = 8.5
## Как быстро герой разгоняется и тормозит на земле.
@export var ground_acceleration: float = 50.0
## То же в воздухе. Меньше, поэтому в прыжке труднее сменить направление.
@export var air_acceleration: float = 15.0
## Как быстро фигура поворачивается туда, куда бежит.
@export var turn_speed: float = 12.0

@export_group("Прыжок")
## Высота прыжка в метрах.
@export var jump_height: float = 1.3
## Во сколько раз гравитация сильнее обычной. С 1.0 прыжок кажется «лунным».
@export var gravity_scale: float = 2.0

@export_group("Приседание")
## Скорость вприсядку.
@export var crouch_speed: float = 2.5
## Высота тела в приседе: стоя герой 1.8 метра.
@export var crouch_height: float = 1.25
## На сколько опускаются камера, пушка и точка, в которую целятся враги.
@export var crouch_drop: float = 0.5
## Как быстро герой приседает и встаёт.
@export var crouch_blend_speed: float = 12.0

@export_group("Камера")
## Поворот в градусах на один пиксель движения мыши.
@export var mouse_sensitivity: float = 0.1
## Насколько низко и высоко можно смотреть, в градусах.
@export var min_pitch: float = -70.0
@export var max_pitch: float = 60.0
## Высота точки, вокруг которой вращается камера.
@export var camera_height: float = 1.55
## Сдвиг камеры вправо, чтобы герой не закрывал прицел.
@export var shoulder_offset: float = 0.65

@export_group("От первого лица")
## Высота глаз и сдвиг камеры вперёд от центра тела.
@export var eye_height: float = 1.5
@export var eye_forward: float = 0.26
@export var first_person_fov: float = 80.0
@export var aim_first_person_fov: float = 55.0

@export_group("Прицеливание")
## Скорость шага с зажатой правой кнопкой мыши.
@export var aim_walk_speed: float = 3.0
## Расстояние от камеры до героя: обычное и при прицеливании.
@export var camera_distance: float = 3.5
@export var aim_camera_distance: float = 1.8
## Угол обзора в градусах. Меньше угол — сильнее приближение.
@export var camera_fov: float = 70.0
@export var aim_camera_fov: float = 50.0
## Как быстро камера приближается и отдаляется.
@export var aim_blend_speed: float = 12.0

## Ниже этой высоты считаем, что герой выпал с уровня.
const FALL_LIMIT: float = -20.0
const BASE_HEALTH: int = 10
## Саморемонт: сколько секунд без урона ждать и как часто лечить.
const REGEN_DELAY: float = 5.0
const REGEN_INTERVAL: float = 1.0
const GRENADE: PackedScene = preload("res://scenes/defense/mortar_shell.tscn")
const GRENADE_DAMAGE: int = 6
## Сколько секунд после выстрела герой ещё смотрит туда, куда целился.
const COMBAT_STANCE_TIME: float = 0.6
## Дальность, на которой ищем точку под прицелом.
const AIM_RANGE: float = 100.0
## Слой физики «мир»: стены и блоки. Роботы на другом слое.
const WORLD_LAYER: int = 1
## Слой героев: они не проходят друг сквозь друга.
const HERO_LAYER: int = 8
## Цвет брони у каждого из четырёх игроков.
const SLOT_COLORS: Array[Color] = [Color.WHITE, Color(1.0, 0.62, 0.3), Color(0.5, 1.0, 0.5), Color(0.8, 0.55, 1.0)]
const ARMOR: StandardMaterial3D = preload("res://assets/models/hero/hero_material.tres")
## Признаки, которые передаём по сети одним числом.
const FLAG_ON_FLOOR: int = 1
const FLAG_COMBAT: int = 2
const FLAG_HIDDEN: int = 4
const FLAG_CROUCH: int = 8
## Выше этого бита в том же числе лежит снаряжение, см. HeroGear.pack.
const GEAR_SHIFT: int = 4

## Чем ранили: от выстрелов и от ударов вблизи защищают разные навыки.
enum Source { OTHER, SHOT, MELEE }

## Наш выстрел попал во врага.
signal hit_confirmed(is_kill: bool)

## Номер игрока в сети. В одиночной игре всегда 1.
var peer_id: int = 1
## Место в команде, от 0 до 3: цвет и точка появления.
var slot: int = 0
## За кого играет, см. Team.
var team: int = Team.BLUE
## Этим героем управляют на этом компьютере.
var is_local: bool = true

## Смотрим глазами героя. Выбор живёт до выхода из игры.
static var is_first_person: bool = false

## Купил саморемонт. Лечит тот, кто решает игру.
var has_regen: bool = false
## Прокачка: навык и сколько в нём ступеней. Знают сервер и сам игрок.
var skills: Dictionary[String, int] = {}
## Невидим для мобов.
var is_hidden: bool = false
## Присел: ниже, медленнее, помещается за низким укрытием.
var is_crouching: bool = false
## Пока больше нуля, герой летит в рывке.
var dash_time: float = 0.0
var regen_wait: float = 0.0

## Оружие и ступени улучшений одним числом.
var _gear: int = 0
var _dash_velocity: Vector3
## Доля урона, которую защита ещё не превратила в целую единицу.
var _damage_rest: float = 0.0
## На сколько метров камера и пушка опущены сейчас: меняется плавно.
var _camera_drop: float = 0.0
var _last_drain: int = 0
var _last_flash: int = 0
var _spawn_transform: Transform3D
## Курсор захвачен игрой, значит, игрок управляет героем.
var _is_controlled: bool = false
var _is_aiming: bool = false
var _stance_time_left: float = 0.0
## Клик по кнопке меню не должен стрелять, когда игра продолжится.
var _wait_for_trigger_release: bool = false
## Насколько камеру можно сдвинуть вбок, не задев стену.
var _free_shoulder_offset: float = 0.0
var _fall_tween: Tween
## Отдача, которую ещё предстоит показать и вернуть назад, в радианах.
var _kick: float = 0.0
var _kick_return: float = 0.0

@onready var health: Health = $Health
@onready var abilities: HeroAbilities = $Abilities
@onready var _collision: CollisionShape3D = $CollisionShape3D
@onready var _stand_height: float = (_collision.shape as CapsuleShape3D).height
@onready var _visual: Node3D = $Visual
@onready var _camera_pivot: Node3D = $CameraPivot
@onready var _spring_arm: SpringArm3D = $CameraPivot/SpringArm3D
@onready var _camera: Camera3D = $CameraPivot/SpringArm3D/Camera3D
@onready var _blaster: Blaster = $Visual/Blaster
@onready var _blaster_height: float = _blaster.position.y
@onready var _animation: HeroAnimation = $AnimationTree
@onready var _motion: NetMotion = $Motion
@onready var _sounds: HeroSounds = $Sounds
@onready var _view_model: ViewModel = $CameraPivot/SpringArm3D/Camera3D/ViewModel
@onready var _name_label: Label3D = $NameLabel
@onready var _label_height: float = _name_label.position.y


## Вызывается один раз, когда герой появился в игре.
func _ready() -> void:
	is_local = not Network.is_online() or peer_id == multiplayer.get_unique_id()
	_spawn_transform = global_transform
	# У каждого героя своя форма тела: иначе присели бы сразу все.
	_collision.shape = _collision.shape.duplicate()
	_blaster.team = team
	if team == Team.RED:
		# База красных на севере: сразу смотрим на поле боя.
		_camera_pivot.rotation.y = PI
		_visual.rotation.y = PI
	# Камера не должна упираться в самого героя.
	_spring_arm.add_excluded_object(get_rid())
	_free_shoulder_offset = shoulder_offset
	health.died.connect(_die)
	health.revived.connect(_stand_up)
	_blaster.fired.connect(_on_fired)
	_blaster.hit_confirmed.connect(hit_confirmed.emit)
	_blaster.attack_landed.connect(_drain_life)
	_view_model.set_weapon(_blaster.weapon)
	# Пока по сети ничего не пришло, герой стоит там, где появился.
	_motion.net_position = global_position
	_apply_slot_look()
	_camera.current = is_local
	if is_local:
		_apply_view()
	if is_local:
		set_controlled(true)
		if Network.is_online():
			# Здоровье и меню уже ждут своего героя.
			get_tree().call_group("player_ui", "watch", self)
	else:
		set_process(false)
		set_process_unhandled_input(false)
	if not health.is_alive():
		_die()


## Находит героя, которым управляют на этом компьютере.
static func find_local(tree: SceneTree) -> Player:
	for hero: Player in tree.get_nodes_in_group("player"):
		if hero.is_local:
			return hero
	return null


## Вызывается на каждое событие ввода: движение мыши, клик, клавиша.
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and _is_controlled:
		_rotate_camera(event.screen_relative)
	elif event.is_action_pressed("toggle_view") and _is_controlled:
		is_first_person = not is_first_person
		_apply_view()


## Вызывается каждый кадр (на твоём мониторе до 180 раз в секунду).
func _process(delta: float) -> void:
	# Физика считается 60 раз в секунду, а кадров больше. Берём сглаженное
	# положение героя, чтобы камера не дёргалась.
	var body_position: Vector3 = get_global_transform_interpolated().origin
	_camera_drop = lerpf(_camera_drop, crouch_drop if is_crouching else 0.0, 1.0 - exp(-crouch_blend_speed * delta))
	body_position.y -= _camera_drop
	if is_first_person:
		var forward: Vector3 = -_camera_pivot.global_basis.z
		_camera_pivot.global_position = body_position + Vector3.UP * eye_height + forward * eye_forward
	else:
		_camera_pivot.global_position = body_position + Vector3.UP * camera_height
	_update_camera_zoom(delta)
	_update_kick(delta)
	if is_first_person:
		_view_model.update(Vector2(velocity.x, velocity.z).length(), is_on_floor(), _is_aiming, delta)


## Вызывается ровно 60 раз в секунду. Всё движение считаем здесь.
func _physics_process(delta: float) -> void:
	_regenerate(delta)
	if not is_local:
		_follow_network(delta)
		return
	if not health.is_alive():
		velocity = Vector3.ZERO
		_publish()
		return

	_is_aiming = _is_controlled and Input.is_action_pressed("aim")
	_stance_time_left -= delta
	_measure_shoulder_space()
	_update_crouch()

	if dash_time > 0.0:
		dash_time -= delta
		# После рывка остаётся немного разгона.
		velocity = _dash_velocity if dash_time > 0.0 else _dash_velocity * 0.2
	else:
		_apply_gravity_and_jump(delta)
		_apply_movement(delta)
	# Двигает тело по velocity и само обрабатывает стены, пол и склоны.
	move_and_slide()
	_update_weapon(delta)
	_update_animation(delta)

	if global_position.y < FALL_LIMIT:
		respawn()
	_publish()


## Чужой герой: двигается и анимируется по данным из сети.
func _follow_network(delta: float) -> void:
	_motion.follow(self, _visual, delta)
	if not health.is_alive():
		return
	var local_velocity: Vector3 = _visual.global_basis.inverse() * velocity
	var on_floor: bool = _motion.net_flags & FLAG_ON_FLOOR
	var in_combat: bool = _motion.net_flags & FLAG_COMBAT
	if bool(_motion.net_flags & FLAG_HIDDEN) != is_hidden:
		set_hidden(not is_hidden)
	set_crouching(bool(_motion.net_flags & FLAG_CROUCH))
	if _motion.net_flags >> GEAR_SHIFT != _gear:
		_apply_gear(_motion.net_flags >> GEAR_SHIFT)
	_animation.update(local_velocity, on_floor, in_combat, _motion.net_pitch, delta, is_crouching)
	_sounds.update(velocity, on_floor)


## Рассказывает остальным, где наш герой и что он делает.
func _publish() -> void:
	if not Network.is_online():
		return
	var flags: int = FLAG_ON_FLOOR if is_on_floor() else 0
	if _is_in_combat_stance():
		flags |= FLAG_COMBAT
	if is_hidden:
		flags |= FLAG_HIDDEN
	if is_crouching:
		flags |= FLAG_CROUCH
	flags |= _gear << GEAR_SHIFT
	_motion.publish(self, _visual.rotation.y, _spring_arm.rotation.x, flags)


## Этот метод вызывают заряд робота и бластер товарища.
func take_damage(amount: int, source: Source = Source.OTHER) -> void:
	if Network.is_host():
		_hurt(amount, source)
	else:
		_request_damage.rpc_id(1, amount, source)


## Игрок сообщает серверу о попадании: робота в него самого или своём в товарища.
@rpc("any_peer", "call_remote", "reliable")
func _request_damage(amount: int, source: int) -> void:
	if Network.is_host() and _is_player(multiplayer.get_remote_sender_id()):
		_hurt(clampi(amount, 0, health.maximum), source)


## Уменьшает урон на защиту. Здоровье целое, поэтому дробную часть копим.
func _hurt(amount: int, source: int) -> void:
	var defense: float = 0.0
	if source == Source.SHOT:
		defense = HeroSkills.get_bonus(skills, "shot_defense")
	elif source == Source.MELEE:
		defense = HeroSkills.get_bonus(skills, "melee_defense")
	_damage_rest += amount * (1.0 - defense)
	# Крошечная прибавка прячет ошибки округления.
	var whole: int = floori(_damage_rest + 0.001)
	_damage_rest = maxf(_damage_rest - whole, 0.0)
	health.take_damage(whole)


## Вампиризм: попадание иногда возвращает единицу здоровья.
func _drain_life() -> void:
	if randf() < HeroSkills.get_bonus(skills, "vampirism"):
		_ask_drain.rpc_id(1)


@rpc("any_peer", "call_local", "reliable")
func _ask_drain() -> void:
	if not Network.is_host() or (Network.is_online() and multiplayer.get_remote_sender_id() != peer_id):
		return
	# Чаще, чем стреляет самая быстрая пушка, лечить нельзя.
	if skills.get("vampirism", 0) == 0 or Engine.get_physics_frames() - _last_drain < 2:
		return
	_last_drain = Engine.get_physics_frames()
	if health.is_alive() and health.current < health.maximum:
		health.current += 1


## Прокачка изменилась: пересчитываем то, что от неё зависит.
func apply_skills() -> void:
	_blaster.crit_chance = HeroSkills.get_bonus(skills, "crit_chance")
	_blaster.crit_power = HeroSkills.BASE_CRIT_POWER + HeroSkills.get_bonus(skills, "crit_power")
	_update_fire_speed()


## Темп стрельбы: ускоритель из магазина и навык этого оружия.
func _update_fire_speed() -> void:
	var id: String = HeroGear.WEAPON_IDS[HeroGear.unpack_weapon(_gear)]
	var shop: float = 1.0 + HeroGear.FIRE_SPEED_STEP * HeroGear.unpack_levels(_gear).speed
	set_fire_speed(shop * (1.0 + HeroSkills.get_bonus(skills, "rate_" + id)))


func dash(dash_velocity: Vector3, time: float) -> void:
	_dash_velocity = dash_velocity
	dash_time = time


func teleport(point: Vector3) -> void:
	global_position = point
	velocity = Vector3.ZERO
	reset_physics_interpolation()


## Невидимка почти прозрачна: её видно только своей команде.
func set_hidden(value: bool) -> void:
	is_hidden = value
	if _is_foe():
		# Враг невидимку не видит совсем.
		_visual.visible = not value
		return
	for root: Node in [$Visual, _view_model]:
		for mesh: GeometryInstance3D in root.find_children("*", "GeometryInstance3D", true, false):
			mesh.transparency = 0.8 if value else 0.0


## Есть ли в игре герой с таким номером. Тем, кто не вошёл в бой, сервер не верит.
func _is_player(id: int) -> bool:
	return get_tree().get_nodes_in_group("player").any(func(hero: Player) -> bool: return hero.peer_id == id)


## Камера героя: на неё возвращаемся из режима командира.
func get_camera() -> Camera3D:
	return _camera


## Точка, в которую целятся враги: грудь героя.
func get_aim_point() -> Vector3:
	return global_position + Vector3.UP * (1.1 - (crouch_drop if is_crouching else 0.0))


## Приседаем, пока держат кнопку. В прыжке стоим, а под низким потолком
## остаёмся в приседе, даже если кнопку отпустили.
func _update_crouch() -> void:
	var wants: bool = _is_controlled and Input.is_action_pressed("crouch") and is_on_floor()
	if wants or not is_crouching or _can_stand_up():
		set_crouching(wants)


## Меняет высоту тела. Ступни остаются на месте, опускается макушка.
func set_crouching(value: bool) -> void:
	if value == is_crouching:
		return
	is_crouching = value
	var height: float = crouch_height if value else _stand_height
	(_collision.shape as CapsuleShape3D).height = height
	_collision.position.y = height / 2.0
	_blaster.position.y = _blaster_height - (crouch_drop if value else 0.0)
	_name_label.position.y = _label_height - (crouch_drop if value else 0.0)


## Хватает ли места над головой: двигаем шар вверх до роста стоя.
func _can_stand_up() -> bool:
	var head := SphereShape3D.new()
	head.radius = (_collision.shape as CapsuleShape3D).radius - 0.05
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = head
	query.transform.origin = global_position + Vector3.UP * (crouch_height - head.radius - 0.05)
	query.motion = Vector3.UP * (_stand_height - crouch_height + 0.05)
	query.exclude = [get_rid()]
	query.collision_mask = WORLD_LAYER
	return get_world_3d().direct_space_state.cast_motion(query)[0] >= 1.0


func _apply_gravity_and_jump(delta: float) -> void:
	var gravity: Vector3 = get_gravity() * gravity_scale
	if not is_on_floor():
		velocity += gravity * delta
	elif _is_controlled and Input.is_action_just_pressed("jump") and (not is_crouching or _can_stand_up()):
		# Формула из школьной физики: какая скорость нужна для такой высоты.
		velocity.y = sqrt(2.0 * gravity.length() * jump_height * (1.0 + HeroSkills.get_bonus(skills, "jump")))


func _apply_movement(delta: float) -> void:
	# x: влево/вправо, y: вперёд/назад. По диагонали не быстрее, чем прямо.
	var input := Vector2.ZERO
	if _is_controlled:
		input = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	# Поворачиваем направление вслед за камерой: W всегда «от камеры».
	var direction: Vector3 = Vector3(input.x, 0.0, input.y).rotated(Vector3.UP, _camera_pivot.rotation.y)

	var speed: float = walk_speed
	if _is_aiming:
		speed = minf(aim_walk_speed, crouch_speed) if is_crouching else aim_walk_speed
	elif is_crouching:
		speed = crouch_speed
	elif Input.is_action_pressed("sprint"):
		speed = sprint_speed
	speed *= 1.0 + HeroSkills.get_bonus(skills, "run")
	var acceleration: float = ground_acceleration if is_on_floor() else air_acceleration

	# Меняем только горизонтальную скорость, вертикальной занят прыжок.
	var horizontal := Vector3(velocity.x, 0.0, velocity.z)
	horizontal = horizontal.move_toward(direction * speed, acceleration * delta)
	velocity.x = horizontal.x
	velocity.z = horizontal.z

	var is_in_stance: bool = _is_in_combat_stance()
	if is_first_person:
		# Тело всегда смотрит туда же, куда глаза, без опоздания.
		_visual.rotation.y = _camera_pivot.rotation.y
		return
	if is_in_stance or not direction.is_zero_approx():
		# Целится — смотрит вслед за камерой, просто бежит — куда бежит.
		# В Godot «вперёд» — это минус Z, отсюда минусы.
		var target_angle: float = _camera_pivot.rotation.y if is_in_stance else atan2(-direction.x, -direction.z)
		var weight: float = 1.0 - exp(-turn_speed * delta)
		_visual.rotation.y = lerp_angle(_visual.rotation.y, target_angle, weight)


func _is_in_combat_stance() -> bool:
	return _is_aiming or _stance_time_left > 0.0 or (is_local and is_first_person)


func _update_weapon(delta: float) -> void:
	# Невидимая линия выстрела наклоняется вверх и вниз вслед за камерой.
	var target_pitch: float = _spring_arm.rotation.x if _is_in_combat_stance() else 0.0
	_blaster.rotation.x = lerp_angle(_blaster.rotation.x, target_pitch, 1.0 - exp(-turn_speed * delta))

	if not Input.is_action_pressed("shoot"):
		_wait_for_trigger_release = false
		return
	if not _is_controlled or _wait_for_trigger_release:
		return

	_stance_time_left = COMBAT_STANCE_TIME
	if _blaster.can_shoot():
		# Перед выстрелом сразу разворачиваемся, чтобы не стрелять из-за спины.
		_visual.rotation.y = _camera_pivot.rotation.y
		_blaster.rotation.x = _spring_arm.rotation.x
		var body_point: Vector3 = global_position + Vector3.UP * _blaster.position.y
		_animation.raise_gun(_spring_arm.rotation.x)
		var barrel_tip: Vector3 = _view_model.get_barrel_tip() if is_first_person else _animation.get_barrel_tip()
		_blaster.shoot(_find_aim_point(), body_point, barrel_tip, [get_rid()], _is_aiming)
		_view_model.fire(0.35 + _blaster.weapon.kick * 0.3)
		_kick += deg_to_rad(_blaster.weapon.kick)


## Меняет оружие. Пользуется им магазин обороны.
func set_weapon(weapon: WeaponData) -> void:
	_apply_gear(HeroGear.pack(HeroGear.WEAPONS.find(weapon), HeroGear.unpack_levels(_gear)))


## Надевает улучшения: броню, ранец, ускоритель.
func set_gear_levels(levels: Dictionary[String, int]) -> void:
	_apply_gear(HeroGear.pack(HeroGear.unpack_weapon(_gear), levels))


func get_gear() -> int:
	return _gear


## Одинаково работает для своего героя и для товарища по сети.
func _apply_gear(value: int) -> void:
	var weapon: WeaponData = HeroGear.WEAPONS[HeroGear.unpack_weapon(value)]
	if weapon != _blaster.weapon:
		_blaster.set_weapon(weapon)
		_view_model.set_weapon(weapon)
		_animation.set_weapon(weapon)
	var levels: Dictionary[String, int] = HeroGear.unpack_levels(value)
	if levels != HeroGear.unpack_levels(_gear):
		_animation.wear(levels)
	_gear = value
	_update_fire_speed()
	if is_hidden:
		set_hidden(true)
	if is_local:
		# Новые детали тоже должны спрятаться, если смотрим из глаз.
		_apply_view()


func _regenerate(delta: float) -> void:
	if not has_regen or not Network.is_host():
		return
	regen_wait -= delta
	if regen_wait <= 0.0 and health.is_alive() and health.current < health.maximum:
		health.current += 1
		regen_wait = REGEN_INTERVAL


## Бросает гранату. Урон считает тот, кто бросил, остальные видят полёт.
func throw_grenade(from: Vector3, to: Vector3) -> void:
	_launch_grenade(from, to, true)
	if Network.is_online():
		_show_grenade.rpc(from, to)


@rpc("any_peer", "call_remote", "reliable")
func _show_grenade(from: Vector3, to: Vector3) -> void:
	if multiplayer.get_remote_sender_id() == peer_id and Network.mode != Network.Mode.SERVER:
		_launch_grenade(from, to, false)


func _launch_grenade(from: Vector3, to: Vector3, is_real: bool) -> void:
	var grenade: MortarShell = GRENADE.instantiate()
	grenade.is_real = is_real
	grenade.team = team
	grenade.flight_time = 0.75
	grenade.arc_height = 2.2
	grenade.scale = Vector3.ONE * 0.7
	get_parent().add_child(grenade)
	grenade.launch(from, to, GRENADE_DAMAGE)


func get_weapon() -> WeaponData:
	return _blaster.weapon


func set_fire_speed(value: float) -> void:
	_blaster.fire_speed = value


## Куда смотрит прицел: точка на стене, на земле или на враге.
func get_look_point() -> Vector3:
	return _find_aim_point()


func is_controlled() -> bool:
	return _is_controlled


## Отдача: прицел подпрыгивает быстро, а возвращается плавно и не до конца.
func _update_kick(delta: float) -> void:
	var up: float = _kick * (1.0 - exp(-30.0 * delta))
	_kick -= up
	_kick_return += up * 0.7
	var down: float = _kick_return * (1.0 - exp(-6.0 * delta))
	_kick_return -= down
	_spring_arm.rotation.x = clampf(_spring_arm.rotation.x + up - down, deg_to_rad(min_pitch), deg_to_rad(max_pitch))


## Рассказывает анимациям и звукам, что сейчас делает герой.
func _update_animation(delta: float) -> void:
	var local_velocity: Vector3 = _visual.global_basis.inverse() * velocity
	_animation.update(local_velocity, is_on_floor(), _is_in_combat_stance(), _spring_arm.rotation.x, delta, is_crouching)
	_sounds.update(velocity, is_on_floor())


## Наш бластер выстрелил: пусть лазер увидят и остальные.
func _on_fired(to: Vector3, has_hit: bool, normal: Vector3) -> void:
	if Network.is_online():
		_show_shot.rpc(to, has_hit, normal)


## Выстрел чужого героя. Только картинка, урон считает сам стрелявший.
@rpc("any_peer", "call_remote", "unreliable")
func _show_shot(to: Vector3, has_hit: bool, normal: Vector3) -> void:
	if multiplayer.get_remote_sender_id() != peer_id or not health.is_alive():
		return
	_animation.raise_gun(_motion.net_pitch)
	# У дробовика много лучей за раз, а вспышка и звук одни.
	var is_new_shot: bool = Time.get_ticks_msec() - _last_flash > 45
	if is_new_shot:
		_last_flash = Time.get_ticks_msec()
	_blaster.show_shot(_animation.get_barrel_tip(), to, has_hit, normal, is_new_shot)


## Находит точку в мире, на которую указывает прицел.
func _find_aim_point() -> Vector3:
	# Луч начинаем рядом с героем, а не от камеры: иначе можно «попасть»
	# в предмет, который стоит между камерой и героем.
	var from: Vector3 = _spring_arm.global_position
	var to: Vector3 = from - _camera.global_basis.z * AIM_RANGE
	var query := PhysicsRayQueryParameters3D.create(from, to, Blaster.HIT_LAYERS, [get_rid()])
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	return hit.position if hit else to


## Проверяет, сколько места справа от героя: камера не должна уйти в стену.
func _measure_shoulder_space() -> void:
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = _spring_arm.shape
	query.transform.origin = global_position + Vector3.UP * (camera_height - _camera_drop)
	if is_first_person:
		_free_shoulder_offset = 0.0
		return
	query.motion = _camera_pivot.global_basis.x * shoulder_offset
	query.exclude = [get_rid()]
	# Роботы камере не мешают, только стены.
	query.collision_mask = WORLD_LAYER
	var safe_part: float = get_world_3d().direct_space_state.cast_motion(query)[0]
	_free_shoulder_offset = shoulder_offset * safe_part


func _update_camera_zoom(delta: float) -> void:
	var weight: float = 1.0 - exp(-aim_blend_speed * delta)
	var scope_fov: float = _blaster.weapon.aim_fov
	var is_scoped: bool = _is_aiming and scope_fov > 0.0
	# В прицел снайперки своя рука не видна.
	_view_model.visible = is_first_person and not (is_scoped and _camera.fov < 35.0)
	if is_first_person:
		var target_fov: float = first_person_fov
		if _is_aiming:
			target_fov = scope_fov if is_scoped else aim_first_person_fov
		_camera.fov = lerpf(_camera.fov, target_fov, weight)
		return
	var distance: float = aim_camera_distance if _is_aiming else camera_distance
	_spring_arm.spring_length = lerpf(_spring_arm.spring_length, distance, weight)
	var aim_fov: float = scope_fov if is_scoped else aim_camera_fov
	_camera.fov = lerpf(_camera.fov, aim_fov if _is_aiming else camera_fov, weight)
	# От стены отодвигаемся сразу, обратно возвращаемся плавно.
	var offset: float = lerpf(_spring_arm.position.x, _free_shoulder_offset, weight)
	_spring_arm.position.x = minf(offset, _free_shoulder_offset)


## Включает выбранный вид: от первого или от третьего лица.
func _apply_view() -> void:
	# Из глаз своё тело не видно, остаётся только тень. Руку рисует ViewModel.
	for mesh: MeshInstance3D in $Visual/Model.find_children("*", "MeshInstance3D", true, false):
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if is_first_person else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_view_model.visible = is_first_person
	# Рука с пушкой совсем близко: обычная камера её бы срезала.
	_blaster.set_flash_size(0.35 if is_first_person else 1.0)
	_camera.near = 0.03 if is_first_person else 0.05
	if is_first_person:
		_spring_arm.spring_length = 0.0
		_spring_arm.position.x = 0.0
	_camera.fov = first_person_fov if is_first_person else camera_fov


## Захватывает курсор для игры или отпускает его. Вызывает меню.
func set_controlled(value: bool) -> void:
	_is_controlled = value
	_wait_for_trigger_release = value
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if value else Input.MOUSE_MODE_VISIBLE


func _rotate_camera(mouse_delta: Vector2) -> void:
	# При приближении мышь замедляется, чтобы было легче целиться.
	mouse_delta *= _camera.fov / (first_person_fov if is_first_person else camera_fov) * GameSettings.mouse_speed
	# Влево/вправо крутим опору, вверх/вниз — только «палку» с камерой.
	_camera_pivot.rotation.y -= deg_to_rad(mouse_delta.x * mouse_sensitivity)
	_view_model.add_sway(mouse_delta)
	var pitch: float = _spring_arm.rotation.x - deg_to_rad(mouse_delta.y * mouse_sensitivity)
	_spring_arm.rotation.x = clampf(pitch, deg_to_rad(min_pitch), deg_to_rad(max_pitch))


## Возвращает героя на место появления. На новый бой всех зовёт сервер.
@rpc("authority", "call_remote", "reliable")
func respawn() -> void:
	if not is_local:
		return
	global_transform = _spawn_transform
	velocity = Vector3.ZERO
	# Это мгновенный перенос, сглаживать его не нужно.
	reset_physics_interpolation()


## Герой падает. Меню поражения откроет GameMenu.
func _die() -> void:
	_is_aiming = false
	# Об лежащего товарища никто не спотыкается.
	collision_layer = 0
	# Замирает в последней позе и падает.
	_animation.active = false
	_fall_tween = create_tween()
	_fall_tween.tween_property(_visual, "rotation:x", PI / 2.0, 0.4).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)


## Герой вернулся в бой: в сетевой игре это бывает с новой волной.
func _stand_up() -> void:
	set_crouching(false)
	if _fall_tween:
		_fall_tween.kill()
	_visual.rotation.x = 0.0
	_animation.active = true
	collision_layer = HERO_LAYER


## Красит броню в цвет игрока и подписывает товарищей.
func _apply_slot_look() -> void:
	_name_label.visible = not is_local
	_name_label.text = "Игрок %d" % (slot + 1)
	_name_label.modulate = get_color()
	if slot == 0 and not Network.is_bases:
		return
	var armor: StandardMaterial3D = ARMOR.duplicate()
	armor.albedo_color = Color.WHITE.lerp(get_color(), 0.7) if Network.is_bases else get_color()
	for mesh: MeshInstance3D in $Visual/Model.find_children("*", "MeshInstance3D"):
		for i in mesh.mesh.get_surface_count():
			if mesh.mesh.surface_get_material(i) == ARMOR:
				mesh.set_surface_override_material(i, armor)


## Цвет героя: в «Двух базах» — цвет команды.
func get_color() -> Color:
	return Team.COLORS[team] if Network.is_bases else SLOT_COLORS[slot]


## Противник того, кто сидит за этим компьютером.
func _is_foe() -> bool:
	return Network.is_bases and not is_local and team != Team.get_local(get_tree())


## Противники не подписаны, пока их не выдаст рентген.
func set_revealed(value: bool) -> void:
	_name_label.visible = value or not (is_local or _is_foe())
