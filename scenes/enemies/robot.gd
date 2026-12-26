class_name Robot
extends CharacterBody3D
## Робот-враг. Его «мозг» — машина состояний: в каждый момент он делает
## что-то одно, а правила в _think решают, когда переключиться.
## В сетевой игре думает только сервер, у игроков робот повторяет его движения.

enum State {
	IDLE, ## Стоит и ждёт, пока не увидит героя.
	CHASE, ## Идёт к герою в обход препятствий.
	ATTACK, ## Стоит и стреляет.
	DEAD, ## Погиб.
	COVER, ## Ранен и пережидает за укрытием.
}

## Во что попали. По числам от GUN_LEFT у босса идут его детали.
enum Part { BODY, LEGS, LEFT_SHIELD, RIGHT_SHIELD, BLAST, BOSS_PARTS }

## Во сколько раз моб быстрее на дальней половине большой карты и где она начинается.
## Сколько секунд можно топтаться на месте.
const JAM_TIME: float = 2.0
## Кто столько секунд идёт и никуда не приходит, выпрыгивает на дорогу.
const LOST_TIME: float = 4.0
const HOP_TIME: float = 0.7
const HURRY: float = 1.7
const HURRY_FROM: float = 50.0
## От дальнего края карты бегут ещё быстрее.
const RUSH: float = 3.0
const RUSH_FROM: float = 98.0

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
## С какого расстояния в обороне бросает базу и идёт на героя.
@export var hunt_range: float = AGGRO_RANGE
## Сколько кредитов дают за него в обороне.
@export var bounty: int = 15
## На какую высоту целиться, чтобы попасть в середину.
@export var aim_height: float = 0.9

## Та же модель, разрезанная на жёсткие куски: рисуется намного быстрее.
@export var rigid: RigidParts

@export_group("Куда попали")
## Голова: где она относительно модели (вперёд — минус Z) и её размер.
@export var head_point: Vector3 = Vector3(0.0, 0.7, -0.5)
@export var head_radius: float = 0.34
## Попадание в голову убивает сразу. У великанов это просто слабое место.
@export var is_head_deadly: bool = true
## Ниже этой высоты и дальше от середины — ноги и щиты.
@export var limb_height: float = 0.35
@export var body_half_width: float = 0.6

const XRAY: Material = preload("res://scenes/enemies/xray.tres")
const WRECK: PackedScene = preload("res://scenes/enemies/robot_wreck.tscn")
const MATERIAL: StandardMaterial3D = preload("res://assets/models/robot/robot_material.tres")
## За сколько секунд до выстрела загораются глаза и шар у дула: это подсказка игроку.
const WARNING_TIME: float = 0.45
## Как часто прокладывать путь заново. Каждый кадр не нужно, это дорого.
const REPATH_INTERVAL: float = 0.2
## База и башни стоят на месте: дорогу к ним так часто искать незачем.
const STILL_REPATH: float = 2.5
## Поиск дороги по большой карте — около миллисекунды. Больше стольких
## поисков за шаг физики не делаем, остальные мобы ждут следующего шага.
const PATHS_PER_STEP: int = 2
const WAKE_UP_FRAMES: int = 4
const EYE_HEIGHT: float = 1.6
const EYE_GLOW: float = 2.0
const EYE_WARNING_GLOW: float = 24.0
## Во сколько раз ускорить анимацию ходьбы на полной скорости робота.
const WALK_ANIMATION_SPEED: float = 3.5
## Что может заслонить героя: стены (слой 1). И сами герои (слой 4).
const SIGHT_LAYERS: int = 1 | 8
## Другой герой должен быть ближе хотя бы на столько метров,
## чтобы робот переключился на него. Иначе он метался бы между двумя.
const SWITCH_DISTANCE: float = 2.0
## В режиме обороны робот отвлекается на героя только с такого расстояния.
const AGGRO_RANGE: float = 10.0
## Невидимого фантома башни замечают только так близко.
const CLOAK_SIGHT: float = 7.0
## Признак для сети: робот вот-вот выстрелит.
const FLAG_WARNING: int = 1
## Два бита для сети: какой это элитный моб.
const ELITE_SHIFT: int = 1
const FLAG_CRIPPLED: int = 8
## Моба прикрывает щит оракула. И фантом сейчас невидим.
const FLAG_WARD: int = 1 << 9
const FLAG_CLOAK: int = 1 << 10
## Какую часть урона пропускает щит оракула.
const WARD_FACTOR: float = 0.5
## Два бита: какие щиты сбиты. У босса здесь четыре детали.
const BROKEN_SHIFT: int = 4
const SHIELD: PackedScene = preload("res://assets/models/robot/robot_shield.glb")
## Урон по ногам, после которого моб хромает, и по щиту, после которого тот отлетает.
## Доля от полного здоровья.
const LEGS_SHARE: float = 0.3
const SHIELD_SHARE: float = 0.4
## Выстрел, отнявший такую долю здоровья, сбивает с шага.
const STAGGER_SHARE: float = 0.4
## Как далеко ищет укрытие и сколько в нём сидит.
const COVER_RANGE: float = 11.0
const COVER_TIME: float = 1.8
const THREAT_RANGE: float = 30.0
const DODGE_SPEED: float = 9.0
const DODGE_TIME: float = 0.3
const DODGE_CHECK: float = 0.1
const DODGE_RANGE: float = 42.0

## Элитные мобы: сильнее обычных и светятся. Награда за них вдвое больше.
enum Elite {
	NONE,
	FAST, ## Очень быстрый, жёлтый.
	ARMORED, ## Толстая броня, фиолетовый.
	BURNING, ## Взрывается после смерти, красный.
}
const ELITE_NAMES: Array[String] = ["", "Быстрый ", "Бронированный ", "Горящий "]
const ELITE_COLORS: Array[Color] = [Color.WHITE, Color(1.0, 0.85, 0.15), Color(0.7, 0.35, 1.0), Color(1.0, 0.25, 0.05)]
const ELITE_BLAST: float = 4.5
## С какой скоростью робот в бою ходит боком, доля обычной.
const STRAFE_SPEED: float = 0.45
## Как часто бойцы ищут, с кем подраться, в кадрах физики.
const SEARCH_FRAMES: int = 15
## Ближе этого боец считает, что дошёл до точки пути.
const ROUTE_REACH: float = 6.0
## Кто держит место: насколько точно встаёт, как далеко замечает врага и отходит.
const POST_REACH: float = 1.6
const POST_SIGHT: float = 20.0
const POST_LEASH: float = 22.0

