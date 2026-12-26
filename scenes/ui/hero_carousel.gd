class_name HeroCarousel
extends SubViewport
## Круг, на котором стоят все бойцы. Выбранный — впереди, на свету,
## соседи видны по бокам. Сама сцена ничего не решает: экран HeroPanel говорит,
## кого показать и как раскрасить.

const MODEL: PackedScene = preload("res://assets/models/hero/hero.glb")
const PARTS: Resource = preload("res://assets/models/hero/hero_parts.res")
const SKELETON: String = "Robot_Skeleton/Skeleton3D"
## Где стоит сосед относительно выбранного: вбок и вглубь.
const SIDE: float = 1.02
const DEPTH: float = 2.3
## Насколько боком к нам стоит выбранный: так видно и грудь, и плечо.
const YAW: float = 0.35
const FOV: float = 31.0

## Бойцы по порядку на круге: номера из HeroSkins.LIST.
var order: Array[int] = []

var _heroes: Array[Node3D] = []
var _aims: Array[HeroAim] = []
var _ring: StandardMaterial3D
## Какое место круга впереди. Дробное, пока круг едет.
var _place: float = 0.0
var _target: int = 0
## Насколько выбранного довернули мышью.
var _turn: float = 0.0
var _raise: Tween
var _fov: float = FOV


func _ready() -> void:
	_ring = $Ring.material_override
	_heroes.resize(order.size())
	_aims.resize(order.size())


## Сразу ставит вперёд нужное место, остальных добавляет по одному за кадр:
## иначе экран открывался бы с заметной задержкой.
func open_at(place: int) -> void:
	_target = place
	_place = place
	for step in order.size():
		var side: int = (step + 1) / 2 * (1 if step % 2 else -1)
		_add_hero(posmod(place + side, order.size()))
		await get_tree().process_frame
		if not is_inside_tree():
			return


func _process(delta: float) -> void:
	_place = lerpf(_place, _target, 1.0 - exp(-9.0 * delta))
	$Camera.fov = lerpf($Camera.fov, _fov, 1.0 - exp(-8.0 * delta))
	for i in _heroes.size():
		if _heroes[i] == null:
			continue
		var way: float = wrapf(i - _place, -order.size() * 0.5, order.size() * 0.5)
		var far: float = absf(way)
		_heroes[i].position = Vector3(signf(way) * minf(far, 1.0) * SIDE + way * 0.12, 0.0, -DEPTH * far)
		var front: float = clampf(1.0 - absf(way), 0.0, 1.0)
		_heroes[i].rotation.y = clampf(way, -1.0, 1.0) * -0.35 + (YAW + _turn) * front
		_heroes[i].visible = far < 1.7


## Крутит круг на одно место, кратчайшей дорогой.
func show_place(place: int) -> void:
	_target += roundi(wrapf(place - _target, -order.size() * 0.5, order.size() * 0.5))
	_turn = 0.0
	zoom(10.0)
	_salute(posmod(_target, order.size()))


func paint(place: int, look: int) -> void:
	if _heroes[place]:
		HeroSkins.dress(_heroes[place].get_node(SKELETON), look)
	set_glow(look)


## Кольцо на полу и свет сзади — цвета костюма.
func set_glow(look: int) -> void:
	var color: Color = HeroSkins.GLOWS[HeroSkins.get_glow(look)][1]
	_ring.emission = color
	$Back.light_color = color.lerp(Color.WHITE, 0.25)


func drag(pixels: float) -> void:
	_turn = wrapf(_turn + pixels * 0.01, -PI, PI)


## Меньше единицы — ближе.
func zoom(factor: float) -> void:
	_fov = clampf(_fov * factor, 13.0, FOV)
	# Вблизи интереснее шлем и грудь, а не пояс.
	var near: float = inverse_lerp(FOV, 13.0, _fov)
	create_tween().tween_property($Camera, "position:y", lerpf(1.1, 1.62, near), 0.2)


func _add_hero(place: int) -> void:
	var hero: Node3D = MODEL.instantiate()
	add_child(hero)
	_heroes[place] = hero
	PARTS.apply(hero)
	var skeleton: Skeleton3D = hero.get_node(SKELETON)
	var aim := HeroAim.new()
	aim.name = "Aim"
	skeleton.add_child(aim)
	_aims[place] = aim
	var suit: MeshInstance3D = HeroSkins.dress(skeleton, GameSettings.get_look(order[place]))
	if suit:
		# Краску меняют прямо здесь, поэтому «Тостер» её не трогает.
		suit.material_override = suit.get_meta("material")
	HeroGear.hold(skeleton, HeroGear.WEAPONS[0])
	var player: AnimationPlayer = hero.get_node("AnimationPlayer")
	player.get_animation("Idlecombat").loop_mode = Animation.LOOP_LINEAR
	player.play("Idlecombat")
	# Дышат вразнобой.
	player.seek(place * 0.7, true)


## Выбранный вскидывает пушку и опускает её.
func _salute(place: int) -> void:
	if _raise:
		_raise.kill()
	for aim: HeroAim in _aims:
		if aim:
			aim.weight = 0.0
	if _aims[place] == null:
		return
	_raise = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_raise.tween_property(_aims[place], "weight", 1.0, 0.35).set_delay(0.15)
	_raise.tween_property(_aims[place], "weight", 0.0, 0.6).set_delay(0.7)
