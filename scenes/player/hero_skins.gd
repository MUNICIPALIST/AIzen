class_name HeroSkins
extends RefCounted
## Бойцы, которых выбирает игрок, и их окраска. Все носят один и тот же скелет
## прежнего героя-робота, поэтому ходят, целятся и падают его движениями.
## Отличаются модель, краски и свет.
##
## Вид бойца — одно число (look): кто, какой цвет, свет и рисунок. Его хранят
## настройки и передаёт сеть, см. pack().
##
## Других классов игры здесь не называть: на этот смотрят настройки, и скрипты
## замкнулись бы в круг (тогда preload башни даёт пустую сцену).
##
## Новый боец: модель из Blender -> assets/models/hero/skins/ (модель, _normal,
## _mask) и строка в LIST. Номера не менять: они уходят в сеть.

const FOLDER: String = "res://assets/models/hero/skins/"
const SHADER: Shader = preload("res://scenes/player/hero_suit.gdshader")
const EMBLEM: Texture2D = preload("res://assets/brand/emblem.png")
const SUIT: String = "Suit"
## Узлы прежнего робота: у бойца в костюме они спрятаны.
const ROBOT_NODES: Array[String] = ["Robot_Body", "Robot_Arms", "Robot_Arms_001", "00Robot_Body_008", "00Robot_Cannons_002"]
const DEFAULT: int = 1

## file — имя файлов, color, glow и pattern — вид, пока игрок не выбрал свой.
const LIST: Array[Dictionary] = [
	{"file": "", "title": "Ветеран", "role": "Робот первой серии", "text": "Прежний герой: белая броня, большой корпус и камера вместо лица.", "color": 0, "glow": 0, "pattern": 0},
	{"file": "warden", "title": "Страж", "role": "Нанокостюм", "text": "Мышцы из искусственных волокон под гибкими плитами. Широкое забрало и маска с фильтрами.", "color": 0, "glow": 0, "pattern": 0},
	{"file": "hammer", "title": "Молот", "role": "Тяжёлая броня", "text": "Ходячая крепость: толстые наплечники, стальной ворот и узкая смотровая щель.", "color": 7, "glow": 1, "pattern": 0},
	{"file": "shade", "title": "Тень", "role": "Скрытный костюм", "text": "Лёгкие тёмные плиты, капюшон, когти на перчатках и шипы на плечах.", "color": 3, "glow": 4, "pattern": 0},
	{"file": "spark", "title": "Искра", "role": "Разведка", "text": "Облегчённый костюм разведчицы. Лицо закрыто цельным стеклом, на руке — планшет.", "color": 4, "glow": 6, "pattern": 0},
	{"file": "blade", "title": "Клинок", "role": "Штурмовик", "text": "Доспех в духе самураев: рогатый шлем, стальная маска и ряды пластин.", "color": 5, "glow": 1, "pattern": 0},
	{"file": "ranger", "title": "Рейнджер", "role": "Спецназ", "text": "Бронежилет с подсумками, рация и прибор ночного видения с четырьмя линзами.", "color": 1, "glow": 3, "pattern": 1},
]
## Нашивки со знаком: на спине (высота, ширина) и на плечах (от середины тела, ширина), в метрах.
const PATCHES: Dictionary[String, Array] = {
	"warden": [Vector2.ZERO, Vector2(0.26, 0.07)],
	"hammer": [Vector2.ZERO, Vector2(0.27, 0.09)],
	"shade": [Vector2(1.17, 0.19), Vector2.ZERO],
	"spark": [Vector2.ZERO, Vector2(0.25, 0.06)],
	"blade": [Vector2(1.3, 0.13), Vector2(0.25, 0.07)],
	"ranger": [Vector2.ZERO, Vector2(0.27, 0.07)],
}
## Название, цвет плит и цвет вставок.
const COLORS: Array[Array] = [
	["Сталь", Color(0.27, 0.295, 0.33), Color(0.075, 0.085, 0.11)],
	["Олива", Color(0.165, 0.185, 0.115), Color(0.23, 0.19, 0.12)],
	["Песок", Color(0.44, 0.355, 0.24), Color(0.15, 0.11, 0.075)],
	["Ночь", Color(0.045, 0.048, 0.058), Color(0.15, 0.155, 0.18)],
	["Снег", Color(0.66, 0.675, 0.70), Color(0.11, 0.125, 0.16)],
	["Кровь", Color(0.235, 0.026, 0.024), Color(0.50, 0.34, 0.13)],
	["Кобальт", Color(0.04, 0.10, 0.255), Color(0.52, 0.54, 0.58)],
	["Ржавчина", Color(0.33, 0.115, 0.03), Color(0.09, 0.085, 0.085)],
	["Лазурь", Color(0.045, 0.225, 0.25), Color(0.55, 0.37, 0.12)],
	["Золото", Color(0.52, 0.35, 0.10), Color(0.06, 0.055, 0.06)],
]
const GLOWS: Array[Array] = [
	["Голубой", Color(0.08, 0.72, 1.0)],
	["Янтарь", Color(1.0, 0.50, 0.06)],
	["Красный", Color(1.0, 0.07, 0.04)],
	["Зелёный", Color(0.16, 1.0, 0.28)],
	["Фиолетовый", Color(0.56, 0.18, 1.0)],
	["Белый", Color(0.85, 0.93, 1.0)],
	["Розовый", Color(1.0, 0.16, 0.52)],
]
const PATTERNS: Array[String] = ["Ровная", "Цифра", "Соты", "Тигр"]
## Сколько двоичных разрядов занимает вид.
const BITS: int = 12
## Насколько светится костюм.
const GLOW_POWER: float = 2.4