## Не через preload: скрипты ссылаются друг на друга, и сцена бывала пустой.
static var _bolt_scene: PackedScene
var state: State = State.IDLE
## Как часто двигается модель.
var _pace := AnimationPace.new()
## Летает: стены и земля ему не мешают.
var is_flying: bool = false

## Куда идти и что ломать, если героя рядом нет. В режиме волн не задано.
var goal: Structure
## Место пилота. Есть только у бойцов «Двух баз».
var pilot: RobotPilot
## Чей это боец. Мобы в обороне — красные.
var team: int = Team.RED
var elite: Elite = Elite.NONE
## Взрыв после смерти: радиус в метрах. Ноль — не взрывается.
@export var death_blast: float = 0.0
## Точки, через которые боец идёт к цели: так выбирают один из двух путей.
var route: Array[Vector3] = []
## Приказ командира «Баз»: держаться этого места. INF — приказа нет, идёт в атаку.
var post := Vector3.INF

## Герой или постройка, на которую робот сейчас нацелен.
var _target: PhysicsBody3D
var _attack_timer: float = 0.0
var _repath_timer: float = 0.0
## К кому ведёт найденная дорога.
var _path_target: Node3D
static var _path_frame: int = 0
static var _path_count: int = 0
var _flash_tween: Tween
var _meshes: Array[MeshInstance3D] = []
var _overlay_now: Material = null
var _solid_parts: Array[MeshInstance3D] = []
var _last_health: int
var _charge_time: float = 0.0
## Замороженный робот медленнее: 1 — обычная скорость, 0.5 — вдвое ниже.
var _speed_factor: float = 1.0
var _chill_time: float = 0.0
var _blind_time: float = 0.0
var _pull_time: float = 0.0
var _pull_point: Vector3
var _knock_time: float = 0.0
var _strafe_side: float = [-1.0, 1.0].pick_random()
var _strafe_time: float = 0.0
## Цвет плёнки в покое: у элитных она светится всегда.
var _rest_color := Color(1.0, 0.75, 0.6, 0.0)
## Чужой боец, с которым дерёмся.
var _rival: Robot
var _next_search: int = 0
var is_crippled: bool = false
var is_cloaked: bool = false
var is_warded: bool = false
var _ward_time: float = 0.0
var _ward_rest: float = 0.0
## Биты: какие щиты или детали уже сбиты.
var broken: int = 0
var _legs_damage: float = 0.0
var _parts_damage: Dictionary[int, float] = {}
var _stagger_time: float = 0.0
var _stagger_wait: float = 0.0
var _knock_wait: float = 0.0
var _jam_point := Vector3.INF
var _jam_time: float = 0.0
var _lost_point := Vector3.INF
var _lost_time: float = 0.0
## Отскок вбок: куда, сколько ещё, когда можно снова и давно ли в него целятся.
var _dodge_way: Vector3
var _dodge_time: float = 0.0
var _dodge_wait: float = randf_range(0.5, 2.0)
var _aimed_time: float = 0.0
var _feel := BodyFeel.new()
## Собран ремонтником из обломков: второй раз его уже не соберут.
var is_rebuilt: bool = false
## Прыжок на дорогу: откуда, куда и сколько ещё лететь.
var _hop_from: Vector3
var _hop_to: Vector3
var _hop_time: float = 0.0
## Сколько ещё робот проходит сквозь своих.
var _free_time: float = 0.0
var _cover_point: Vector3
var _cover_time: float = 0.0
var _cover_wait: float = 0.0
var _wants_cover: bool = false
var _limp: float = 0.0
var _plates_left: int = 2

@onready var health: Health = $Health
@onready var _agent: NavigationAgent3D = $NavigationAgent3D
@onready var _visual: Node3D = $Visual
@onready var _muzzle: Marker3D = $Visual/Muzzle
## Шар энергии у дула: растёт перед самым выстрелом.
@onready var _charge: MeshInstance3D = $Visual/Muzzle/Charge
@onready var _animation: AnimationTree = get_node_or_null("AnimationTree")
@onready var _motion: NetMotion = $Motion
@onready var _walk_sound: AudioStreamPlayer3D = $WalkSound
@onready var _charge_sound: AudioStreamPlayer3D = $ChargeSound
## Своя копия материала: иначе глаза вспыхивали бы сразу у всех роботов.
@onready var _material: StandardMaterial3D = MATERIAL.duplicate()
@onready var _model: Node3D = $Visual/Model
@onready var _model_rest: Transform3D = _model.transform
## Светлая плёнка поверх модели, видна только в момент попадания.
@onready var _flash_material: StandardMaterial3D = _create_flash_material()


func _ready() -> void:
	# Наземные враги обходят простые короба, а не точные модели: см. ExactShapes.
	if get_collision_mask_value(1):
		collision_mask |= 32
	if Network.is_bases:
		_paint_team()
		pilot = RobotPilot.new(self)
		add_child(pilot)
	if rigid:
		rigid.apply(_model)
	_prepare_model()
	_lighten_model()
	if Network.mode != Network.Mode.SERVER:
		_prepare_parts()
	_pace.take(_animation if _animation else _model.find_child("AnimationPlayer") as AnimationMixer)
	_last_health = health.current
	health.changed.connect(_on_health_changed)
	health.died.connect(_die)
	if not health.is_alive():
		# Подключились, когда этот робот уже взорвался.
		state = State.DEAD
		hide()
		return
	if not Network.is_host():
		return
	# Сразу сообщаем игрокам, где появился робот.
	_motion.publish(self, 0.0, 0.0, 0)
	# Стены уровня появляются в физике не сразу. Ждём несколько кадров,
	# иначе робот в первое мгновение увидит героя сквозь них.
	set_physics_process(false)
	for i in WAKE_UP_FRAMES:
		await get_tree().physics_frame
	set_physics_process(true)


## Когда герой держит врага на прицеле, тот отскакивает вбок. Насколько часто,
## зависит от сложности. Решает сервер.
func _watch_aim(delta: float) -> void:
	_dodge_wait -= delta
	var skill: float = Difficulty.get_value("dodge")
	if skill <= 0.0 or _dodge_wait > 0.0 or state not in [State.CHASE, State.ATTACK] or not is_on_floor() or is_crippled or not _can_strafe():
		return
	_dodge_wait = DODGE_CHECK
	for hero: Player in get_tree().get_nodes_in_group("player"):
		if hero.team == team or not hero.health.is_alive() or hero.is_inside:
			continue
		var offset: Vector3 = get_aim_point() - hero.get_aim_point()
		var distance: float = offset.length()
		if distance < 5.0 or distance > DODGE_RANGE or (-hero.get_view_basis().z).angle_to(offset) > atan(0.9 / distance):
			continue
		_aimed_time += DODGE_CHECK
		if _aimed_time < 0.4:
			return
		_aimed_time = 0.0
		_dodge_wait = randf_range(1.6, 3.2) / skill
		if randf() > 0.35 + skill * 0.5:
			return
		var side: Vector3 = offset.cross(Vector3.UP).normalized() * [-1.0, 1.0].pick_random()
		for way: Vector3 in [side, -side]:
			var wish: Vector3 = global_position + way * DODGE_SPEED * DODGE_TIME
			var ground: Vector3 = NavigationServer3D.map_get_closest_point(_agent.get_navigation_map(), wish)
			if ground.distance_to(wish) < 0.8:
				_dodge_way = way
				_dodge_time = DODGE_TIME
				return
		return
	_aimed_time = 0.0


