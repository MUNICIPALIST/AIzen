class_name Cache
extends Node3D
## Тайник в здании: кто первым подойдёт, откроет его для всей команды.
## Каждую волну пополняется. Кто стоит рядом, решает сервер.

const RADIUS: float = 1.7
const COLOR := Color(1.0, 0.78, 0.25)

@export var reward: int = 25
@export var reward_per_wave: int = 5

## В какую волну его открыли.
var _opened_wave: int = -1
var _waves: DefenseWaves

@onready var _lid: Node3D = $Model.find_child("Lid")
@onready var _glow: Node3D = $Model.find_child("Glow")


func _ready() -> void:
	add_to_group("gadgets")
	add_to_group("caches")
	_waves = get_tree().get_first_node_in_group("wave_manager") as DefenseWaves
	if Network.mode != Network.Mode.SERVER:
		for mesh: MeshInstance3D in $Model.find_children("*", "MeshInstance3D", true, false):
			mesh.visibility_range_end = 45.0
			for i in mesh.mesh.get_surface_count():
				var id: String = mesh.mesh.surface_get_material(i).resource_name
				if MapDressing.LOOKS.has(id):
					mesh.set_surface_override_material(i, MapDressing.make_worn(id, 0, Color.BLACK, 0.0))
				else:
					var shine := StandardMaterial3D.new()
					shine.albedo_color = Color.BLACK
					shine.emission_enabled = true
					shine.emission = COLOR
					shine.emission_energy_multiplier = 2.2
					mesh.set_surface_override_material(i, shine)


func is_full() -> bool:
	return _waves != null and _opened_wave != _waves.wave


func _physics_process(delta: float) -> void:
	if _waves == null:
		_waves = get_tree().get_first_node_in_group("wave_manager") as DefenseWaves
		return
	var wanted: float = 0.0 if is_full() else -1.9
	_lid.rotation.x = move_toward(_lid.rotation.x, wanted, delta * 5.0)
	_glow.visible = is_full()
	$Light.visible = is_full()
	if not Network.is_host() or not is_full() or _waves.outcome != WaveManager.Outcome.NONE:
		return
	for hero: Player in get_tree().get_nodes_in_group("player"):
		if hero.health.is_alive() and hero.global_position.distance_to(global_position) < RADIUS:
			var value: int = reward + reward_per_wave * _waves.wave
			_waves.take_supply(value)
			_open.rpc(_waves.wave, value)
			return


@rpc("authority", "call_local", "reliable")
func _open(wave: int, value: int) -> void:
	_opened_wave = wave
	if Network.mode == Network.Mode.SERVER:
		return
	$Sound.play()
	get_tree().call_group("hud", "show_news", "Тайник: +%d кредитов" % value, COLOR)
	var hero: Player = Player.find_local(get_tree())
	if hero and hero.global_position.distance_to(global_position) < RADIUS + 1.0:
		hero.gun.give(999)