## Выключено на сервере: картинки там нет, а модели заменены пустышками.
static var is_enabled: bool = true
static var _is_forearm_free: bool = false


static func pack(skin: int, color: int, glow: int, pattern: int) -> int:
	return skin | color << 3 | glow << 7 | pattern << 10


static func get_skin(look: int) -> int:
	return mini(look & 7, LIST.size() - 1)


static func get_color(look: int) -> int:
	return mini(look >> 3 & 15, COLORS.size() - 1)


static func get_glow(look: int) -> int:
	return mini(look >> 7 & 7, GLOWS.size() - 1)


static func get_pattern(look: int) -> int:
	return look >> 10 & 3


## Как боец выглядит, пока игрок ничего не менял.
static func get_default(skin: int) -> int:
	var row: Dictionary = LIST[skin]
	return pack(skin, row.color, row.glow, row.pattern)


## Число из файла или из сети может быть любым: лишнее отбрасываем.
static func clean(look: int) -> int:
	return pack(get_skin(look), get_color(look), get_glow(look), get_pattern(look))


## Одевает фигуру с костями героя. team_color — цвет команды в «Базах»,
## прозрачный цвет значит «команды нет». Возвращает модель костюма или null.
static func dress(skeleton: Skeleton3D, look: int, team_color := Color.TRANSPARENT) -> MeshInstance3D:
	if not is_enabled:
		return null
	var skin: int = get_skin(look)
	var suit: MeshInstance3D = skeleton.get_node_or_null(SUIT)
	var file: String = LIST[skin].file
	var was: String = suit.get_meta("file") if suit else ""
	if file != was:
		if suit:
			suit.name = "OldSuit"
			suit.free()
			suit = null
		if file:
			suit = _create_suit(file)
			# Красим до появления: «Тостер» подменяет краску в тот же миг.
			_paint(suit.material_override, look, team_color)
			skeleton.add_child(suit)
			suit.skeleton = NodePath("..")
		for title: String in ROBOT_NODES:
			var part: Node3D = skeleton.get_node_or_null(title)
			if part:
				part.visible = suit == null
		_move_joints(skeleton, suit.skin if suit else null)
	if suit:
		_paint(suit.get_meta("material"), look, team_color)
	return suit