func _process(delta: float) -> void:
	_show_overlay()
	_pace.advance(self, delta)


## Плёнка для вспышки видна доли секунды. Если держать её на модели всегда,
## враг рисуется дважды, поэтому надеваем её только на это время.
func _show_overlay() -> void:
	var wanted: Material = null
	if not is_cloaked and (_flash_material.albedo_color.a > 0.004 or _flash_material.next_pass):
		wanted = _flash_material
	if wanted == _overlay_now:
		return
	_overlay_now = wanted
	for mesh in _meshes:
		if is_instance_valid(mesh):
			mesh.material_overlay = wanted


## Мелкие детали не отбрасывают тень: её всё равно не разглядеть.
func _lighten_model() -> void:
	_meshes.assign($Visual/Model.find_children("*", "MeshInstance3D", true, false))
	for mesh in _meshes:
		var size: Vector3 = mesh.mesh.get_aabb().size * mesh.global_basis.get_scale().abs() if mesh.mesh else Vector3.ZERO
		if size.length() < 0.45:
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _physics_process(delta: float) -> void:
	if state == State.DEAD:
		return
	_update_chill(delta)
	_update_blind(delta)
	_update_ward(delta)
	if not Network.is_host():
		_motion.follow(self, _visual, delta)
		if elite != _motion.net_flags >> ELITE_SHIFT & 3:
			make_elite((_motion.net_flags >> ELITE_SHIFT & 3) as Elite)
		if not is_crippled and _motion.net_flags & FLAG_CRIPPLED:
			_cripple()
		_show_broken(_motion.net_flags >> BROKEN_SHIFT & 15)
		_animate(_motion.net_flags & FLAG_WARNING)
		_show_limp(delta)
		return
	if not is_flying and not is_on_floor():
		velocity += get_gravity() * delta
	if _hop_time > 0.0:
		_hop(delta)
		return
	_watch_progress(delta)
	_knock_wait -= delta
	_stagger_wait -= delta
	_cover_wait -= delta
	if _knock_time > 0.0:
		_knock_time -= delta
	elif _pull_time > 0.0:
		_get_pulled(delta)
	elif _blind_time > 0.0:
		# Ничего не видит: стоит на месте.
		state = State.CHASE
		_move(Vector3.ZERO, delta)
	elif _stagger_time > 0.0:
		_stagger_time -= delta
		_move(Vector3.ZERO, delta)
	elif is_piloted():
		_obey(delta)
	elif _dodge_time > 0.0:
		_dodge_time -= delta
		velocity.x = _dodge_way.x * DODGE_SPEED * _speed_factor
		velocity.z = _dodge_way.z * DODGE_SPEED * _speed_factor
	else:
		_watch_aim(delta)
		_think(delta)
	move_and_slide()
	var is_warning: bool = state == State.ATTACK and _attack_timer <= WARNING_TIME
	_animate(is_warning)
	_show_limp(delta)
	if Network.is_online():
		_motion.publish(self, _visual.rotation.y, 0.0, _get_flags(is_warning))


## Этот метод вызывает бластер, как и у мишени.
func take_damage(amount: int) -> void:
	if not Network.is_host():
		_request_damage.rpc_id(1, amount)
		return
	if is_warded:
		# Здоровье целое, поэтому половинки копим.
		_ward_rest += amount * WARD_FACTOR
		amount = floori(_ward_rest + 0.001)
		_ward_rest = maxf(_ward_rest - amount, 0.0)
	health.take_damage(amount)
	# Если в робота попали, он знает, что герой рядом.
	if state == State.IDLE:
		state = State.CHASE


## Всё мелкое, что товарищи должны увидеть, одним числом.
func _get_flags(is_warning: bool) -> int:
	return int(is_warning) | (FLAG_WARD if is_warded else 0) | (FLAG_CLOAK if is_cloaked else 0) | elite << ELITE_SHIFT | (FLAG_CRIPPLED if is_crippled else 0) | broken << BROKEN_SHIFT


## Во что именно попал луч: в ногу, в щит или в корпус.
func get_part(point: Vector3) -> int:
	var local: Vector3 = _visual.global_transform.affine_inverse() * point
	if absf(local.x) > body_half_width and local.y > limb_height:
		return Part.LEFT_SHIELD if local.x < 0.0 else Part.RIGHT_SHIELD
	return Part.LEGS if local.y < limb_height + 0.1 and not is_flying else Part.BODY


## Стрелок сообщает, куда попал: моб хромает, теряет щит или спотыкается.
func feel_hit(part: int, push: Vector3, amount: int) -> void:
	if Network.is_host():
		_react(part, push, amount)
	else:
		_request_hit.rpc_id(1, part, push, amount)


@rpc("any_peer", "call_remote", "reliable")
func _request_hit(part: int, push: Vector3, amount: int) -> void:
	if Network.is_host() and push.is_finite() and HitGuard.find_shooter(self, team):
		_react(part, push.limit_length(1.0), clampi(amount, 0, health.maximum))


func _react(part: int, push: Vector3, amount: int) -> void:
	if not health.is_alive():
		return
	if part == Part.BLAST:
		knock_back(global_position - push)
		return
	if part == Part.LEGS and not is_crippled:
		_legs_damage += amount
		if _legs_damage >= health.maximum * LEGS_SHARE:
			_cripple()
	elif part != Part.BODY:
		_hurt_part(part, amount)
	if is_head_deadly and amount >= health.maximum * STAGGER_SHARE and _stagger_wait <= 0.0:
		_stagger_time = 0.35
		_stagger_wait = 1.2
		_attack_timer = maxf(_attack_timer, 0.7)
	if health.current < health.maximum * 0.75:
		_wants_cover = true


