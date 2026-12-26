extends Node3D
## Вид базы: пять уровней крепости. Нижние остаются, новые вырастают вокруг.
## Кольца вращаются, пока база цела, и тем медленнее, чем она слабее.

@export var health: Health
## У каждой команды светится своим цветом, у синих — как в модели.
@export var structure: Structure

const SPEEDS: Dictionary[String, float] = {"Ring1": 0.5, "Ring2": -0.35, "Ring3": 0.7, "Halo": 0.4}
const LIGHTS: Array[float] = [16.0, 18.0, 20.0, 26.0, 34.0]

var _level: int = 0
var _spinners: Dictionary[Node3D, float] = {}
var _charge: float = 0.0
var _ball: OmniLight3D
var _flags: BaseFlags

@onready var _model: Node3D = $Model
@onready var _light: OmniLight3D = structure.get_node("Light")


func _ready() -> void:
	for part: String in SPEEDS:
		_spinners[_model.find_child(part) as Node3D] = SPEEDS[part]
	if structure.team != Team.BLUE:
		_paint()
	if Network.mode != Network.Mode.SERVER:
		_flags = BaseFlags.new()
		_flags.team = structure.team
		add_child(_flags)
	show_level(maxi(_level, 1))


func _paint() -> void:
	var own: Color = Color(1.0, 0.2, 0.08) if structure.team == Team.RED else Team.COLORS[structure.team]
	var glow: StandardMaterial3D = null
	for mesh: MeshInstance3D in _model.find_children("*", "MeshInstance3D"):
		for i in mesh.mesh.get_surface_count():
			var material := mesh.mesh.surface_get_material(i) as StandardMaterial3D
			if material == null or not material.emission_enabled:
				continue
			if glow == null:
				glow = material.duplicate()
				glow.emission = own
				glow.albedo_color = own.lightened(0.12)
			mesh.set_surface_override_material(i, glow)
	_light.light_color = own


## Показывает уровень. Новые части выезжают из земли.
func show_level(value: int) -> void:
	var town: CoreTown = structure.town
	_model.scale = Vector3.ONE * (town.get_scale_factor() if town else 1.0)
	for i in range(1, 6):
		for part: Node3D in [_model.find_child("L%d" % i)] + ([_model.find_child("Halo")] if i == 5 else []):
			var is_new: bool = value >= i and not part.visible and _level > 0
			part.visible = value >= i
			if is_new:
				_grow(part, i)
	if _flags:
		_flags.fit(CoreTown.RADIUS[value - 1], town.get_scale_factor() if town else 1.0, _level > 0)
	_level = value
	_light.omni_range = LIGHTS[value - 1]
	_light.position.y = 4.0 if value < 4 else 9.0


func _grow(part: Node3D, number: int) -> void:
	part.position.y = -4.0 if number < 4 else 6.0
	part.scale = Vector3(1.0, 0.1, 1.0) if number < 4 else Vector3.ONE * 0.2
	var tween: Tween = part.create_tween().set_parallel()
	tween.tween_property(part, "position:y", 0.0, 1.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(part, "scale", Vector3.ONE, 1.4).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	for i in 6:
		var way: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 6.0) * structure.radius
		Impact.burst(get_tree(), structure.global_position + way + Vector3.UP * 0.3, Vector3.UP)


## Главное орудие копит заряд: шар на вершине разгорается.
func charge(time: float) -> void:
	if _ball == null:
		_ball = OmniLight3D.new()
		_ball.light_color = _light.light_color
		_ball.omni_range = 22.0
		_ball.position = CoreTown.CRYSTAL
		_model.add_child(_ball)
	_charge = 1.0
	_ball.light_energy = 0.0
	var tween: Tween = create_tween()
	tween.tween_property(_ball, "light_energy", 14.0, time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_property(_ball, "light_energy", 0.0, 0.6)
	tween.parallel().tween_property(self, "_charge", 0.0, 0.8)


func _process(delta: float) -> void:
	var part: float = float(health.current) / maxf(health.maximum, 1.0)
	for node: Node3D in _spinners:
		node.rotation.y += _spinners[node] * delta * (part + _charge * 6.0)
