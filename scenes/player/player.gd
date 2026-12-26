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

@export_group("Лёжа")
## Скорость ползком.
@export var prone_speed: float = 1.3
@export var prone_height: float = 0.8
## На сколько опускается камера.
@export var prone_drop: float = 1.0
## Высота пушки и точки, в которую целятся враги.
@export var prone_gun_height: float = 0.35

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
## Насколько приближает прицел ×1. Сильнее — уже ×2, ×4 и ×8.
@export var optic_base_zoom: float = 1.2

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
## Ближе этого к стене пушка опускается, дальше второго числа поднимается.
const WALL_NEAR: float = 0.75
const WALL_FAR: float = 0.95
## Скорость луча, который поднимает в рубку, м/с.
const LIFT_SPEED: float = 9.0
const TRIGGER_MEMORY: float = 0.16
const BASE_HEALTH: int = 10
## Саморемонт: сколько секунд без урона ждать и как часто лечить.
const REGEN_DELAY: float = 5.0
const REGEN_INTERVAL: float = 1.0
const GRENADE_DAMAGE: int = 10
## Урон гранаты стенам и вещам.
const GRENADE_RUIN: int = 60
## Какую долю урона снимает бруствер площадки на башне.
const DECK_COVER: float = 0.4
## Ядерный заряд из магазина.
const NUKE_DAMAGE: int = 130
const NUKE_RUIN: int = 280
const NUKE_RADIUS: float = 14.0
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
const FINISH_HEAL: int = 2
const PARTS: RigidParts = preload("res://assets/models/hero/hero_parts.res")
const ARMOR: StandardMaterial3D = preload("res://assets/models/hero/hero_material.tres")
## Признаки, которые передаём по сети одним числом.
const FLAG_ON_FLOOR: int = 1
const FLAG_COMBAT: int = 2
const FLAG_HIDDEN: int = 4
const FLAG_CROUCH: int = 8
const FLAG_PRONE: int = 16
const FLAG_CLIMB: int = 32
## Выше этого бита в том же числе лежит снаряжение, см. HeroGear.pack.
## Три бита: какой приём сейчас делает, см. HeroMoves.Kind.
const MOVE_SHIFT: int = 6
const GEAR_SHIFT: int = 9
## Снаряжение занимает 29 бит, дальше — «сопла джетпака горят».
const GEAR_MASK: int = 0x1FFFFFFF
## Вид бойца (HeroSkins) едет в старших разрядах. Прежние версии игры их
## не замечают, поэтому сетевые правила остались прежними.
const LOOK_SHIFT: int = 41
const LOOK_MASK: int = (1 << HeroSkins.BITS) - 1
const FLAG_JET: int = 1 << 40

## Чем ранили: от выстрелов и от ударов вблизи защищают разные навыки.
enum Source { OTHER, SHOT, MELEE }

## Наш выстрел попал во врага.
signal hit_confirmed(is_kill: bool, is_head: bool)
signal threat_felt(from: Vector3)

## Номер игрока в сети. В одиночной игре всегда 1.
var peer_id: int = 1
## Место в команде, от 0 до 3: цвет и точка появления.
var slot: int = 0
## Ник. Пусто — подписываем номером.
var nickname: String = ""
## За кого играет, см. Team.
var team: int = Team.BLUE
## Кто из бойцов и как раскрашен, см. HeroSkins.pack. Ноль — прежний робот:
## таким видно игрока со старой версией игры.
var look: int = 0
## Этим героем управляют на этом компьютере.
var is_local: bool = true

## Смотрим глазами героя. Выбор живёт до выхода из игры.
static var is_first_person: bool = false

## Купил саморемонт. Лечит тот, кто решает игру.
var has_regen: bool = false
## Прокачка: навык и сколько в нём ступеней. Знают сервер и сам игрок.
var skills: Dictionary[String, int] = {}
## Невидим для мобов.
var is_hidden: bool = false:
	get:
		return is_hidden or is_inside
## Герой на командном мостике: снаружи его нет, ранить его нельзя.
var is_inside: bool = false
## Присел: ниже, медленнее, помещается за низким укрытием.
var is_crouching: bool = false
## Лежит: самый низкий, самый точный и почти не двигается.
var is_prone: bool = false
## Кто сбил героя в последний раз: показывает экран смерти.
var killer: String = ""
var _aim_blur: CameraAttributesPractical
var _fall_time: float = 0.0
## Встал в этом кадре: пробел уже потрачен, прыгать не нужно.
var _has_got_up: bool = false
## Пока больше нуля, герой летит в рывке.
var dash_time: float = 0.0
## Машина, за рулём которой герой. Пусто — идёт пешком.
var vehicle: Rover
var _walk_shape: CapsuleShape3D
var _last_fall: float = 0.0
var regen_wait: float = 0.0
## Крюк: куда он тянет и сколько секунд ещё может тянуть.
var _hook_point: Vector3
var _hook_time: float = 0.0
## Летит с прыжковой платформы: дугу сбивать нельзя, только чуть поправить.
var _is_launched: bool = false
## Куда героя тащит чужая сила в этом кадре: захват жнеца.
var tug := Vector3.ZERO

## Оружие и ступени улучшений одним числом.
var _gear: int = 0
var _dash_velocity: Vector3
## Доля урона, которую защита ещё не превратила в целую единицу.
var _damage_rest: float = 0.0
## На сколько метров камера и пушка опущены сейчас: меняется плавно.
var _camera_drop: float = 0.0
var _last_drain: int = 0
var _last_finish: int = -100
var _last_flash: int = 0
var _spawn_transform: Transform3D
## Курсор захвачен игрой, значит, игрок управляет героем.
var _is_controlled: bool = false
## Сколько секунд ещё помним нажатие: щёлкнул чуть раньше, чем пушка готова, —
## выстрел всё равно будет.
var _trigger_memory: float = 0.0
## Угол обзора без толчка от выстрела.
var _calm_fov: float = 75.0
var _is_aiming: bool = false
var _stance_time_left: float = 0.0
## Клик по кнопке меню не должен стрелять, когда игра продолжится.
var _wait_for_trigger_release: bool = false
## Насколько камеру можно сдвинуть вбок, не задев стену.
var _free_shoulder_offset: float = 0.0
## Какие обвесы стоят на каждом оружии: номер оружия -> упакованные номера.
var _fittings: Dictionary[int, int] = {}
## Камера сейчас в глазах героя: выбран такой вид или смотрим в прицел.
var _was_in_eyes: bool = false
## Стена прямо перед лицом: пушка опущена, целиться и стрелять нельзя.
var is_gun_down: bool = false
var _lift_path: Curve3D
var _lift_way: float = 0.0
## Сколько выстрелов осталось в очереди.
var _burst_left: int = 0