## Щит отлетает, когда по нему хорошо постреляли.
func _hurt_part(part: int, amount: int) -> void:
	if not _has_shields() or part >= Part.BLAST:
		return
	_parts_damage[part] = _parts_damage.get(part, 0.0) + amount
	if _parts_damage[part] >= health.maximum * SHIELD_SHARE:
		_show_broken(broken | 1 << (part - Part.LEFT_SHIELD))


func _has_shields() -> bool:
	return true


## Подбитая нога: моб заметно медленнее и ковыляет до самого конца.
func _cripple() -> void:
	is_crippled = true
	walk_speed *= 0.55 if is_head_deadly else 0.75
	Debris.throw_plates(get_parent(), global_position + Vector3.UP * 0.4, 2, aim_height, Color(0.35, 0.36, 0.4))


## Показывает сбитые щиты: и у того, кто решает, и у остальных.
func _show_broken(bits: int) -> void:
	if bits == broken:
		return
	var fresh: int = bits & ~broken
	broken = bits
	for i in 2:
		if fresh >> i & 1:
			_drop_shield(i)


func _drop_shield(index: int) -> void:
	var shape: CollisionShape3D = $Visual/Hitbox.get_node("RightShield" if index else "LeftShield")
	shape.set_deferred("disabled", true)
	_model.find_child("EvilRoboShield-R" if index else "EvilRoboShield-L", true, false).hide()
	var way: Vector3 = _visual.global_basis.x.normalized() * (1.0 if index else -1.0)
	Debris.throw_model(get_parent(), SHIELD.instantiate(), Transform3D(_visual.global_basis.scaled(Vector3.ONE * 0.7), shape.global_position), way * 3.5 + Vector3.UP * 3.0, Vector3(0.6, 1.0, 0.2))
	$HitSound.play()


## Ковыляет: припадает на одну ногу. Летающим незачем.
func _show_limp(delta: float) -> void:
	if is_flying or Network.mode == Network.Mode.SERVER:
		return
	var sway: Transform3D = _feel.advance(self, _visual, delta)
	if not is_crippled:
		if _feel.is_moving:
			_model.transform = sway * _model_rest
		return
	var speed: float = Vector2(velocity.x, velocity.z).length()
	_limp += delta * (4.0 + speed * 2.0)
	var dip: float = maxf(sin(_limp), 0.0) * clampf(speed, 0.0, 1.0)
	_model.transform = Transform3D(Basis(Vector3.FORWARD, 0.05 + dip * 0.16), Vector3.DOWN * dip * 0.1 * aim_height) * sway * _model_rest


## В какую часть тела пришёл луч. Голову проверяем шаром: луч прошёл
## сквозь него, значит, попал.
func get_zone(from: Vector3, direction: Vector3, point: Vector3) -> Blaster.Zone:
	var head: Vector3 = _visual.global_transform * head_point
	var nearest: Vector3 = from + direction * maxf((head - from).dot(direction), 0.0)
	# Сзади голову закрывает корпус.
	if nearest.distance_to(head) < head_radius and point.distance_to(head) < head_radius * 2.5:
		return Blaster.Zone.HEAD if is_head_deadly else Blaster.Zone.WEAK_SPOT
	var local: Vector3 = _visual.global_transform.affine_inverse() * point
	if local.y < limb_height or absf(local.x) > body_half_width:
		return Blaster.Zone.LIMB
	return Blaster.Zone.BODY


## Готовит сетки для точных попаданий по куску за кадр: у великана все сразу — это рывок.
func _prepare_parts() -> void:
	for part: MeshInstance3D in get_solid_parts():
		if not is_instance_valid(part):
			return
		part.mesh.generate_triangle_mesh()
		await get_tree().process_frame
		if not is_inside_tree():
			return


## Видимые куски модели: по ним ModelRay проверяет выстрелы игрока.
func get_solid_parts() -> Array[MeshInstance3D]:
	if _solid_parts.is_empty():
		for part: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false):
			if part.mesh:
				_solid_parts.append(part)
	return _solid_parts


## Точка, в которую целятся башни.
func get_aim_point() -> Vector3:
	return global_position + Vector3.UP * aim_height


## Замораживает на время. factor: какая доля скорости останется.
func chill(factor: float, time: float) -> void:
	_speed_factor = factor
	_chill_time = time
	# Иней поверх модели.
	_flash_material.albedo_color = Color(0.45, 0.8, 1.0, 0.45)


## Чёрная дыра тянет к себе. Зовут каждый кадр, пока тянет.
func pull(point: Vector3) -> void:
	_pull_point = point
	_pull_time = 0.1


## Великаны почти не поддаются.
func _get_pulled(delta: float) -> void:
	_pull_time -= delta
	var way: Vector3 = _pull_point - global_position
	var fall: float = velocity.y
	velocity = way.limit_length(1.0) * (8.0 if is_head_deadly else 1.8)
	# Идущих тянем вдоль земли: на крыше ящика моб застрял бы.
	if not is_flying:
		velocity.y = minf(fall, 0.0)
	_visual.rotation.y += 5.0 * delta


## Отбрасывает от точки. Великанов не сдвинуть.
func knock_back(from: Vector3) -> void:
	if not is_head_deadly or _knock_wait > 0.0:
		return
	_knock_wait = 1.0
	var way: Vector3 = (global_position - from) * Vector3(1, 0, 1)
	velocity = way.normalized() * 11.0 + Vector3.UP * (0.0 if is_flying else 4.0)
	_knock_time = 0.45


## Делает моба элитным. На сервере меняет и силу, у игроков — только вид.
func make_elite(kind: Elite) -> void:
	elite = kind
	if kind == Elite.NONE:
		return
	bounty *= 2
	if kind == Elite.BURNING:
		death_blast = maxf(death_blast, ELITE_BLAST)
	if Network.is_host():
		match kind:
			Elite.FAST:
				walk_speed *= 1.5
				attack_interval *= 0.65
				health.maximum = roundi(health.maximum * 1.4)
			Elite.ARMORED:
				health.maximum *= 3
			Elite.BURNING:
				health.maximum = roundi(health.maximum * 1.8)
				damage += 1
	_rest_color = Color(ELITE_COLORS[kind], 0.14)
	_flash_material.albedo_color = _rest_color
	_visual.scale = Vector3.ONE * 1.18
	Team.add_glow_ring(self, ELITE_COLORS[kind], clampf(aim_height * 0.8, 0.8, 2.4))


## Оракул прикрывает щитом. Зовёт его каждые доли секунды, пока рядом.
func ward(time: float) -> void:
	_ward_time = time


