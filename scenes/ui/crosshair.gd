class_name Crosshair
extends Control
## Прицел в центре экрана. Чёрточки расходятся ровно настолько, насколько
## сейчас разлетаются выстрелы. Если на пушке стоит прицел с кратностью,
## чёрточек нет: метку ×1–×3 рисует стекло на самой пушке (sight_glass.gdshader),
## а вид в окуляр ×4–×8 — узел Scope.

@export var color: Color = Color(1.0, 1.0, 1.0, 0.9)
@export var gap: float = 5.0
@export var line_length: float = 8.0
@export var thickness: float = 2.0

const HIT_TIME: float = 0.22
const THREAT_TIME: float = 1.3

var _hit_left: float = 0.0
var _hit_color: Color = Color.WHITE
var _hit_size: float = 1.0
var _is_kill: bool = false
var _hero: Player
var _spread: float = 0.0
var _shift: Vector2 = Vector2.ZERO
## Откуда прилетело и сколько секунд это ещё показывать.
var _threats: Array[Array] = []
## Полоска топлива видна, пока джетпак не полон.
var _fuel_alpha: float = 0.0
## Под прицелом враг: чёрточки краснеют. Проверяем десять раз в секунду.
var _is_on_foe: bool = false
var _foe_glow: float = 0.0
var _foe_wait: float = 0.0

@onready var _scope: ColorRect = $Scope


func watch(hero: Player) -> void:
	_hero = hero


## Крестик поверх прицела: белый — попал, красный — в голову. С кольцом — уничтожил.
func show_hit(is_kill: bool, is_head: bool = false) -> void:
	# Отметку «уничтожил» обычное попадание не перебивает.
	if _hit_left > 0.0 and _is_kill and not is_kill:
		return
	_is_kill = is_kill
	_hit_left = HIT_TIME * (1.6 if is_kill else 1.0)
	_hit_color = Blaster.HEAD_COLOR if is_head else Color.WHITE
	_hit_size = 1.5 if is_head else 1.0


func show_threat(from: Vector3) -> void:
	_threats.append([from, THREAT_TIME])
	if _threats.size() > 5:
		_threats.pop_front()


func _process(delta: float) -> void:
	for threat: Array in _threats:
		threat[1] -= delta
	_threats = _threats.filter(func(threat: Array) -> bool: return threat[1] > 0.0)
	_hit_left = maxf(_hit_left - delta, 0.0)
	_foe_glow = move_toward(_foe_glow, float(_is_on_foe), delta * 9.0)
	if is_instance_valid(_hero):
		# Градусы разброса переводим в точки экрана: чем уже обзор, тем их больше.
		var half: float = tan(deg_to_rad(_hero.get_camera_fov() * 0.5))
		var target: float = tan(deg_to_rad(_hero.gun.get_spread())) / half * size.y * 0.5
		_spread = lerpf(_spread, target, 1.0 - exp(-25.0 * delta))
		_update_scope(delta)
		_foe_wait -= delta
		if _foe_wait <= 0.0:
			_foe_wait = 0.1
			_is_on_foe = _hero.vehicle == null and _hero.is_foe_ahead()
	queue_redraw()


func _update_scope(delta: float) -> void:
	var is_open: bool = _hero.is_looking_through_scope() and _hero.health.is_alive()
	_scope.visible = is_open
	if not is_open:
		_shift = Vector2(0.0, 0.25)
		return
	# Тень окуляра: приходит на место за мгновение и вздрагивает от выстрела.
	_shift = _shift.lerp(Vector2(0.0, _hero.gun.punch * 0.09), 1.0 - exp(-14.0 * delta))
	var look: ShaderMaterial = _scope.material
	look.set_shader_parameter("aspect", size.x / size.y)
	look.set_shader_parameter("pixel", 1.0 / size.y)
	look.set_shader_parameter("power", smoothstep(0.75, 0.9, _hero.gun.aim))
	var zoom: float = _hero.get_weapon().zoom
	look.set_shader_parameter("kind", 0 if zoom < 5.0 else (1 if zoom < 7.0 else 2))
	look.set_shader_parameter("shift", _shift)


func _draw() -> void:
	if is_instance_valid(_hero) and not _hero.health.is_alive():
		return
	var center: Vector2 = size / 2.0
	var zoom: float = _hero.get_weapon().zoom if is_instance_valid(_hero) else 0.0
	var aim: float = _hero.gun.aim if is_instance_valid(_hero) else 0.0
	if zoom <= 0.0 or aim < 0.5:
		_draw_cross(center)
	if is_instance_valid(_hero):
		_draw_reload(center)
		_draw_low(center)
		_draw_fuel(center)
		_draw_distance(center)
	for threat: Array in _threats:
		_draw_threat(center, threat[0], threat[1] / THREAT_TIME)
	if _hit_left > 0.0:
		_draw_hit(center)


func _draw_cross(center: Vector2) -> void:
	if is_instance_valid(_hero) and _hero.is_gun_down:
		# Стена вплотную: вместо прицела перечёркнутый круг.
		var grey := Color(1.0, 1.0, 1.0, 0.45)
		QuickDraw.arc(self, center, 9.0, 0.0, TAU, 24, grey, 2.0)
		draw_line(center - Vector2(6.3, 6.3), center + Vector2(6.3, 6.3), grey, 2.0)
		return
	var tint: Color = color.lerp(Color(1.0, 0.3, 0.2), _foe_glow)
	QuickDraw.dot(self, center, thickness, tint)
	for direction: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		var start: Vector2 = center + direction * (gap + _spread)
		var end: Vector2 = start + direction * line_length
		# Тёмная обводка, чтобы прицел был виден и на светлом фоне.
		draw_line(start - direction, end + direction, Color(0.0, 0.0, 0.0, 0.6), thickness + 2.0)
		draw_line(start, end, tint, thickness)