@onready var health: Health = $Health
@onready var abilities: HeroAbilities = $Abilities
@onready var _collision: CollisionShape3D = $CollisionShape3D
@onready var _stand_height: float = (_collision.shape as CapsuleShape3D).height
@onready var _visual: Node3D = $Visual
@onready var _fall: HeroFall = $Visual/Model/Robot_Skeleton/Skeleton3D/Fall
@onready var _camera_pivot: Node3D = $CameraPivot
@onready var _spring_arm: SpringArm3D = $CameraPivot/SpringArm3D
@onready var _camera: Camera3D = $CameraPivot/SpringArm3D/Camera3D
@onready var _blaster: Blaster = $Visual/Blaster
@onready var _blaster_height: float = _blaster.position.y
@onready var _animation: HeroAnimation = $AnimationTree
@onready var _motion: NetMotion = $Motion
@onready var gun: GunHandling = $Gun
@onready var climb: HeroClimb = $Climb
@onready var jet: HeroJet = $Jet
@onready var moves: HeroMoves = $Moves
@onready var boons: HeroBoons = $Boons
@onready var _sounds: HeroSounds = $Sounds
@onready var _view_model: ViewModel = $CameraPivot/SpringArm3D/Camera3D/ViewModel
@onready var _pointer: MeshInstance3D = $Pointer
@onready var _name_label: Label3D = $NameLabel
@onready var _label_height: float = _name_label.position.y


## Вызывается один раз, когда герой появился в игре.
func _ready() -> void:
	is_local = not Network.is_online() or peer_id == multiplayer.get_unique_id()
	HeroSkins.is_enabled = Network.mode != Network.Mode.SERVER
	PARTS.apply($Visual/Model)
	if is_local:
		look = GameSettings.get_look()
	_pointer.hide()
	_spawn_transform = global_transform
	# У каждого героя своя форма тела: иначе присели бы сразу все.
	_collision.shape = _collision.shape.duplicate()
	_blaster.team = team
	_blaster.owner_title = get_title()
	_blaster.is_precise = is_local
	if Network.is_bases:
		# Сразу смотрим на поле боя, где бы ни стояла своя база.
		_camera_pivot.rotation.y = Team.get_turn(team)
		_visual.rotation.y = Team.get_turn(team)
	# Камера не должна упираться в самого героя.
	_spring_arm.add_excluded_object(get_rid())
	_free_shoulder_offset = shoulder_offset
	health.died.connect(_die)
	health.revived.connect(_stand_up)
	_blaster.fired.connect(_on_fired)
	_blaster.hit_confirmed.connect(hit_confirmed.emit)
	_blaster.boons = boons
	_blaster.attack_landed.connect(_drain_life)
	_view_model.set_look(look, _get_team_color())
	_view_model.set_weapon(_blaster.weapon)
	gun.set_weapon(_blaster.weapon)
	_animation.set_weapon(_blaster.weapon)
	# Пока по сети ничего не пришло, герой стоит там, где появился.
	_motion.net_position = global_position
	_apply_slot_look()
	if is_local:
		get_tree().call_group("player", "_update_label")
	_camera.current = is_local
	if is_local:
		_apply_view()
	if is_local:
		set_controlled(true)
		Progress.load_file()
		# Надеваем выбранную раскраску на первую пушку.
		set_weapon(HeroGear.WEAPONS[0])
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
	elif event.is_action_pressed("shoot") and _is_controlled:
		_trigger_memory = TRIGGER_MEMORY
	elif event.is_action_pressed("toggle_view") and _is_controlled:
		is_first_person = not is_first_person
		_apply_view()
	elif event.is_action_pressed("reload") and _is_controlled and vehicle == null:
		gun.reload()


## Вызывается каждый кадр (на твоём мониторе до 180 раз в секунду).
func _process(delta: float) -> void:
	# Физика считается 60 раз в секунду, а кадров больше. Берём сглаженное
	# положение героя, чтобы камера не дёргалась.
	var body_position: Vector3 = get_global_transform_interpolated().origin
	_camera_drop = lerpf(_camera_drop, _get_camera_drop(), 1.0 - exp(-(7.0 if is_prone else crouch_blend_speed) * delta))
	body_position.y -= _camera_drop
	if is_in_eyes() != _was_in_eyes:
		_apply_view()
	if is_in_eyes():
		var forward: Vector3 = -_camera_pivot.global_basis.z
		_camera_pivot.global_position = body_position + Vector3.UP * eye_height + forward * eye_forward
	else:
		_camera_pivot.global_position = body_position + Vector3.UP * (camera_height if vehicle == null else vehicle.camera_height)
	_update_camera_zoom(delta)
	_update_recoil(delta)
	_update_pointer()
	if is_in_eyes():
		_view_model.is_climbing = climb.is_active
		_view_model.is_lowered = is_gun_down
		_view_model.is_sliding = moves.kind == HeroMoves.Kind.SLIDE
		_view_model.update(Vector2(velocity.x, velocity.z).length(), is_on_floor(), gun.aim, gun.get_reload_part(), delta, _camera_pivot.global_basis.inverse() * velocity)
		_blaster.place_smoke(_view_model.get_barrel_tip())
	else:
		_blaster.place_smoke(_animation.get_barrel_tip())


## Вызывается ровно 60 раз в секунду. Всё движение считаем здесь.
func _physics_process(delta: float) -> void:
	_regenerate(delta)
	if not is_local:
		_follow_network(delta)
		return
	if not health.is_alive():
		_slide_fallen(delta)
		_publish()
		return

	if vehicle:
		_drive(delta)
		return
	is_gun_down = _is_facing_wall()
	_is_aiming = _is_controlled and Input.is_action_pressed("aim") and not climb.is_active and not is_gun_down
	_stance_time_left -= delta
	gun.update(delta, _is_aiming, Vector2(velocity.x, velocity.z).length(), not is_on_floor(), is_crouching, _is_controlled and Input.is_action_pressed("sprint"), is_prone)
	_measure_shoulder_space()
	_update_stance()

	jet.is_burning = false
	if _advance_ride(delta):
		_update_weapon(delta)
		_update_animation(delta)
		_publish()
		return
	if _update_climb(delta):
		_update_animation(delta)
		_publish()
		return
	if _hook_time > 0.0:
		moves.stop()
		_fly_to_hook(delta)
	elif dash_time > 0.0:
		moves.stop()
		dash_time -= delta
		# После рывка остаётся немного разгона.
		velocity = _dash_velocity if dash_time > 0.0 else _dash_velocity * 0.2
	elif moves.advance(delta):
		_turn_in_move(delta)
	else:
		_apply_gravity_and_jump(delta)
		_apply_movement(delta)
		jet.advance(delta)
	# Двигает тело по velocity и само обрабатывает стены, пол и склоны.
	move_and_slide()
	if not tug.is_zero_approx():
		move_and_collide(tug * delta)
		tug = Vector3.ZERO
	_update_weapon(delta)
	_update_animation(delta)

	if global_position.y < FALL_LIMIT:
		respawn()
	_publish()


## За рулём герой не ходит и не стреляет сам: этим занята машина.
func _drive(delta: float) -> void:
	vehicle.drive(self, delta)
	_turn_wide_body()
	var before: Vector3 = velocity
	_last_fall = maxf(-velocity.y, 0.0) if not is_on_floor() else _last_fall
	move_and_slide()
	vehicle.after_move(self, before, delta)
	if vehicle and global_position.y < FALL_LIMIT:
		respawn()
	_publish()