func _update_ward(delta: float) -> void:
	_ward_time -= delta
	var now: bool = _ward_time > 0.0 if Network.is_host() else _motion.net_flags & FLAG_WARD != 0
	if now == is_warded:
		return
	is_warded = now
	_ward_rest = 0.0
	# Голубая плёнка: видно, что стрелять в него почти бесполезно.
	_rest_color = Color(0.2, 0.7, 1.0, 0.2) if now else Color(ELITE_COLORS[elite], 0.14 if elite != Elite.NONE else 0.0)
	if _chill_time <= 0.0 and _blind_time <= 0.0:
		_flash_material.albedo_color = _rest_color


## Ослепляет на время: моб не ходит и не стреляет.
func blind(time: float) -> void:
	_blind_time = time
	_flash_material.albedo_color = Color(1.0, 0.95, 0.5, 0.5)


func _update_blind(delta: float) -> void:
	if _blind_time <= 0.0:
		return
	_blind_time -= delta
	if _blind_time <= 0.0:
		_flash_material.albedo_color = _rest_color


## Показывает моба красным силуэтом сквозь стены.
func reveal(value: bool) -> void:
	_flash_material.next_pass = XRAY if value else null


func _update_chill(delta: float) -> void:
	if _chill_time <= 0.0:
		return
	_chill_time -= delta
	if _chill_time <= 0.0:
		_speed_factor = 1.0
		_flash_material.albedo_color = _rest_color


## Игрок сообщает серверу, что попал в робота.
@rpc("any_peer", "call_remote", "reliable")
func _request_damage(amount: int) -> void:
	if Network.is_host() and HitGuard.find_shooter(self, team):
		take_damage(clampi(amount, 0, health.maximum))


func _on_health_changed(current: int, _maximum: int) -> void:
	if current < _last_health:
		_flash()
		_feel.feel_hit(self, _visual, float(_last_health - current) / _maximum)
		# Обшивка отлетает на двух третях и на одной трети здоровья.
		while _plates_left > 0 and current > 0 and current <= _maximum * _plates_left / 3.0:
			_plates_left -= 1
			Debris.throw_plates(get_parent(), get_aim_point(), 3, clampf(aim_height, 0.8, 2.6), Color(0.42, 0.43, 0.47))
			if _plates_left == 0:
				MobSmoke.attach(self, 0.3 if is_flying else aim_height * 1.1, clampf(aim_height, 0.8, 2.4))
	_last_health = current


## Выбирает ближайшего живого героя.
func _choose_target() -> void:
	var best: Player = _target as Player if is_instance_valid(_target) and _target.health.is_alive() else null
	if best and (best.is_hidden or _is_off_post(best.global_position)):
		best = null
	var best_distance: float = INF
	if best:
		best_distance = global_position.distance_to(best.global_position) - SWITCH_DISTANCE
	for hero: Player in get_tree().get_nodes_in_group("player"):
		var distance: float = global_position.distance_to(hero.global_position)
		if hero.team != team and hero.health.is_alive() and not hero.is_hidden and distance < best_distance and not _is_off_post(hero.global_position):
			best = hero
			best_distance = distance
	var rival: Robot = _find_rival()
	if rival and global_position.distance_to(rival.global_position) < best_distance:
		_target = rival
		return
	# Далёкий герой не отвлекает от базы.
	if goal and (best == null or best_distance > hunt_range):
		_target = _find_structure()
		return
	_target = best


## Ближайший чужой боец. Ищем не каждый кадр: это дорого, когда бойцов много.
func _find_rival() -> Robot:
	if not Network.is_bases:
		return null
	var frame: int = Engine.get_physics_frames()
	if frame < _next_search:
		return _rival if is_instance_valid(_rival) and _rival.health.is_alive() else null
	_next_search = frame + SEARCH_FRAMES
	_rival = null
	var best_distance: float = maxf(AGGRO_RANGE, attack_range)
	if has_post():
		best_distance = maxf(best_distance, POST_SIGHT)
	for other: Robot in get_tree().get_nodes_in_group("enemies"):
		if other.team == team or not other.health.is_alive() or not _can_reach(other) or _is_off_post(other.global_position):
			continue
		var distance: float = global_position.distance_to(other.global_position)
		if distance < best_distance:
			_rival = other
			best_distance = distance
	return _rival


## Паук не достаёт до летающих, см. Monster.
func _can_reach(_other: Robot) -> bool:
	return true


## Башня рядом мешает пройти, её ломаем первой. Иначе идём к базе.
func _find_structure() -> Structure:
	var best: Structure = goal if goal.health.is_alive() else null
	var best_distance: float = AGGRO_RANGE
	for turret: Turret in get_tree().get_nodes_in_group("turrets"):
		if turret.is_mounted:
			continue
		var distance: float = global_position.distance_to(turret.get_foot())
		if turret.team != team and turret.health.is_alive() and distance < best_distance and not _is_off_post(turret.get_foot()):
			best = turret
			best_distance = distance
	return best


## Встать и держать место. INF отменяет приказ.
func take_post(point: Vector3) -> void:
	if has_post() != point.is_finite() or (point.is_finite() and point.distance_to(post) > POST_REACH):
		_repath_timer = 0.0
	post = point
	if has_post():
		# Боец уйдёт со своего пути, а потом пойдёт к цели напрямик.
		route.clear()


func has_post() -> bool:
	return post.is_finite()


## Враг слишком далеко от места, которое велено держать.
func _is_off_post(point: Vector3) -> bool:
	return has_post() and ((point - post) * Vector3(1, 0, 1)).length() > POST_LEASH


## Уже стоит, где велено, и драться не с кем.
func _is_on_post() -> bool:
	return has_post() and _target == goal and ((post - global_position) * Vector3(1, 0, 1)).length() < POST_REACH


## Внутри сидит игрок.
func is_piloted() -> bool:
	return pilot != null and pilot.is_active()


## Делает то, что велит пилот: идёт, куда скажут, и смотрит на его прицел.
func _obey(delta: float) -> void:
	state = State.CHASE
	var yaw: float = _visual.rotation.y
	_move(pilot.way * RobotPilot.SPEED, delta)
	_visual.rotation.y = yaw
	_turn_to(pilot.aim - global_position, delta)
	_attack_timer -= delta * _speed_factor
	if pilot.fires and _attack_timer <= 0.0:
		_attack_timer = attack_interval * RobotPilot.FIRE_SPEED
		_shoot()


