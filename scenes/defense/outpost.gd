class_name Outpost
extends Node3D
## Точка на карте «Четыре базы». Чьи бойцы или герои одни стоят рядом, того она
## и станет. Владелец получает кредиты каждую секунду. Решает сервер, игрокам
## состояние приходит одним числом из BasesMatch.post_states.

## Кредитов в секунду владельцу.
@export var income: float = 1.5

const RANGE: float = 7.0
## Секунд, чтобы занять точку одному. Втроём — вдвое быстрее.
const CAPTURE_TIME: float = 6.0
const NOBODY := Color(0.75, 0.8, 0.85)
const LETTERS: Array[String] = ["A", "B", "C", "D", "E"]

## Чья точка. Минус один — ничья.
var holder: int = -1
## Кто её сейчас занимает и насколько уже занял, от 0 до 1.
var taker: int = -1
var progress: float = 0.0
var letter: String = "A"

var _glow := StandardMaterial3D.new()
var _light := OmniLight3D.new()
var _ring_paint: StandardMaterial3D
var _time: float = 0.0


func _ready() -> void:
	add_to_group("outposts")
	if Network.mode == Network.Mode.SERVER:
		return
	_glow.set_meta(Toaster.KEEP, true)
	_glow.emission_enabled = true
	_glow.emission_energy_multiplier = 2.2
	for mesh: MeshInstance3D in $Model.find_children("*", "MeshInstance3D", true, false):
		for i in mesh.mesh.get_surface_count():
			if mesh.mesh.surface_get_material(i).resource_name == "glow":
				mesh.set_surface_override_material(i, _glow)
	_light.position.y = 4.6
	_light.omni_range = 11.0
	_light.light_energy = 2.0
	add_child(_light)
	Team.add_glow_ring(self, NOBODY, RANGE)
	# Берём сам материал: режим «Тостер» может надеть на кольцо другой.
	_ring_paint = (get_child(-1) as MeshInstance3D).material_override
	_paint()


func _process(delta: float) -> void:
	if Network.mode == Network.Mode.SERVER:
		return
	# Чем активнее захват, тем быстрее крутятся кольца.
	var speed: float = 0.5 + (3.0 if progress > 0.0 else 0.0)
	$Model/Ring1.rotation.y += delta * speed
	$Model/Ring2.rotation.y -= delta * speed * 0.7


## Считает, кто стоит рядом. Возвращает true, если точка сменила хозяина.
func advance(delta: float) -> bool:
	var counts: Dictionary[int, int] = {}
	for group: String in ["player", "enemies"]:
		for node: Node3D in get_tree().get_nodes_in_group(group):
			if node.health.is_alive() and not (node is Robot and node.is_flying) and node.global_position.distance_to(global_position) < RANGE:
				counts[node.team] = counts.get(node.team, 0) + 1
	if counts.size() > 1:
		return false
	if counts.is_empty() or counts.keys()[0] == holder:
		progress = maxf(progress - delta / CAPTURE_TIME, 0.0)
		return false
	var team: int = counts.keys()[0]
	if team != taker:
		taker = team
		progress = 0.0
	progress += delta / CAPTURE_TIME * (1.0 + 0.5 * (mini(counts[team], 3) - 1))
	if progress < 1.0:
		return false
	holder = team
	progress = 0.0
	return true


func reset() -> void:
	holder = -1
	taker = -1
	progress = 0.0


# --- Для сети: хозяин, захватчик и доля в одном числе ---

func pack() -> int:
	return (holder + 1) * 10000 + (taker + 1) * 1000 + int(progress * 100.0)


func unpack(value: int) -> void:
	holder = value / 10000 - 1
	taker = value / 1000 % 10 - 1
	progress = value % 1000 / 100.0


func get_color() -> Color:
	return Team.COLORS[holder] if holder >= 0 else NOBODY


## Перекрашивает точку. Пока её занимают, она мигает цветом захватчика.
func _paint() -> void:
	var color: Color = get_color()
	if progress > 0.0 and taker >= 0 and fmod(Time.get_ticks_msec() * 0.001, 0.5) < 0.25:
		color = Team.COLORS[taker]
	_glow.albedo_color = color.darkened(0.5)
	_glow.emission = color
	_light.light_color = color
	_ring_paint.albedo_color = color


func _physics_process(delta: float) -> void:
	_time -= delta
	if _time <= 0.0 and Network.mode != Network.Mode.SERVER:
		_time = 0.12
		_paint()