## Садится в машину: тело становится длинным, как она, а сам герой не виден.
func board(rover: Rover) -> void:
	climb.stop()
	moves.stop()
	jet.stop()
	set_prone(false)
	set_crouching(false)
	dash_time = 0.0
	_hook_time = 0.0
	_is_aiming = false
	vehicle = rover
	_walk_shape = _collision.shape
	var body := CapsuleShape3D.new()
	body.radius = rover.body_radius
	body.height = rover.body_length
	_collision.shape = body
	_visual.rotation.y = rover.global_rotation.y
	_turn_wide_body()
	# Врагов машина сбивает, а не упирается в них.
	set_collision_mask_value(2, false)
	set_collision_mask_value(5, false)
	_visual.hide()
	_view_model.hide()
	_pointer.hide()
	_name_label.position.y = _label_height + 0.9
	if is_local:
		teleport(rover.global_position + Vector3.UP * 0.05)
		_camera_pivot.rotation.y = _visual.rotation.y
		_spring_arm.rotation.x = -0.12
		_apply_view()
		get_tree().call_group("rover_view", "show_rover", rover)


## Выходит из машины. Становится там, где есть место.
func leave_vehicle() -> void:
	if vehicle == null:
		return
	var width: float = vehicle.body_radius - 0.95
	var length: float = (vehicle.body_length - 3.5) * 0.5
	vehicle = null
	_collision.shape = _walk_shape
	_collision.rotation = Vector3.ZERO
	_resize_body()
	set_collision_mask_value(2, true)
	set_collision_mask_value(5, true)
	_visual.visible = not (is_hidden and _is_foe())
	if is_local:
		teleport(_find_exit(width, length))
		_apply_view()
		_wait_for_trigger_release = true
		get_tree().call_group("rover_view", "show_rover", null)


## Слева, справа, сзади, спереди, а если тесно — на крышу.
func _find_exit(width: float, length: float) -> Vector3:
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = _walk_shape
	query.exclude = [get_rid()]
	query.collision_mask = WORLD_LAYER | HERO_LAYER
	for side: Vector3 in [Vector3(-2.1 - width, 0, 0), Vector3(2.1 + width, 0, 0), Vector3(0, 0, 3.0 + length), Vector3(0, 0, -3.0 - length)]:
		var place: Vector3 = global_position + side.rotated(Vector3.UP, _visual.rotation.y) + Vector3.UP * 0.15
		query.transform.origin = place + Vector3.UP * (_stand_height / 2.0 + 0.05)
		# За стену не выходим.
		var wall := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 1.2, place + Vector3.UP * 1.2, WORLD_LAYER)
		if get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty() and get_world_3d().direct_space_state.intersect_ray(wall).is_empty():
			return place
	return global_position + Vector3.UP * 2.0


## Лежачая капсула длиной с машину поворачивается вместе с ней.
func _turn_wide_body() -> void:
	_collision.position = Vector3.UP * vehicle.body_height
	_collision.rotation = Vector3(PI / 2.0, _visual.rotation.y, 0.0)


func get_body_yaw() -> float:
	return _visual.rotation.y


func set_body_yaw(value: float) -> void:
	_visual.rotation.y = value


## С какой скоростью падал в последний раз.
func get_last_fall() -> float:
	return _last_fall


## Залезание: в воздухе у стены и с нажатым движением к ней. Пока лезем,
## обычное движение и стрельба не работают. Возвращает true, если лезем.
func _update_climb(delta: float) -> bool:
	if _hook_time > 0.0:
		return false
	if climb.is_active:
		return climb.advance(delta)
	if moves.kind == HeroMoves.Kind.ROLL or moves.kind == HeroMoves.Kind.SLIDE:
		return false
	if is_on_floor() or not _is_controlled or dash_time > 0.0 or velocity.y > 3.5:
		return false
	var input: Vector2 = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	if input.y > -0.5:
		return false
	var direction: Vector3 = Vector3(input.x, 0.0, input.y).rotated(Vector3.UP, _camera_pivot.rotation.y)
	if not climb.try_start(direction):
		return false
	moves.stop()
	_is_launched = false
	_stance_time_left = 0.0
	_visual.rotation.y = atan2(-direction.x, -direction.z)
	_sounds.grab()
	return true


## Чужой герой: двигается и анимируется по данным из сети.
func _follow_network(delta: float) -> void:
	_motion.follow(self, _visual, delta)
	if not health.is_alive():
		return
	if vehicle:
		_turn_wide_body()
		return
	var local_velocity: Vector3 = _visual.global_basis.inverse() * velocity
	var on_floor: bool = _motion.net_flags & FLAG_ON_FLOOR
	var in_combat: bool = _motion.net_flags & FLAG_COMBAT
	if bool(_motion.net_flags & FLAG_HIDDEN) != is_hidden:
		set_hidden(not is_hidden)
	set_crouching(bool(_motion.net_flags & FLAG_CROUCH))
	set_prone(bool(_motion.net_flags & FLAG_PRONE))
	var climbs: bool = _motion.net_flags & FLAG_CLIMB
	if climbs and not climb.is_active:
		# Край ищем сами: товарищ прислал только, что он лезет.
		var ahead: Vector3 = -_visual.global_basis.z
		var top: Vector3 = climb.find_ledge(ahead)
		climb.ledge = top - ahead * HeroClimb.STEP_IN if top != Vector3.INF else global_position + ahead * 0.5 + Vector3.UP * 1.8
	climb.is_active = climbs
	var move: HeroMoves.Kind = (_motion.net_flags >> MOVE_SHIFT & 7) as HeroMoves.Kind
	if move != moves.kind:
		moves.kind = move
		play_move_sound(move)
	moves.show(delta)
	var gear: int = _motion.net_flags >> GEAR_SHIFT & GEAR_MASK
	if gear != _gear:
		_apply_gear(gear)
	jet.is_burning = bool(_motion.net_flags & FLAG_JET)
	var seen: int = _motion.net_flags >> LOOK_SHIFT & LOOK_MASK
	if seen != look and _motion.net_flags != 0:
		set_look(seen)
	_animation.update(local_velocity, on_floor, in_combat, _motion.net_pitch, delta, is_crouching, is_prone, _get_grip())
	_sounds.update(velocity, on_floor)


## Рассказывает остальным, где наш герой и что он делает.
func _publish() -> void:
	if not Network.is_online():
		return
	var flags: int = FLAG_ON_FLOOR if is_on_floor() else 0
	if vehicle == null and _is_in_combat_stance():
		flags |= FLAG_COMBAT
	if is_hidden:
		flags |= FLAG_HIDDEN
	if is_crouching:
		flags |= FLAG_CROUCH
	if is_prone:
		flags |= FLAG_PRONE
	if climb.is_active:
		flags |= FLAG_CLIMB
	flags |= moves.kind << MOVE_SHIFT
	flags |= _gear << GEAR_SHIFT
	if jet.is_burning:
		flags |= FLAG_JET
	flags |= look << LOOK_SHIFT
	_motion.publish(self, _visual.rotation.y, _spring_arm.rotation.x, flags)


## Откуда прилетело: экран покажет красную дугу с этой стороны.
func feel_threat(from: Vector3) -> void:
	if not moves.is_dodging():
		threat_felt.emit(from)