## Решает, что делать прямо сейчас.
func _think(delta: float) -> void:
	_choose_target()
	if _target == null:
		state = State.IDLE
		_move(Vector3.ZERO, delta)
		return

	if state != State.COVER and _wants_cover and _cover_wait <= 0.0:
		_go_to_cover()
	var distance: float = _get_distance_to_target()
	var sees_player: bool = _can_see_player()
	match state:
		State.COVER:
			_hide_in_cover(delta)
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
			_move(_get_strafe(delta), delta)
			_turn_to(_target.global_position - global_position, delta)
			_attack_timer -= delta * _speed_factor
			# Запас в 2 метра, чтобы робот не метался на границе.
			if not sees_player or distance > attack_range + 2.0:
				state = State.CHASE
			elif _attack_timer <= 0.0:
				_shoot()
				_attack_timer = attack_interval * randf_range(0.8, 1.2)


## Раненый робот ищет, что стоит между ним и героем.
func _go_to_cover() -> void:
	_wants_cover = false
	var threat: Player = _find_threat()
	if goal == null or threat == null or not _can_strafe():
		return
	_cover_wait = randf_range(5.0, 8.0)
	var map: RID = _agent.get_navigation_map()
	var best_distance: float = COVER_RANGE
	for cover: Node3D in get_tree().get_nodes_in_group("covers"):
		if cover.global_position.distance_to(global_position) > COVER_RANGE + 2.0:
			continue
		var away: Vector3 = (cover.global_position - threat.global_position) * Vector3(1, 0, 1)
		if away.length() < 4.0:
			continue
		var wish: Vector3 = cover.global_position + away.normalized() * 1.7
		var point: Vector3 = NavigationServer3D.map_get_closest_point(map, wish)
		var distance: float = point.distance_to(global_position)
		if distance >= best_distance or point.distance_to(wish) > 1.2:
			continue
		# Настоящее ли это укрытие: видно ли оттуда героя на высоте пояса.
		var query := PhysicsRayQueryParameters3D.create(threat.get_aim_point(), point + Vector3.UP * 0.6, 1)
		if get_world_3d().direct_space_state.intersect_ray(query):
			best_distance = distance
			_cover_point = point
	if best_distance < COVER_RANGE:
		state = State.COVER
		_cover_time = COVER_TIME + best_distance / walk_speed
		# К укрытию подходим вплотную, а к героям — нет.
		_agent.target_desired_distance = 0.4
		_repath_timer = 0.0


## От кого прятаться: ближайший чужой герой, даже если робот шёл к базе.
func _find_threat() -> Player:
	var best: Player = null
	var best_distance: float = THREAT_RANGE
	for hero: Player in get_tree().get_nodes_in_group("player"):
		var distance: float = hero.global_position.distance_to(global_position)
		if hero.team != team and hero.health.is_alive() and not hero.is_hidden and distance < best_distance:
			best = hero
			best_distance = distance
	return best


## Бежит к укрытию, пережидает и снова идёт в бой.
func _hide_in_cover(delta: float) -> void:
	_cover_time -= delta
	if _cover_time <= 0.0:
		state = State.CHASE
		_agent.target_desired_distance = 1.5
	elif global_position.distance_to(_cover_point) > 0.8:
		_move(_direction_along_path(delta), delta)
	else:
		_move(Vector3.ZERO, delta)
		_turn_to(_target.global_position - global_position, delta)


## В обороне робот не стоит столбом: перестреливаясь с героем, ходит боком.
func _get_strafe(delta: float) -> Vector3:
	if goal == null or not _target is Player or not _can_strafe():
		return Vector3.ZERO
	_strafe_time -= delta
	if _strafe_time <= 0.0 or is_on_wall():
		_strafe_time = randf_range(0.7, 1.8)
		_strafe_side = -_strafe_side
	var side: Vector3 = (_target.global_position - global_position).cross(Vector3.UP)
	side.y = 0.0
	return side.normalized() * _strafe_side * STRAFE_SPEED


func _can_strafe() -> bool:
	return true


## Куда стрелять. Умные мобы целятся туда, где герой окажется.
func _predict_aim() -> Vector3:
	if is_piloted():
		return pilot.aim
	var point: Vector3 = _target.get_aim_point()
	if goal and _target is Player and Difficulty.get_value("smart"):
		var time: float = _muzzle.global_position.distance_to(point) / RobotBolt.SPEED
		point += _target.velocity * Vector3(1, 0, 1) * time * randf_range(0.5, 1.0)
	return point


## У базы и башен считаем до края, а не до центра.
func _get_distance_to_target() -> float:
	var offset: Vector3 = _target.global_position - global_position
	if is_flying or _target is Structure:
		offset.y = 0.0
	if _target is Robot:
		return offset.length() - 0.5
	return offset.length() - (_target.radius if _target is Structure else 0.0)


## Пускает невидимый луч от глаз к герою: не мешает ли стена?
func _can_see_player() -> bool:
	var eyes: Vector3 = global_position + Vector3.UP * EYE_HEIGHT
	if _target is Robot:
		# Своих и чужих бойцов на пути не считаем, мешают только стены.
		var wall: Dictionary = Team.cast_ray(get_world_3d(), eyes, _target.get_aim_point(), 1, [], team)
		return wall.is_empty()
	var query := PhysicsRayQueryParameters3D.create(eyes, _target.get_aim_point(), SIGHT_LAYERS)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	# Герой заслонил базу — значит, стрелять всё равно есть в кого.
	return not hit.is_empty() and (hit.collider is Player or hit.collider == _target)


## Спрашивает у навигации, куда сделать следующий шаг.
func _direction_along_path(delta: float) -> Vector3:
	if _is_on_post():
		return Vector3.ZERO
	# Сразу после запуска карта проходов ещё не готова.
	if NavigationServer3D.map_get_iteration_id(_agent.get_navigation_map()) == 0:
		return Vector3.ZERO
	_repath_timer -= delta
	if goal and (not is_same(_path_target, _target) or _has_reached_route()):
		_repath_timer = 0.0
	if _repath_timer <= 0.0 and _may_search():
		_repath_timer = _get_repath_time()
		_path_target = _target
		_agent.target_position = _get_destination()
	if _agent.is_navigation_finished():
		# Дорога кончилась раньше цели: следующую ищем скоро.
		_repath_timer = minf(_repath_timer, REPATH_INTERVAL)
		return Vector3.ZERO
	var direction: Vector3 = _agent.get_next_path_position() - global_position
	direction.y = 0.0
	return direction.normalized()


## Куда идти: сначала точки пути, потом сама цель.
func _may_search() -> bool:
	var frame: int = Engine.get_physics_frames()
	if frame != _path_frame:
		_path_frame = frame
		_path_count = 0
	_path_count += 1
	return _path_count <= PATHS_PER_STEP


## Чем дальше герой, тем реже нужна новая дорога к нему.
func _get_repath_time() -> float:
	if goal == null:
		return REPATH_INTERVAL
	if _target is Structure and state != State.COVER:
		return STILL_REPATH * randf_range(0.8, 1.2)
	return clampf(global_position.distance_to(_target.global_position) * 0.02, REPATH_INTERVAL, 1.0)