static func _create_suit(file: String) -> MeshInstance3D:
	var suit := MeshInstance3D.new()
	suit.name = SUIT
	suit.mesh = load(FOLDER + file + ".res")
	suit.skin = load(FOLDER + "suit_skin.res")
	suit.set_meta("file", file)
	suit.material_override = _make_material(file)
	suit.set_meta("material", suit.material_override)
	return suit


static func _make_material(file: String) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = SHADER
	material.set_shader_parameter("normal_map", load(FOLDER + file + "_normal.webp"))
	material.set_shader_parameter("mask_map", load(FOLDER + file + "_mask.webp"))
	material.set_shader_parameter("emblem", EMBLEM)
	material.set_shader_parameter("patch_back", PATCHES[file][0])
	material.set_shader_parameter("patch_arm", PATCHES[file][1])
	return material


## Руки от первого лица: те же предплечья и перчатки, что видят другие.
## arms — руки робота, fov — угол обзора пушки в руках.
static func dress_arms(arms: Node3D, look: int, fov: float, team_color := Color.TRANSPARENT) -> void:
	var file: String = LIST[get_skin(look)].file
	if file.is_empty() or not is_enabled:
		return
	var material: ShaderMaterial = _make_material(file)
	material.set_shader_parameter("fov", fov)
	_paint(material, look, team_color)
	for side: String in ["L", "R"]:
		var arm: MeshInstance3D = arms.find_child("Arm" + side)
		# Сначала убираем краску робота: у новой руки своя.
		for i in arm.get_surface_override_material_count():
			arm.set_surface_override_material(i, null)
		arm.mesh = load("%s%s_arm_%s.res" % [FOLDER, file, side.to_lower()])
		arm.material_override = material


static func _paint(suit: ShaderMaterial, look: int, team_color: Color) -> void:
	var color: Array = COLORS[get_color(look)]
	var glow: Color = GLOWS[get_glow(look)][1]
	var trim: Color = color[2]
	if team_color.a > 0.0:
		# Свой или чужой, должно быть видно сразу.
		trim = team_color * 0.75
		glow = team_color
	suit.set_shader_parameter("main_color", color[1])
	suit.set_shader_parameter("trim_color", trim)
	suit.set_shader_parameter("glow_color", glow)
	suit.set_shader_parameter("glow_power", GLOW_POWER)
	suit.set_shader_parameter("pattern", get_pattern(look))


## Движения робота двигают правое предплечье вдоль руки: там была пушка.
## Людям это растянуло бы локоть, а сама пушка давно спрятана.
static func _free_forearm(skeleton: Skeleton3D) -> void:
	var player: AnimationPlayer = skeleton.get_node_or_null("../../AnimationPlayer")
	if player == null or _is_forearm_free:
		return
	_is_forearm_free = true
	for title: String in player.get_animation_list():
		var animation: Animation = player.get_animation(title)
		for track in animation.get_track_count():
			if animation.track_get_type(track) == Animation.TYPE_POSITION_3D and animation.track_get_path(track).get_concatenated_subnames() in ["forearm.R", "forearmslider.R"]:
				animation.track_set_enabled(track, false)


## У робота локоть у самого плеча и огромные кисти. У людей суставы на других
## местах: их хранит кожа костюма. null возвращает кости робота.
static func _move_joints(skeleton: Skeleton3D, skin: Skin) -> void:
	if not skeleton.has_meta("own_rest"):
		if skin == null:
			return
		var own: Dictionary = {}
		for bone: String in skin.get_meta("rest"):
			own[bone] = skeleton.get_bone_rest(skeleton.find_bone(bone)).origin
		skeleton.set_meta("own_rest", own)
	_free_forearm(skeleton)
	var places: Dictionary = skin.get_meta("rest") if skin else skeleton.get_meta("own_rest")
	for bone: String in places:
		var index: int = skeleton.find_bone(bone)
		var rest: Transform3D = skeleton.get_bone_rest(index)
		rest.origin = places[bone]
		skeleton.set_bone_rest(index, rest)
		skeleton.set_bone_pose_position(index, rest.origin)
	var aim: Node = skeleton.get_node_or_null("Aim")
	if aim:
		aim.call("measure")