## Этот метод вызывают заряд робота и бластер товарища. by — кто ранил.
func take_damage(amount: int, source: Source = Source.OTHER, by: String = "") -> void:
	if moves.is_dodging():
		return
	if Network.is_host():
		_hurt(amount, source, by)
	else:
		_request_damage.rpc_id(1, amount, source, by)


## Игрок сообщает серверу о попадании: робота в него самого или своём в товарища.
@rpc("any_peer", "call_remote", "reliable")
func _request_damage(amount: int, source: int, by: String) -> void:
	if Network.is_host() and _is_player(multiplayer.get_remote_sender_id()):
		_hurt(clampi(amount, 0, health.maximum), source, by.left(24))


## Сервер рассказывает игроку, кто его сбил.
@rpc("authority", "call_remote", "reliable")
func _tell_killer(by: String) -> void:
	killer = by


## Как подписать этого героя, когда он кого-то сбил.
func get_title() -> String:
	return nickname if nickname else "Игрок %d" % (slot + 1)


## Уменьшает урон на защиту. Здоровье целое, поэтому дробную часть копим.
func _hurt(amount: int, source: int, by: String = "") -> void:
	if is_inside:
		return
	if vehicle:
		# Пока машина цела, весь урон достаётся ей.
		vehicle.hurt(amount)
		return
	var defense: float = 0.0
	if source == Source.SHOT:
		defense = HeroSkills.get_bonus(skills, "shot_defense")
	elif source == Source.MELEE:
		defense = HeroSkills.get_bonus(skills, "melee_defense")
	_damage_rest += amount * (1.0 - defense) * (1.0 - DECK_COVER if is_on_deck() else 1.0)
	# Крошечная прибавка прячет ошибки округления.
	var whole: int = floori(_damage_rest + 0.001)
	_damage_rest = maxf(_damage_rest - whole, 0.0)
	if health.is_alive() and whole >= health.current:
		killer = by
		if Network.is_online() and peer_id != multiplayer.get_unique_id():
			_tell_killer.rpc_id(peer_id, by)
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


## Добивание вблизи: четверть магазина и две единицы здоровья. Риск окупается.
func reward_finish() -> void:
	gun.give(ceili(gun.get_magazine() * 0.25))
	_ask_finish.rpc_id(1)


@rpc("any_peer", "call_local", "reliable")
func _ask_finish() -> void:
	if not Network.is_host() or (Network.is_online() and multiplayer.get_remote_sender_id() != peer_id):
		return
	# Чаще, чем раз в полсекунды, добивать не получается.
	if Engine.get_physics_frames() - _last_finish < 30:
		return
	_last_finish = Engine.get_physics_frames()
	if health.is_alive():
		health.current = mini(health.current + FINISH_HEAL, maxi(health.maximum, health.current))


## Прокачка изменилась: пересчитываем то, что от неё зависит.
func apply_skills() -> void:
	_blaster.damage_bonus = 1.0 + HeroSkills.get_bonus(skills, "damage")
	_blaster.giant_bonus = 1.0 + HeroSkills.get_bonus(skills, "giant")
	gun.recoil_factor = (1.0 - HeroSkills.get_bonus(skills, "recoil")) * (0.4 if abilities.is_raging() else 1.0)
	gun.reload_factor = 1.0 - HeroSkills.get_bonus(skills, "reload")
	gun.magazine_factor = 1.0 + HeroSkills.get_bonus(skills, "magazine")
	_blaster.crit_chance = HeroSkills.get_bonus(skills, "crit_chance")
	_blaster.crit_power = HeroSkills.BASE_CRIT_POWER + HeroSkills.get_bonus(skills, "crit_power")
	_update_fire_speed()


## Темп стрельбы: ускоритель из магазина и навык этого оружия.
func _update_fire_speed() -> void:
	var id: String = HeroGear.WEAPON_IDS[HeroGear.unpack_weapon(_gear)]
	var shop: float = 1.0 + HeroGear.FIRE_SPEED_STEP * HeroGear.unpack_levels(_gear).speed
	set_fire_speed(shop * (1.0 + HeroSkills.get_bonus(skills, "rate_" + id)) * (HeroAbilities.RAGE_SPEED if abilities.is_raging() else 1.0))


## За что держится левая рука. INF — ни за что.
func _get_grip() -> Vector3:
	return climb.ledge if climb.is_active else Vector3.INF


func dash(dash_velocity: Vector3, time: float) -> void:
	climb.stop()
	set_prone(false)
	_dash_velocity = dash_velocity
	dash_time = time


## Крюк зацепился: летим к этой точке.
func hook(point: Vector3) -> void:
	set_prone(false)
	climb.stop()
	_hook_point = point
	_hook_time = HeroAbilities.HOOK_TIME


## Тянет, пока не долетим, не упрёмся или игрок не прыгнет.
func _fly_to_hook(delta: float) -> void:
	_hook_time -= delta
	var way: Vector3 = _hook_point - get_aim_point()
	velocity = way.normalized() * HeroAbilities.HOOK_SPEED
	var is_stuck: bool = get_slide_collision_count() > 0 and _hook_time < HeroAbilities.HOOK_TIME - 0.15 and get_real_velocity().length() < 4.0
	if way.length() < 1.6 or is_stuck or (_is_controlled and Input.is_action_just_pressed("jump")):
		_hook_time = 0.0
	if _hook_time <= 0.0:
		# В конце подбрасывает: можно сразу зацепиться за край.
		velocity = velocity * 0.25 + Vector3.UP * 5.0
		_is_launched = false


## Бросок с прыжковой платформы.
func launch(launch_velocity: Vector3) -> void:
	climb.stop()
	set_prone(false)
	velocity = launch_velocity
	_is_launched = true


func get_gravity_force() -> float:
	return get_gravity().length() * gravity_scale


func teleport(point: Vector3) -> void:
	_hook_time = 0.0
	_lift_path = null
	climb.stop()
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


## Уходит на командный мостик или выходит оттуда. Сам герой ждёт у стены базы.
func set_inside(value: bool) -> void:
	if value == is_inside:
		return
	is_inside = value
	set_collision_layer_value(4, not value)
	_visual.visible = not value and not (is_hidden and _is_foe())
	if not is_local:
		_name_label.visible = _visual.visible
	if value:
		climb.stop()
		moves.stop()
		jet.stop()
		_is_aiming = false
		_view_model.hide()
		_pointer.hide()
	elif is_local:
		_apply_view()


## Стоит на площадке прокачанной башни или в рубке базы: бруствер прикрывает.
func is_on_deck() -> bool:
	if not is_inside_tree():
		return false
	for turret: Node in get_tree().get_nodes_in_group("turrets"):
		if turret.is_on_deck(global_position):
			return true
	for core: Node in get_tree().get_nodes_in_group("core"):
		if core.town and core.town.bridge.is_in_cabin(global_position):
			return true
	return false


## Едет по кривой: луч базы поднимает героя в рубку.
func ride(path: Curve3D) -> void:
	set_prone(false)
	climb.stop()
	moves.stop()
	jet.stop()
	_lift_path = path
	_lift_way = 0.0