func _has_reached_route() -> bool:
	return _target == goal and not route.is_empty() and ((route[0] - global_position) * Vector3(1, 0, 1)).length() < ROUTE_REACH


func _get_destination() -> Vector3:
	if state == State.COVER:
		return _cover_point
	if has_post() and _target == goal:
		return post
	if _target != goal or route.is_empty():
		return _target.global_position
	var flat: Vector3 = (route[0] - global_position) * Vector3(1, 0, 1)
	# Точку, оставшуюся за спиной, тоже считаем пройденной.
	if flat.length() < ROUTE_REACH or global_position.distance_to(goal.global_position) < route[0].distance_to(goal.global_position):
		route.pop_front()
	return route[0] if route else _target.global_position


## Карта большая: вдали от базы, пока рядом никого, моб торопится.
func _get_hurry() -> float:
	if goal == null or Network.is_bases or _target != goal:
		return 1.0
	var away: Vector3 = (goal.global_position - global_position) * Vector3(1, 0, 1)
	var distance: float = away.length()
	return lerpf(1.0, HURRY, smoothstep(HURRY_FROM, HURRY_FROM + 8.0, distance)) + (RUSH - HURRY) * smoothstep(RUSH_FROM, RUSH_FROM + 12.0, distance)


## Когда двое идут навстречу в узком месте, они запирают друг друга, и волна
## не кончается. Кто долго топчется, на секунду проходит сквозь своих.
func _escape_jam(is_walking: bool, delta: float) -> void:
	if _free_time > 0.0:
		_free_time -= delta
		if _free_time <= 0.0:
			set_collision_mask_value(2, true)
		return
	if not is_walking or global_position.distance_to(_jam_point) > 0.8:
		_jam_point = global_position
		_jam_time = 0.0
		return
	_jam_time += delta
	if _jam_time > JAM_TIME:
		_jam_time = 0.0
		_free_time = 1.3
		# Бывает, что два пути обхода одинаковы и робот мечется между ними.
		_repath_timer = 4.0
		set_collision_mask_value(2, false)


## Рывок, взрыв или давка могли забросить моба на крышу, в закуток или вдавить
## в стену. Старый путь оттуда не ведёт, и волна ждала бы его вечно.
func _watch_progress(delta: float) -> void:
	if goal == null or is_flying or is_piloted():
		return
	if state != State.CHASE or _is_waiting() or _speed_factor < 0.2 or _blind_time > 0.0 or _pull_time > 0.0:
		_lost_time = 0.0
		return
	if global_position.distance_to(_lost_point) > 1.8:
		_lost_point = global_position
		_lost_time = 0.0
		return
	_lost_time += delta
	if _lost_time > LOST_TIME:
		_lost_time = 0.0
		_leap_to_road()


## Стоит на месте нарочно, а не потому, что застрял.
func _is_waiting() -> bool:
	return _is_on_post()


func _leap_to_road() -> void:
	var map: RID = _agent.get_navigation_map()
	var land: Vector3 = _find_land(map)
	if not land.is_finite():
		return
	# Дорога от базы кончается в ближайшей к мобу точке, куда можно дойти.
	var road: PackedVector3Array = NavigationServer3D.map_get_path(map, land, global_position, true)
	if road.is_empty():
		return
	var place: Vector3 = road[-1]
	var offset: Vector3 = place - global_position
	if Vector2(offset.x, offset.z).length() < 1.2 and absf(offset.y) < 0.8:
		# Стоит на дороге, но упёрся: перелетает на несколько метров вперёд.
		var rest: float = 4.0
		for i in range(road.size() - 1, 0, -1):
			var step: float = road[i].distance_to(road[i - 1])
			place = road[i].move_toward(road[i - 1], rest)
			rest -= step
			if rest <= 0.0:
				break
	_hop_from = global_position
	_hop_to = place
	_hop_time = HOP_TIME
	_repath_timer = 0.0


## Точка у цели, до которой точно можно дойти: на земле, а не на крыше.
func _find_land(map: RID) -> Vector3:
	var reach: float = goal.radius + 4.0
	for i in 12:
		var wish: Vector3 = goal.global_position + Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 12.0) * (reach + i % 3 * 2.0)
		var point: Vector3 = NavigationServer3D.map_get_closest_point(map, wish)
		if absf(point.y - goal.global_position.y) < 0.6 and Vector2(point.x - wish.x, point.z - wish.z).length() < 0.5:
			return point
	return Vector3.INF


func _hop(delta: float) -> void:
	_hop_time -= delta
	var part: float = clampf(1.0 - _hop_time / HOP_TIME, 0.0, 1.0)
	var height: float = maxf(_hop_to.y - _hop_from.y, 0.0) + 1.8
	velocity = Vector3.ZERO
	global_position = _hop_from.lerp(_hop_to, part) + Vector3.UP * 4.0 * part * (1.0 - part) * height
	_turn_to(_hop_to - _hop_from, delta)
	_animate(false)
	if Network.is_online():
		_motion.publish(self, _visual.rotation.y, 0.0, _get_flags(false))


func _move(direction: Vector3, delta: float) -> void:
	if goal:
		_escape_jam(not direction.is_zero_approx(), delta)
	var horizontal := Vector3(velocity.x, 0.0, velocity.z)
	horizontal = horizontal.move_toward(direction * walk_speed * _speed_factor * _get_hurry(), acceleration * delta)
	velocity.x = horizontal.x
	velocity.z = horizontal.z
	if not direction.is_zero_approx():
		_turn_to(direction, delta)


func _turn_to(direction: Vector3, delta: float) -> void:
	var target_angle: float = atan2(-direction.x, -direction.z)
	_visual.rotation.y = lerp_angle(_visual.rotation.y, target_angle, 1.0 - exp(-turn_speed * delta))


func _shoot() -> void:
	if not is_piloted():
		_choose_target()
		if _target == null:
			return
	var body_point := Vector3(global_position.x, _muzzle.global_position.y, global_position.z)
	_launch_bolt.rpc(body_point, _muzzle.global_position, _predict_aim(), damage)
	# Умный робот стреляет дважды подряд.
	if goal and (is_piloted() or Difficulty.get_value("smart")):
		await get_tree().create_timer(0.22, false).timeout
		if is_piloted() or (state == State.ATTACK and is_instance_valid(_target)):
			body_point = Vector3(global_position.x, _muzzle.global_position.y, global_position.z)
			_launch_bolt.rpc(body_point, _muzzle.global_position, _predict_aim(), damage)


