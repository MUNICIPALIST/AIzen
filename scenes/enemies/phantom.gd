class_name Phantom
extends Monster
## Фантом: почти невидим, башни замечают его только вблизи. Исчезает и появляется
## у героя за спиной, замахивается и рубит. Замах слышно и видно: обернись,
## отпрыгни или перекатись. Любое попадание срывает с него маскировку.

const CLOAK: ShaderMaterial = preload("res://scenes/enemies/cloak.tres")
const VANISH_TIME: float = 0.45
## Через сколько после начала замаха клинки достают до героя.
const STRIKE_TIME: float = 0.55
const SLASH_TIME: float = 1.15
const REACH: float = 3.0
const BLINK_WAIT: float = 6.0

@export var blink_range: float = 22.0

var _blink_wait: float = randf_range(1.0, 3.0)
var _vanish_time: float = 0.0
var _slash_time: float = 0.0
## Сколько ещё не может спрятаться: ранен или только что ударил.
var _shown_time: float = 0.0
var _strike_time: float = 0.0
var _power: int = 0


func _physics_process(delta: float) -> void:
	super(delta)
	if state == State.DEAD:
		return
	if Network.is_host():
		_shown_time -= delta
		_show_cloak(_shown_time <= 0.0 and state == State.CHASE or _vanish_time > 0.0)
	else:
		_show_cloak(_motion.net_flags & FLAG_CLOAK != 0)
	if _strike_time > 0.0:
		_strike_time -= delta
		if _strike_time <= 0.0:
			_cut_hero()


func _show_cloak(value: bool) -> void:
	if value == is_cloaked:
		return
	is_cloaked = value
	for mesh: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false):
		mesh.material_override = CLOAK if value else null
		mesh.material_overlay = null if value else _flash_material
	if value:
		for child: Node in get_children():
			if child is HealthBar:
				child.hide()


func _on_health_changed(current: int, maximum: int) -> void:
	_shown_time = 2.5
	super(current, maximum)


func _think(delta: float) -> void:
	_blink_wait -= delta
	if _slash_time > 0.0:
		_slash_time -= delta
		# Замахнулся и делает выпад вперёд. Развернуться уже не успевает.
		var is_lunging: bool = _slash_time < SLASH_TIME - 0.35 and _slash_time > SLASH_TIME - 0.7
		_move(-_visual.global_basis.z.normalized() * 0.9 if is_lunging else Vector3.ZERO, delta)
		if is_instance_valid(_target) and _slash_time > SLASH_TIME - 0.35:
			_turn_to(_target.global_position - global_position, delta)
		return
	if _vanish_time > 0.0:
		_vanish_time -= delta
		_move(Vector3.ZERO, delta)
		if _vanish_time <= 0.0:
			_appear()
		return
	super(delta)
	if _blink_wait <= 0.0 and _target is Player and state == State.CHASE and is_on_floor():
		var distance: float = _get_distance_to_target()
		if distance > 5.0 and distance < blink_range and _can_see_player():
			_blink_wait = BLINK_WAIT / Difficulty.get_value("rate") * randf_range(0.8, 1.2)
			_vanish_time = VANISH_TIME
			_show_puff.rpc(global_position)


## Встаёт у героя за спиной. Там стена — пробует сбоку.
func _appear() -> void:
	if not is_instance_valid(_target) or not _target is Player or not _target.health.is_alive():
		return
	var back: Vector3 = _target.get_node("Visual").global_basis.z.normalized()
	var map: RID = _agent.get_navigation_map()
	for angle: float in [0.0, 0.9, -0.9, 1.7, -1.7]:
		var wish: Vector3 = _target.global_position + back.rotated(Vector3.UP, angle) * 2.5
		var point: Vector3 = NavigationServer3D.map_get_closest_point(map, wish)
		if point.distance_to(wish) > 0.9:
			continue
		var query := PhysicsRayQueryParameters3D.create(point + Vector3.UP, _target.get_aim_point(), 1)
		if get_world_3d().direct_space_state.intersect_ray(query):
			continue
		global_position = point + Vector3.UP * 0.05
		velocity = Vector3.ZERO
		reset_physics_interpolation()
		_turn_to(_target.global_position - global_position, 1.0)
		_show_puff.rpc(global_position)
		_start_slash()
		return


func _shoot() -> void:
	if _target is Player:
		_start_slash()
	else:
		super()


func _start_slash() -> void:
	_slash_time = SLASH_TIME
	_shown_time = SLASH_TIME + 1.6
	_attack_timer = attack_interval
	_slash.rpc(damage)


@rpc("authority", "call_local", "reliable")
func _slash(power: int) -> void:
	if state == State.DEAD:
		return
	_power = power
	_strike_time = STRIKE_TIME
	_play_once("Attack")
	_charge_sound.play()


func _cut_hero() -> void:
	$ShotSound.play()
	var hero: Player = Player.find_local(get_tree())
	if hero == null or hero.team == team or not hero.health.is_alive():
		return
	var offset: Vector3 = hero.global_position - global_position
	var flat: Vector3 = offset * Vector3(1, 0, 1)
	if flat.length() > REACH or absf(offset.y) > 1.6:
		return
	if flat.length() > 0.8 and -_visual.global_basis.z.normalized().dot(flat.normalized()) < 0.2:
		return
	hero.feel_threat(global_position)
	hero.take_damage(_power, Player.Source.MELEE, get_title())


@rpc("authority", "call_local", "reliable")
func _show_puff(point: Vector3) -> void:
	if Network.mode == Network.Mode.SERVER:
		return
	var puff := MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = 0.9
	ball.height = 2.2
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.albedo_color = Color(0.55, 0.2, 1.0, 0.6)
	ball.material = material
	puff.mesh = ball
	puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	get_parent().add_child(puff)
	puff.global_position = point + Vector3.UP * 1.1
	puff.reset_physics_interpolation()
	var tween: Tween = puff.create_tween().set_parallel()
	tween.tween_property(puff, "scale", Vector3(0.1, 1.9, 0.1), 0.35)
	tween.tween_property(material, "albedo_color:a", 0.0, 0.35)
	tween.chain().tween_callback(puff.queue_free)
	var sound := AudioStreamPlayer3D.new()
	sound.stream = preload("res://assets/audio/ability_teleport.wav")
	sound.bus = &"SFX"
	sound.pitch_scale = 0.7
	sound.unit_size = 8.0
	get_parent().add_child(sound)
	sound.global_position = point
	sound.play()
	sound.finished.connect(sound.queue_free)


func _show_death() -> void:
	_show_cloak(false)
	super()