func _advance_ride(delta: float) -> bool:
	if _lift_path == null:
		return false
	_lift_way += LIFT_SPEED * delta
	var length: float = _lift_path.get_baked_length()
	velocity = Vector3.ZERO
	global_position = _lift_path.sample_baked(_lift_way)
	# В окно влезает только пригнувшись.
	set_crouching(_lift_way > length - 4.5)
	if _lift_way >= length:
		_lift_path = null
	return true


## Есть ли в игре герой с таким номером. Тем, кто не вошёл в бой, сервер не верит.
func _is_player(id: int) -> bool:
	return get_tree().get_nodes_in_group("player").any(func(hero: Player) -> bool: return hero.peer_id == id)


## Камера героя: на неё возвращаемся из режима командира.
func get_camera() -> Camera3D:
	return _camera


## Точка, в которую целятся враги: грудь героя.
func get_aim_point() -> Vector3:
	if is_prone:
		return global_position + Vector3.UP * prone_gun_height
	return global_position + Vector3.UP * (1.1 - (crouch_drop if is_crouching else 0.0))


## Куда попал луч: голова, тело или ноги. Нужно, когда герои — противники.
func get_zone(from: Vector3, direction: Vector3, point: Vector3) -> Blaster.Zone:
	var drop: float = crouch_drop if is_crouching else 0.0
	var head: Vector3 = global_position + Vector3.UP * (1.6 - drop)
	if is_prone:
		# Лежит головой вперёд.
		head = global_position + Vector3.UP * 0.5 - _visual.global_basis.z * 0.35
	var nearest: Vector3 = from + direction * maxf((head - from).dot(direction), 0.0)
	if nearest.distance_to(head) < 0.25:
		return Blaster.Zone.HEAD
	if is_prone:
		return Blaster.Zone.BODY
	return Blaster.Zone.LIMB if point.y - global_position.y < 0.75 - drop else Blaster.Zone.BODY


## Присед держат кнопкой, а лечь и встать — одно нажатие. В прыжке стоим,
## а под низким потолком остаёмся внизу, даже если кнопку отпустили.
func _update_stance() -> void:
	_has_got_up = false
	if is_prone:
		var gets_up: bool = _is_controlled and (Input.is_action_just_pressed("prone") or Input.is_action_just_pressed("jump") \
			or Input.is_action_just_pressed("sprint") or Input.is_action_just_pressed("crouch"))
		_fall_time = 0.0 if is_on_floor() else _fall_time + get_physics_process_delta_time()
		if (gets_up or _fall_time > 0.2) and _has_room(crouch_height):
			set_crouching(not _has_room(_stand_height))
			set_prone(false)
			_has_got_up = true
		return
	if _is_controlled and Input.is_action_just_pressed("prone") and is_on_floor():
		set_crouching(false)
		set_prone(true)
		return
	var wants: bool = moves.is_low() or (_is_controlled and Input.is_action_pressed("crouch") and is_on_floor())
	if wants or not is_crouching or _has_room(_stand_height):
		set_crouching(wants)


func set_crouching(value: bool) -> void:
	if value != is_crouching:
		is_crouching = value
		_resize_body()


func set_prone(value: bool) -> void:
	if value != is_prone:
		is_prone = value
		_resize_body()


## Меняет высоту тела. Ступни остаются на месте, опускается макушка.
func _resize_body() -> void:
	var height: float = prone_height if is_prone else crouch_height if is_crouching else _stand_height
	(_collision.shape as CapsuleShape3D).height = height
	_collision.position.y = height / 2.0
	_blaster.position.y = prone_gun_height if is_prone else _blaster_height - (crouch_drop if is_crouching else 0.0)
	_name_label.position.y = _label_height - (prone_drop if is_prone else crouch_drop if is_crouching else 0.0)


func _get_camera_drop() -> float:
	if not health.is_alive():
		# Камера смотрит на лежащего героя.
		return 1.1
	return prone_drop if is_prone else crouch_drop if is_crouching else 0.0


## Хватает ли места над головой: двигаем шар вверх до нужного роста.
func _has_room(height: float) -> bool:
	var capsule: CapsuleShape3D = _collision.shape
	if capsule.height >= height:
		return true
	var head := SphereShape3D.new()
	head.radius = capsule.radius - 0.05
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = head
	query.transform.origin = global_position + Vector3.UP * (capsule.height - head.radius - 0.05)
	query.motion = Vector3.UP * (height - capsule.height + 0.05)
	query.exclude = [get_rid()]
	query.collision_mask = WORLD_LAYER
	return get_world_3d().direct_space_state.cast_motion(query)[0] >= 1.0


func _apply_gravity_and_jump(delta: float) -> void:
	var gravity: Vector3 = get_gravity() * gravity_scale
	if not is_on_floor():
		velocity += gravity * delta
	elif _is_controlled and Input.is_action_just_pressed("jump") and not is_prone and not _has_got_up and _has_room(_stand_height):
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
	if is_prone:
		speed = prone_speed
	elif _is_aiming:
		speed = minf(aim_walk_speed, crouch_speed) if is_crouching else aim_walk_speed
	elif is_crouching:
		speed = crouch_speed
	elif Input.is_action_pressed("sprint"):
		speed = sprint_speed
	speed *= (1.0 + HeroSkills.get_bonus(skills, "run")) * (1.3 if abilities.is_raging() else 1.0) * Mission.get_load_factor(self)
	var acceleration: float = ground_acceleration if is_on_floor() else air_acceleration

	if is_on_floor() and velocity.y <= 0.0:
		_is_launched = false
	if _is_launched:
		acceleration = 0.0 if direction.is_zero_approx() else air_acceleration * 0.3

	# Меняем только горизонтальную скорость, вертикальной занят прыжок.
	var horizontal := Vector3(velocity.x, 0.0, velocity.z)
	horizontal = horizontal.move_toward(direction * speed, acceleration * delta)
	velocity.x = horizontal.x
	velocity.z = horizontal.z

	var is_in_stance: bool = _is_in_combat_stance()
	if is_in_eyes():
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
	return _is_aiming or _stance_time_left > 0.0 or (is_local and is_in_eyes() and not climb.is_active)


func _update_weapon(delta: float) -> void:
	# Невидимая линия выстрела наклоняется вверх и вниз вслед за камерой.
	var target_pitch: float = _spring_arm.rotation.x if _is_in_combat_stance() else 0.0
	_blaster.rotation.x = lerp_angle(_blaster.rotation.x, target_pitch, 1.0 - exp(-turn_speed * delta))

	_trigger_memory = maxf(_trigger_memory - delta, 0.0)
	var is_pulled: bool = Input.is_action_pressed("shoot") or _trigger_memory > 0.0
	if not is_pulled:
		_wait_for_trigger_release = false
	if is_gun_down:
		_burst_left = 0
		_stance_time_left = 0.0
		return
	if climb.is_active or not moves.can_shoot() or not _is_controlled or not gun.can_fire():
		_burst_left = 0
	# Начатая очередь достреливается, даже если кнопку отпустили.
	if _burst_left <= 0 and (not is_pulled or _wait_for_trigger_release or not _is_controlled or climb.is_active or not moves.can_shoot()):
		return

	_stance_time_left = COMBAT_STANCE_TIME
	if gun.get_ammo() <= 0:
		gun.reload()
	if _blaster.can_shoot() and gun.can_fire():
		# Перед выстрелом сразу разворачиваемся, чтобы не стрелять из-за спины.
		_visual.rotation.y = _camera_pivot.rotation.y
		_blaster.rotation.x = _spring_arm.rotation.x
		var body_point: Vector3 = _get_face()
		_animation.raise_gun(_spring_arm.rotation.x)
		var barrel_tip: Vector3 = _view_model.get_barrel_tip() if is_in_eyes() else _animation.get_barrel_tip()
		_blaster.is_last_shot = gun.get_ammo() == 1 and gun.get_magazine() > 1
		_blaster.shoot(_find_aim_point(), body_point, barrel_tip, [get_rid()], gun.get_spread(), _spring_arm.global_position)
		var weapon: WeaponData = _blaster.weapon
		_trigger_memory = 0.0
		_burst_left = (_burst_left if _burst_left > 0 else weapon.burst) - 1
		if _burst_left > 0:
			_blaster.hurry(weapon.burst_interval)
		_view_model.fire(0.35 + _blaster.weapon.kick * 0.3)
		_animation.kick(_blaster.weapon.kick)
		gun.fire()
		CameraShake.add(_camera, _camera.global_position, 0.12 + _blaster.weapon.kick * 0.06)