func _draw_reload(center: Vector2) -> void:
	if _hero.gun.is_reloading():
		QuickDraw.arc(self, center, 30.0, 0.0, TAU, 48, Color(0.0, 0.0, 0.0, 0.45), 5.0)
		QuickDraw.arc(self, center, 30.0, -PI / 2.0, -PI / 2.0 + TAU * _hero.gun.get_reload_part(), 48, color, 3.0)
	elif _hero.gun.has_sway() and _hero.gun.breath < 1.0:
		var bar := Rect2(center + Vector2(-60.0, 130.0), Vector2(120.0, 4.0))
		draw_rect(bar, Color(0.0, 0.0, 0.0, 0.5))
		bar.size.x *= _hero.gun.breath
		draw_rect(bar, Color(0.6, 0.85, 1.0, 0.9))


## Магазин почти пуст: остаток виден прямо у прицела, глаза отводить не надо.
func _draw_low(center: Vector2) -> void:
	if not _hero.gun.is_low() or _hero.gun.is_reloading() or _hero.vehicle:
		return
	var left: int = _hero.gun.get_ammo()
	var place: Vector2 = center + Vector2(26.0, 34.0)
	var font: Font = ThemeDB.fallback_font
	var tint := Color(1.0, 0.75, 0.3) if left > 2 else Color(1.0, 0.35, 0.25)
	draw_string_outline(font, place, str(left), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, 5, Color(0.0, 0.0, 0.0, 0.7))
	draw_string(font, place, str(left), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, tint)


## Топливо джетпака: дуга справа от прицела.
func _draw_fuel(center: Vector2) -> void:
	var share: float = _hero.jet.get_fuel_share()
	_fuel_alpha = move_toward(_fuel_alpha, 1.0 if _hero.jet.level > 0 and share < 0.99 else 0.0, 0.08)
	if _fuel_alpha <= 0.0:
		return
	QuickDraw.arc(self, center, 46.0, -0.7, 0.7, 24, Color(0.0, 0.0, 0.0, 0.45 * _fuel_alpha), 6.0)
	if share > 0.01:
		QuickDraw.arc(self, center, 46.0, 0.7 - 1.4 * share, 0.7, 24, Color(1.0, 0.4, 0.2, _fuel_alpha) if share < 0.25 else Color(0.45, 0.8, 1.0, _fuel_alpha), 3.5)


## Дальномер: метры до того, что под прицелом.
func _draw_distance(center: Vector2) -> void:
	if not _hero.get_weapon().has_ranger:
		return
	var distance: float = _hero.global_position.distance_to(_hero.get_look_point())
	var text: String = tr("%d м" % roundi(distance) if distance < Player.AIM_RANGE - 2.0 else "— м")
	var font: Font = ThemeDB.fallback_font
	var place: Vector2 = center + Vector2(44.0, 24.0)
	draw_string_outline(font, place, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, 5, Color(0.0, 0.0, 0.0, 0.7))
	draw_string(font, place, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(0.55, 1.0, 0.65))


## Красная дуга: сверху — враг впереди, снизу — за спиной.
func _draw_threat(center: Vector2, from: Vector3, part: float) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return
	var way: Vector3 = from - camera.global_position
	var look: Vector3 = -camera.global_basis.z
	var angle: float = Vector2(look.x, look.z).angle_to(Vector2(way.x, way.z)) - PI / 2.0
	var tint := Color(1.0, 0.16, 0.08, minf(part * 1.6, 1.0) * 0.85)
	for i in 3:
		QuickDraw.arc(self, center, 118.0 + i * 5.0, angle - 0.36 + i * 0.07, angle + 0.36 - i * 0.07, 20, Color(tint, tint.a * (1.0 - i * 0.3)), 5.0)


func _draw_hit(center: Vector2) -> void:
	var fade: float = clampf(_hit_left / HIT_TIME, 0.0, 1.0)
	# Крестик выпрыгивает крупным и сразу сжимается. При убийстве он разлетается.
	var age: float = HIT_TIME * (1.6 if _is_kill else 1.0) - _hit_left
	var pop: float = 1.0 + 0.7 * exp(-age * 34.0)
	var shift: float = (7.0 + (22.0 * smoothstep(0.05, 0.35, age) + 4.0 if _is_kill else 0.0)) * pop
	for corner: Vector2 in [Vector2(1, 1), Vector2(1, -1), Vector2(-1, 1), Vector2(-1, -1)]:
		var from: Vector2 = center + corner * shift
		var to: Vector2 = from + corner * 8.0 * _hit_size * pop
		draw_line(from, to, Color(0, 0, 0, 0.5 * fade), thickness + 3.0)
		draw_line(from, to, Color(_hit_color, fade), thickness + 0.5)
	if _is_kill:
		QuickDraw.arc(self, center, shift + 20.0 * _hit_size, 0.0, TAU, 48, Color(_hit_color, fade * 0.8), 2.0)