## Выпускает заряд. Сервер вызывает это сразу у всех игроков.
@rpc("authority", "call_local", "reliable")
func _launch_bolt(body_point: Vector3, from: Vector3, target: Vector3, power: int) -> void:
	var bolt: RobotBolt = make_bolt()
	# Заряд живёт отдельно от робота: робот может погибнуть раньше.
	get_parent().add_child(bolt)
	bolt.shooter_title = get_title()
	_feel.kick(0.1)
	bolt.launch(body_point, from, target, power, get_rid(), team)
	$ShotSound.play()
	if _animation:
		_animation.set("parameters/Shoot/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)


func _animate(is_warning: bool) -> void:
	# Чем быстрее идёт робот, тем заметнее и быстрее шаг.
	var walk: float = clampf(Vector2(velocity.x, velocity.z).length() / walk_speed, 0.0, 1.0)
	_animation.set("parameters/Move/blend_amount", walk)
	_animation.set("parameters/WalkSpeed/scale", WALK_ANIMATION_SPEED * walk)

	# Гул шагов повторяется, пока робот идёт. Начинаем со случайного места,
	# чтобы несколько роботов не гудели в один голос.
	if walk < 0.2:
		_walk_sound.stop()
	elif not _walk_sound.playing:
		_walk_sound.play(randf() * _walk_sound.stream.get_length())

	_material.emission_energy_multiplier = EYE_WARNING_GLOW if is_warning else EYE_GLOW
	if is_warning and not _charge.visible:
		_charge_sound.play()
	_charge.visible = is_warning
	if is_warning:
		_charge_time += get_physics_process_delta_time()
		_charge.scale = Vector3.ONE * clampf(_charge_time / WARNING_TIME, 0.1, 1.0)
	else:
		_charge_time = 0.0


## Робот белеет на мгновение и вздрагивает.
func _flash() -> void:
	$HitSound.play()
	if _chill_time > 0.0 or _blind_time > 0.0:
		return
	if _flash_tween:
		_flash_tween.kill()
	_flash_material.albedo_color = Color(1.0, 0.75, 0.6, maxf(0.3, _rest_color.a + 0.2))
	_flash_tween = create_tween()
	_flash_tween.tween_property(_flash_material, "albedo_color", _rest_color, 0.2)
	if _animation == null:
		return
	# Не начинаем заново, пока он ещё вздрагивает, иначе он застынет.
	if not _animation.get("parameters/Hit/active"):
		_animation.set("parameters/Hit/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)


func _die() -> void:
	state = State.DEAD
	get_tree().call_group("menders", "remember", self)
	# Сквозь погибшего робота можно ходить и стрелять.
	$CollisionShape3D.set_deferred("disabled", true)
	$Visual/Hitbox.queue_free()
	_walk_sound.stop()
	_charge_sound.stop()
	_show_death()
	if death_blast > 0.0:
		_blow_up()

	# В сетевой игре робота у всех убирает сервер.
	if not Network.is_host():
		return
	var tween: Tween = create_tween()
	tween.tween_interval(1.5)
	tween.tween_callback(queue_free)


## Взрыв после смерти: ранит всех вокруг, и героев, и башни, и других мобов.
func _blow_up() -> void:
	if Network.mode != Network.Mode.SERVER:
		Blast.burst(get_parent(), global_position, death_blast / 4.0)
	if not Network.is_host():
		return
	var power: int = maxi(damage, 3)
	Team.hurt_by_mob(get_tree(), global_position, death_blast, team, power, get_title())
	# Соседей ранит чуть позже: взрывы идут цепочкой, а не разом.
	await get_tree().create_timer(0.12, false).timeout
	for other: Robot in get_tree().get_nodes_in_group("enemies"):
		if other != self and other.health.is_alive() and other.global_position.distance_to(global_position) < death_blast:
			other.take_damage(power * 2)


## Взрыв и обломки.
func _show_death() -> void:
	await _fly_away()
	_visual.hide()
	_animation.active = false
	var wreck: RobotWreck = WRECK.instantiate()
	wreck.transform = Transform3D(Basis(Vector3.UP, _visual.rotation.y).scaled(_visual.scale), _visual.global_position)
	# Обломки живут отдельно: сам робот сразу исчезает.
	get_parent().add_child(wreck)
	wreck.reset_physics_interpolation()


## Сбитый взрывом сначала летит кувырком и только потом разваливается.
func _fly_away() -> void:
	var push: Vector3 = velocity * Vector3(1, 0, 1)
	if is_flying or not is_head_deadly or push.length() < 6.5 or Network.mode == Network.Mode.SERVER:
		return
	var time: float = 0.42
	var end: Vector3 = _visual.position + push * time
	var tween: Tween = create_tween().set_parallel()
	tween.tween_property(_visual, "position:x", end.x, time)
	tween.tween_property(_visual, "position:z", end.z, time)
	tween.tween_property(_visual, "position:y", 1.3, time * 0.5).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tween.tween_property(_visual, "position:y", 0.2, time * 0.5).set_delay(time * 0.5).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tween.tween_property(_visual, "rotation:x", _visual.rotation.x + 4.0, time)
	await tween.finished


## Цвет команды: оттенок брони и кольцо под ногами.
func _paint_team() -> void:
	if team == Team.RED:
		_material.albedo_color = Color.WHITE.lerp(Team.COLORS[team], 0.55)
	else:
		# Своя краска робота красная, и любой оттенок поверх неё выглядел бы врагом.
		_material.albedo_texture = load("res://assets/models/robot/textures/robot_albedo_plain.jpg")
		_material.albedo_color = Color.WHITE.lerp(Team.COLORS[team], 0.8)
	Team.add_ring(self, team, 0.8)


## Надевает на модель собственный материал и плёнку для вспышки.
func _prepare_model() -> void:
	for mesh: MeshInstance3D in $Visual/Model.find_children("*", "MeshInstance3D", true, false):
		for i in mesh.mesh.get_surface_count():
			if mesh.mesh.surface_get_material(i) == MATERIAL:
				mesh.set_surface_override_material(i, _material)


func _create_flash_material() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = Color(1.0, 0.75, 0.6, 0.0)
	return material


## Как враг называется на экране смерти. Имя берём из файла сцены.
func get_title() -> String:
	return ELITE_NAMES[elite] + DefenseWaves.NAMES.get(scene_file_path.get_file().get_basename(), "Робот").capitalize()


static func make_bolt() -> RobotBolt:
	if _bolt_scene == null:
		_bolt_scene = load("res://scenes/enemies/robot_bolt.tscn")
	return _bolt_scene.instantiate()