## Меняет оружие. Пользуется им магазин обороны.
func set_weapon(weapon: WeaponData) -> void:
	var index: int = HeroGear.WEAPONS.find(weapon)
	_apply_gear(HeroGear.pack(index, HeroGear.unpack_levels(_gear), get_fitting(index), _get_paint()))


## Своя раскраска берётся из прогресса, у товарища — из того, что пришло по сети.
func _get_paint() -> int:
	return Progress.get_paint() if is_local else HeroGear.unpack_paint(_gear)


## Обвесы на этом оружии, упакованные в число, см. Attachments.
func get_fitting(index: int) -> int:
	return _fittings.get(index, HeroGear.WEAPONS[index].parts)


## Ставит обвесы. Если это оружие в руках, оно меняется сразу.
func set_fitting(index: int, parts: int) -> void:
	_fittings[index] = parts
	if index == HeroGear.unpack_weapon(_gear):
		set_weapon(HeroGear.WEAPONS[index])


## Новый бой: обвесы прошлого пропадают.
func clear_fittings() -> void:
	_fittings.clear()


func get_gear_levels() -> Dictionary[String, int]:
	return HeroGear.unpack_levels(_gear)


## Надевает улучшения: броню, ранец, ускоритель.
func set_gear_levels(levels: Dictionary[String, int]) -> void:
	_apply_gear(HeroGear.pack(HeroGear.unpack_weapon(_gear), levels, HeroGear.unpack_parts(_gear), _get_paint()))


func get_gear() -> int:
	return _gear


## Одинаково работает для своего героя и для товарища по сети.
func _apply_gear(value: int) -> void:
	var index: int = HeroGear.unpack_weapon(value)
	var parts: int = HeroGear.unpack_parts(value)
	var paint: int = HeroGear.unpack_paint(value)
	if index != HeroGear.unpack_weapon(_gear) or parts != HeroGear.unpack_parts(_gear) or paint != HeroGear.unpack_paint(_gear):
		var weapon: WeaponData = Attachments.fit(HeroGear.WEAPONS[index], parts)
		weapon.paint = paint
		_blaster.set_weapon(weapon)
		_view_model.set_weapon(weapon)
		gun.set_weapon(weapon)
		_animation.set_weapon(weapon)
	var levels: Dictionary[String, int] = HeroGear.unpack_levels(value)
	if levels != HeroGear.unpack_levels(_gear):
		_animation.wear(levels)
		jet.set_level(levels.jetpack)
		var pack: Node3D = _animation.hero_aim.get_skeleton().get_node_or_null("Gear_jetpack/Jetpack")
		if pack:
			jet.attach_flames(pack)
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
func throw_grenade(from: Vector3, to: Vector3, is_nuke: bool = false) -> void:
	_launch_grenade(from, to, true, is_nuke)
	if Network.is_online():
		_show_grenade.rpc(from, to, is_nuke)


@rpc("any_peer", "call_remote", "reliable")
func _show_grenade(from: Vector3, to: Vector3, is_nuke: bool) -> void:
	if multiplayer.get_remote_sender_id() == peer_id and Network.mode != Network.Mode.SERVER:
		_launch_grenade(from, to, false, is_nuke)


func _launch_grenade(from: Vector3, to: Vector3, is_real: bool, is_nuke: bool) -> void:
	var grenade: MortarShell = MortarShell.create()
	grenade.is_real = is_real
	# Радиус у всех одинаковый на вид, а ранит тот, кто бросил.
	var bonus: float = 1.0 + HeroSkills.get_bonus(skills, "grenade_power")
	grenade.radius = MortarShell.RADIUS * sqrt(bonus)
	grenade.team = team
	grenade.has_push = true
	grenade.flight_time = 0.75
	grenade.arc_height = 2.2
	grenade.scale = Vector3.ONE * 0.7
	grenade.ruin_damage = roundi(GRENADE_RUIN * bonus)
	if is_nuke:
		grenade.is_nuke = true
		grenade.radius = NUKE_RADIUS
		grenade.ruin_damage = NUKE_RUIN
		grenade.flight_time = 1.7
		grenade.arc_height = 5.0
		grenade.scale = Vector3.ONE * 1.7
		DangerZone.show_at(get_parent(), to, NUKE_RADIUS, 1.7)
	get_parent().add_child(grenade)
	grenade.launch(from, to, NUKE_DAMAGE if is_nuke else roundi(GRENADE_DAMAGE * bonus))


func get_weapon() -> WeaponData:
	return _blaster.weapon


func set_fire_speed(value: float) -> void:
	_blaster.fire_speed = value


## Куда смотрит прицел: точка на стене, на земле или на враге.
func get_blaster() -> Blaster:
	return _blaster


func get_look_point() -> Vector3:
	return _find_aim_point()


func get_view_yaw() -> float:
	return _camera_pivot.rotation.y


## Куда смотрит камера, вместе с наклоном вверх и вниз.
func get_view_basis() -> Basis:
	return _spring_arm.global_basis


func play_move_sound(kind: HeroMoves.Kind) -> void:
	_sounds.play_move(kind)
	if is_local and kind in [HeroMoves.Kind.MELEE, HeroMoves.Kind.FINISH]:
		_view_model.fire(1.6)


## Приём ведёт героя: фигура смотрит туда, куда он движется.
func _turn_in_move(delta: float) -> void:
	if is_in_eyes():
		_visual.rotation.y = _camera_pivot.rotation.y
		return
	var flat: Vector3 = velocity * Vector3(1, 0, 1)
	if flat.length() > 0.5 and not (_is_in_combat_stance() and moves.can_shoot()):
		_visual.rotation.y = lerp_angle(_visual.rotation.y, atan2(-flat.x, -flat.z), 1.0 - exp(-22.0 * delta))


func is_controlled() -> bool:
	return _is_controlled


## Смотрим ли глазами героя: такой вид выбран или подняли прицел с кратностью.
## Сбитого героя всегда видно со стороны.
func is_in_eyes() -> bool:
	return vehicle == null and health.is_alive() and (is_first_person or (_blaster.weapon.zoom > 0.0 and gun.aim > 0.25))


