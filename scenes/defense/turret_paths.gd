class_name TurretPaths
extends RefCounted
## Выбор на третьем уровне башни: два пути, взять можно один.
## Первый обычно против толпы, второй — против великанов.
## Числа — множители к обычным числам башни, чего нет в списке, то не меняется.

const LEVEL: int = 3
const LIST: Dictionary[Turret.Kind, Array] = {
	Turret.Kind.GUN: [
		{"title": "Два ствола", "hint": "огонь в 1,6 раза чаще", "speed": 1.6},
		{"title": "Бронебойные", "hint": "пробивает троих, бьёт дальше", "pierce": 3, "reach": 1.25, "damage": 1.15},
	],
	Turret.Kind.RAIL: [
		{"title": "Искровой заряд", "hint": "молния по трём соседям цели", "sparks": 3},
		{"title": "Тяжёлый заряд", "hint": "урон в 2,2 раза выше, но реже", "damage": 2.2, "speed": 0.72},
	],
	Turret.Kind.MORTAR: [
		{"title": "Кассета", "hint": "три снаряда вместо одного", "shells": 3, "damage": 0.6},
		{"title": "Тяжёлая мина", "hint": "взрыв шире и вдвое сильнее", "damage": 2.0, "blast": 1.35, "speed": 0.75},
	],
	Turret.Kind.CRYO: [
		{"title": "Вьюга", "hint": "морозит в полтора раза дальше", "reach": 1.5},
		{"title": "Ледяные иглы", "hint": "мороз ещё и ранит вчетверо", "damage": 4.0},
	],
	Turret.Kind.LASER: [
		{"title": "Призма", "hint": "луч делится на двух соседей", "split": 2},
		{"title": "Фокус", "hint": "греется быстрее и жжёт сильнее", "heat": 1.7, "heat_speed": 1.6},
	],
	Turret.Kind.TESLA: [
		{"title": "Длинная цепь", "hint": "ещё пять целей, прыгает дальше", "targets": 5, "jump": 1.5},
		{"title": "Разрядник", "hint": "урон вдвое, цели почти стоят", "damage": 2.0, "chill": 0.35},
	],
	Turret.Kind.ROCKET: [
		{"title": "Рой", "hint": "вдвое больше ракет послабее", "rockets": 2, "damage": 0.65},
		{"title": "Боеголовка", "hint": "ракет меньше, взрыв огромный", "rockets": 0.5, "damage": 2.0, "blast": 1.6},
	],
}
const COLORS: Array[Color] = [Color(1.0, 0.62, 0.15), Color(0.75, 0.35, 1.0)]


static func get_value(kind: Turret.Kind, path: int, id: String, usual: float = 1.0) -> float:
	return float(LIST[kind][path].get(id, usual)) if path >= 0 else usual


static func get_title(kind: Turret.Kind, path: int) -> String:
	return LIST[kind][path].title if path >= 0 else ""


## Светящийся обруч у основания: издалека видно, какой путь выбран.
static func add_ring(turret: Node3D, path: int) -> void:
	if path < 0 or Network.mode == Network.Mode.SERVER:
		return
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.98
	torus.outer_radius = 1.06
	torus.rings = 28
	torus.ring_segments = 6
	var glow := StandardMaterial3D.new()
	glow.albedo_color = COLORS[path]
	glow.emission_enabled = true
	glow.emission = COLORS[path]
	glow.emission_energy_multiplier = 2.5
	torus.material = glow
	ring.mesh = torus
	ring.position.y = 0.12
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	turret.add_child(ring)
	ring.scale = Vector3.ONE * 0.1
	ring.create_tween().tween_property(ring, "scale", Vector3.ONE, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