## Отдача поворачивает камеру, а сильная оптика ещё и чуть плывёт.
func _update_recoil(delta: float) -> void:
	var turn: Vector2 = gun.take_turn(delta)
	_camera_pivot.rotation.y -= turn.x
	_spring_arm.rotation.x = clampf(_spring_arm.rotation.x + turn.y, deg_to_rad(min_pitch), deg_to_rad(max_pitch))
	var sway: Vector2 = gun.get_sway(delta)
	_camera.rotation.x = sway.y
	_camera.rotation.y = sway.x
	_camera.rotation.z = deg_to_rad(gun.roll) + moves.get_camera_roll() if health.is_alive() else 0.0


## Рассказывает анимациям и звукам, что сейчас делает герой.
func _update_animation(delta: float) -> void:
	var local_velocity: Vector3 = _visual.global_basis.inverse() * velocity
	_animation.update(local_velocity, is_on_floor(), _is_in_combat_stance(), _spring_arm.rotation.x, delta, is_crouching, is_prone, _get_grip())
	_sounds.update(velocity, is_on_floor())
	moves.show(delta)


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
	_animation.kick(_blaster.weapon.kick * 0.4)
	# У дробовика много лучей за раз, а вспышка и звук одни.
	var is_new_shot: bool = Time.get_ticks_msec() - _last_flash > 45
	if is_new_shot:
		_last_flash = Time.get_ticks_msec()
	_blaster.show_shot(_animation.get_barrel_tip(), to, has_hit, normal, is_new_shot)


## Середина головы: от неё меряем, что перед лицом.
func _get_face() -> Vector3:
	return global_position + Vector3.UP * maxf(eye_height - _camera_drop, 0.3)


## Стена ближе длины пушки. Отпускает чуть дальше, чем берёт, иначе пушка дрожала бы.
func _is_facing_wall() -> bool:
	if vehicle or is_inside or climb.is_active:
		return false
	var from: Vector3 = _get_face()
	var query := PhysicsRayQueryParameters3D.create(from, from - _camera.global_basis.z * (WALL_FAR if is_gun_down else WALL_NEAR), 1, [get_rid()])
	var hit: Dictionary = Team.look(get_world_3d(), query)
	# Пол и подоконник не мешают: лёжа земля всегда рядом.
	return not hit.is_empty() and hit.normal.y < 0.7


## Смотрит ли прицел на врага. По грубой форме: это только подсветка.
func is_foe_ahead() -> bool:
	var from: Vector3 = _spring_arm.global_position
	var to: Vector3 = from - _camera.global_basis.z * minf(_blaster.weapon.max_range, AIM_RANGE)
	var hit: Dictionary = Team.cast_ray(get_world_3d(), from, to, Blaster.HIT_LAYERS, [get_rid()], team, false)
	return not hit.is_empty() and "robot" in hit.collider and hit.collider.robot.health.is_alive() and not hit.collider.robot.is_cloaked


## Находит точку в мире, на которую указывает прицел.
func _find_aim_point() -> Vector3:
	# Луч начинаем рядом с героем, а не от камеры: иначе можно «попасть»
	# в предмет, который стоит между камерой и героем.
	var from: Vector3 = _spring_arm.global_position
	var to: Vector3 = from - _camera.global_basis.z * (AIM_RANGE if vehicle == null else vehicle.shot_range)
	var hit: Dictionary = Blaster.cast_precise(get_world_3d(), from, to, [get_rid()], team)
	return hit.position if hit else to


## Проверяет, сколько места справа от героя: камера не должна уйти в стену.
func _measure_shoulder_space() -> void:
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = _spring_arm.shape
	query.transform.origin = global_position + Vector3.UP * (camera_height - _camera_drop)
	if is_in_eyes():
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
	if not health.is_alive():
		_circle_fallen(delta)
		return
	if vehicle:
		_view_model.hide()
		_camera.attributes = null
		var part: float = vehicle.get_speed() / vehicle.get_top_speed()
		_spring_arm.spring_length = lerpf(_spring_arm.spring_length, vehicle.camera_distance + part * 1.6, weight * 0.4)
		_spring_arm.position.x = lerpf(_spring_arm.position.x, 0.0, weight)
		_camera.fov = lerpf(_camera.fov, camera_fov + part * 16.0, weight * 0.5)
		return
	var is_scoped: bool = _blaster.weapon.zoom > 0.0
	# В окуляр ×4 и ×8 пушка не видна: вместо неё рисуется сам прицел.
	_view_model.visible = is_in_eyes() and not is_looking_through_scope()
	var squeeze: float = 1.0 - gun.punch * 0.02
	_blur_gun(is_scoped)
	if is_in_eyes():
		var aim_fov_now: float = _get_zoomed_fov(maxf(_blaster.weapon.zoom, optic_base_zoom)) if is_scoped else aim_first_person_fov
		_camera.fov = lerpf(first_person_fov, aim_fov_now, smoothstep(0.0, 1.0, gun.aim)) * squeeze
		return
	var distance: float = aim_camera_distance if _is_aiming else camera_distance
	_spring_arm.spring_length = lerpf(_spring_arm.spring_length, distance, weight)
	# Со стороны толчок тоже виден: картинка чуть сжимается и сразу отпускает.
	_calm_fov = lerpf(_calm_fov, aim_camera_fov if _is_aiming else camera_fov, weight)
	_camera.fov = _calm_fov * squeeze
	# От стены отодвигаемся сразу, обратно возвращаемся плавно.
	var offset: float = lerpf(_spring_arm.position.x, _free_shoulder_offset, weight)
	_spring_arm.position.x = minf(offset, _free_shoulder_offset)


## Глаз смотрит вдаль через прицел, поэтому всё, что ближе прицела, расплывается.
## Пушка нарисована «сплющенной» к камере (z_clip_scale 0.3), и расстояния тут маленькие.
func _blur_gun(is_scoped: bool) -> void:
	var power: float = smoothstep(0.4, 1.0, gun.aim) if is_scoped and is_in_eyes() and _view_model.visible and Graphics.values.detail >= 2 else 0.0
	if power <= 0.0:
		_camera.attributes = null
		return
	if _aim_blur == null:
		_aim_blur = CameraAttributesPractical.new()
		_aim_blur.dof_blur_near_enabled = true
		_aim_blur.dof_blur_near_distance = 0.057
		_aim_blur.dof_blur_near_transition = 0.03
	_aim_blur.dof_blur_amount = 0.09 * power
	_camera.attributes = _aim_blur


## Героя сбили: камера отъезжает и медленно обходит его по кругу.
func _circle_fallen(delta: float) -> void:
	_view_model.hide()
	var weight: float = 1.0 - exp(-1.5 * delta)
	_camera_pivot.rotation.y += 0.16 * delta
	_spring_arm.rotation.x = lerp_angle(_spring_arm.rotation.x, -0.45, weight)
	_spring_arm.spring_length = lerpf(_spring_arm.spring_length, 5.0, weight)
	_spring_arm.position.x = lerpf(_spring_arm.position.x, 0.0, weight)
	_camera.fov = lerpf(_camera.fov, camera_fov, weight)


## Лазерная точка: красное пятно там, куда смотрит прицел. Видит её только хозяин.
func _update_pointer() -> void:
	var is_on: bool = _blaster.weapon.has_pointer and vehicle == null and health.is_alive() and not gun.is_reloading() and _camera.current
	_pointer.visible = is_on
	if not is_on:
		return
	var point: Vector3 = _find_aim_point()
	var distance: float = _camera.global_position.distance_to(point)
	_pointer.global_position = point + _camera.global_position.direction_to(point) * -0.05
	_pointer.scale = Vector3.ONE * clampf(distance * 0.12, 0.6, 5.0) * _camera.fov / camera_fov


## Угол обзора, при котором всё выглядит крупнее ровно в zoom раз.
func _get_zoomed_fov(zoom: float) -> float:
	return rad_to_deg(2.0 * atan(tan(deg_to_rad(first_person_fov * 0.5)) / zoom))


## Глаз уже у окуляра сильной оптики.
func is_looking_through_scope() -> bool:
	return _blaster.weapon.zoom >= GunHandling.SWAY_ZOOM and gun.aim > 0.75


func get_camera_fov() -> float:
	return _camera.fov


## Включает выбранный вид: от первого или от третьего лица.
func _apply_view() -> void:
	_was_in_eyes = is_in_eyes()
	# Из глаз своё тело не видно, остаётся только тень. Руку рисует ViewModel.
	for mesh: MeshInstance3D in $Visual/Model.find_children("*", "MeshInstance3D", true, false):
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if _was_in_eyes else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_view_model.visible = _was_in_eyes
	# Рука с пушкой совсем близко: обычная камера её бы срезала.
	_blaster.set_flash_size(0.5 if _was_in_eyes else 0.85)
	_camera.near = 0.03 if _was_in_eyes else 0.05
	if _was_in_eyes:
		_spring_arm.spring_length = 0.0
		_spring_arm.position.x = 0.0
	_camera.fov = first_person_fov if _was_in_eyes else camera_fov


## Захватывает курсор для игры или отпускает его. Вызывает меню.
func set_controlled(value: bool) -> void:
	_is_controlled = value
	_wait_for_trigger_release = value
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if value else Input.MOUSE_MODE_VISIBLE


func _rotate_camera(mouse_delta: Vector2) -> void:
	# При приближении мышь замедляется, чтобы было легче целиться.
	var usual_fov: float = first_person_fov if is_in_eyes() else camera_fov
	mouse_delta *= tan(deg_to_rad(_camera.fov * 0.5)) / tan(deg_to_rad(usual_fov * 0.5)) * GameSettings.mouse_speed
	# Влево/вправо крутим опору, вверх/вниз — только «палку» с камерой.
	_camera_pivot.rotation.y -= deg_to_rad(mouse_delta.x * mouse_sensitivity)
	_view_model.add_sway(mouse_delta)
	gun.compensate(-deg_to_rad(mouse_delta.y * mouse_sensitivity))
	var pitch: float = _spring_arm.rotation.x - deg_to_rad(mouse_delta.y * mouse_sensitivity)
	_spring_arm.rotation.x = clampf(pitch, deg_to_rad(min_pitch), deg_to_rad(max_pitch))


## Возвращает героя на место появления. На новый бой всех зовёт сервер.
@rpc("authority", "call_remote", "reliable")
func respawn() -> void:
	if not is_local:
		return
	climb.stop()
	global_transform = _spawn_transform
	velocity = Vector3.ZERO
	# Это мгновенный перенос, сглаживать его не нужно.
	reset_physics_interpolation()


## Погибший не повисает в воздухе: падает на землю и немного скользит.
func _slide_fallen(delta: float) -> void:
	var flat: Vector3 = (velocity * Vector3(1, 0, 1)).move_toward(Vector3.ZERO, 16.0 * delta)
	velocity = flat + Vector3.UP * (0.0 if is_on_floor() else velocity.y - get_gravity_force() * delta)
	move_and_slide()


## Герой падает. Меню поражения откроет GameMenu.
func _die() -> void:
	jet.stop()
	moves.stop()
	_hook_time = 0.0
	climb.stop()
	_is_aiming = false
	# Об лежащего товарища никто не спотыкается.
	collision_layer = 0
	_animation.active = false
	var ahead: float = velocity.dot(-_visual.global_basis.z)
	_fall.drop(self, is_prone or ahead > 3.0)


## Герой вернулся в бой: в сетевой игре это бывает с новой волной.
func _stand_up() -> void:
	gun.refill()
	killer = ""
	set_crouching(false)
	set_prone(false)
	_fall.stand_up()
	_animation.active = true
	collision_layer = HERO_LAYER


## Кто за этим компьютером, известно не сразу: команда товарищей
## определяется заново, когда появился наш герой.
func _update_label() -> void:
	_name_label.visible = not (is_local or _is_foe())


## Боец сменил вид: по сети он приходит с первым сообщением о герое.
func set_look(value: int) -> void:
	look = HeroSkins.clean(value)
	paint_armor($Visual/Model)
	_animation.wear(HeroGear.unpack_levels(_gear))
	var pack: Node3D = _animation.hero_aim.get_skeleton().get_node_or_null("Gear_jetpack/Jetpack")
	if pack:
		jet.attach_flames(pack)
	_view_model.set_look(look, _get_team_color())
	if is_local:
		_apply_view()
	if is_hidden:
		set_hidden(true)


## Красит броню в цвет игрока и подписывает товарищей.
func _apply_slot_look() -> void:
	_update_label()
	_name_label.text = get_title()
	# Ник игрок выбрал сам: его не переводим.
	_name_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED if nickname else Node.AUTO_TRANSLATE_MODE_ALWAYS
	_name_label.modulate = get_color()
	paint_armor($Visual/Model)


## Красит броню любой фигуры этого героя: его самого и водителя на ховербайке.
func paint_armor(model: Node3D) -> void:
	var skeleton: Skeleton3D = model.get_node("Robot_Skeleton/Skeleton3D")
	HeroSkins.dress(skeleton, look, _get_team_color())
	if slot == 0 and not Network.is_bases:
		return
	var armor: StandardMaterial3D = ARMOR.duplicate()
	armor.albedo_color = Color.WHITE.lerp(get_color(), 0.7) if Network.is_bases else get_color()
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		for i in mesh.mesh.get_surface_count():
			if mesh.mesh.surface_get_material(i) == ARMOR:
				mesh.set_surface_override_material(i, armor)


## Цвет команды для костюма. Прозрачный — команд нет.
func _get_team_color() -> Color:
	return get_color() if Network.is_bases else Color.TRANSPARENT


## Цвет героя: в «Двух базах» — цвет команды.
func get_color() -> Color:
	return Team.COLORS[team] if Network.is_bases else SLOT_COLORS[slot]


## Противник того, кто сидит за этим компьютером.
func _is_foe() -> bool:
	return Network.is_bases and not is_local and team != Team.get_local(get_tree())


## Рентген товарищей не касается, а ники врагов в «Двух базах» скрыты всегда.
func set_revealed(value: bool) -> void:
	_name_label.visible = not (is_local or _is_foe()) or (value and not _is_foe())
