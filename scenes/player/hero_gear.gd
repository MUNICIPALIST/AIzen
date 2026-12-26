class_name HeroGear
extends RefCounted
## Снаряжение героя: что продаётся, сколько стоит и как выглядит.
## Одни и те же функции одевают героя в бою и куклу в магазине.

## Порядок задаёт клавиши 1–9, 0 и номер оружия, который идёт по сети.
const WEAPONS: Array[WeaponData] = [
	preload("res://scenes/weapons/data/blaster.tres"),
	preload("res://scenes/weapons/data/shotgun.tres"),
	preload("res://scenes/weapons/data/storm.tres"),
	preload("res://scenes/weapons/data/needle.tres"),
	preload("res://scenes/weapons/data/pulse.tres"),
	preload("res://scenes/weapons/data/cannon.tres"),
	preload("res://scenes/weapons/data/thunder.tres"),
	preload("res://scenes/weapons/data/judge.tres"),
	preload("res://scenes/weapons/data/rocket.tres"),
	preload("res://scenes/weapons/data/hail.tres"),
]
const WEAPON_IDS: Array[String] = ["blaster", "shotgun", "storm", "needle", "pulse", "cannon", "thunder", "judge", "rocket", "hail"]
## Цены улучшений по ступеням.
const PRICES: Dictionary[String, Array] = {
	"armor": [100, 175, 250],
	"regen": [150],
	"speed": [120, 200, 300],
	"jetpack": [280, 360],
}
const CORE_PRICE: int = 100
## Ядерный заряд: один бросок. Покупать можно сколько угодно раз.
const NUKE_PRICE: int = 400
const CORE_REPAIR: int = 30
## Каждая ступень прибавляет столько.
const ARMOR_STEP: int = 5
const FIRE_SPEED_STEP: float = 0.2

## Джетпак — отдельная модель: он висит за спиной, пока ничего не мешает.
const JETPACK: PackedScene = preload("res://assets/models/hero_gear/jetpack.glb")
const JETPACK_POINT := Vector3(0, 1.28, -0.17)
const PARTS: PackedScene = preload("res://assets/models/hero_gear/armor.glb")
## Какая деталь на какой кости и с какой ступени видна.
const PLACES: Dictionary[String, Array] = {
	"chest1": ["armor", 1, "chest"],
	"shoulder1_L": ["armor", 1, "shoulderpad.L"],
	"shoulder1_R": ["armor", 1, "shoulderpad.R"],
	"back2": ["armor", 2, "chest"],
	"shin2_L": ["armor", 2, "shin.L"],
	"shin2_R": ["armor", 2, "shin.R"],
	"thigh2_L": ["armor", 2, "thigh.L"],
	"thigh2_R": ["armor", 2, "thigh.R"],
	"forearm2": ["armor", 2, "forearm.L.003"],
	"helmet3": ["armor", 3, "headcore"],
	"shoulder3_L": ["armor", 3, "shoulderpad.L"],
	"shoulder3_R": ["armor", 3, "shoulderpad.R"],
	"belt3": ["armor", 3, "hips"],
	"regen1": ["regen", 1, "chest"],
	"speed1": ["speed", 1, "hips"],
	"speed2": ["speed", 2, "hips"],
	"speed3": ["speed", 3, "hips"],
}


## Цена следующей покупки. Минус один — покупать больше нечего.
static func get_price(item: String, owned: int) -> int:
	if item == "core":
		return CORE_PRICE
	if item == "nuke":
		return NUKE_PRICE
	if item in CoreGuard.PRICES:
		return CoreGuard.get_price(item, owned)
	if item in PRICES:
		return PRICES[item][owned] if owned < PRICES[item].size() else -1
	if Attachments.get_price(item) >= 0:
		return Attachments.get_price(item) if owned == 0 else -1
	var index: int = WEAPON_IDS.find(item)
	return WEAPONS[index].price if index > 0 and owned == 0 else -1


## Упаковывает снаряжение в одно число, чтобы передать по сети.
static func pack(weapon: int, levels: Dictionary[String, int], parts: int = 0, paint: int = 0) -> int:
	return weapon | levels.armor << 4 | levels.speed << 6 | levels.regen << 8 | parts << 9 | paint << 23 | levels.get("jetpack", 0) << 27


## Обвесы оружия, которое сейчас в руках.
static func unpack_parts(value: int) -> int:
	return value >> 9 & 0x3FFF


## Раскраска оружия, см. Paints.
static func unpack_paint(value: int) -> int:
	return value >> 23 & 15


static func unpack_weapon(value: int) -> int:
	return mini(value & 15, WEAPONS.size() - 1)


static func unpack_levels(value: int) -> Dictionary[String, int]:
	return {"armor": value >> 4 & 3, "speed": value >> 6 & 3, "regen": value >> 8 & 1, "jetpack": value >> 27 & 3}


## Надевает детали нужных ступеней и снимает лишние.
static func wear(skeleton: Skeleton3D, levels: Dictionary[String, int]) -> void:
	var suit: Node = skeleton.get_node_or_null(HeroSkins.SUIT)
	var who: String = suit.get_meta("file") if suit else ""
	if skeleton.get_meta("gear_for", who) != who:
		# Детали подогнаны под прежний костюм: снимаем все и надеваем заново.
		for mount: Node in skeleton.get_children():
			if mount.name.begins_with("Gear_"):
				mount.name = "Old"
				mount.queue_free()
	skeleton.set_meta("gear_for", who)
	if suit:
		# Детали брони сделаны под большого робота и на человеке висят в воздухе.
		# Костюм показывает покупки сам: плёнкой, кольцами на сапогах и светом.
		for item: String in ["armor", "speed", "regen"]:
			suit.get_meta("material").set_shader_parameter(item, float(levels.get(item, 0)))
		_wear_jetpack(skeleton, levels.get("jetpack", 0) > 0)
		return
	var parts: Node = null
	for part: String in PLACES:
		var place: Array = PLACES[part]
		var is_needed: bool = levels[place[0]] >= place[1]
		# Джетпак занимает место ранца и пластины на спине.
		if levels.get("jetpack", 0) > 0 and part in ["back2", "regen1"]:
			is_needed = false
		var mount: Node = skeleton.get_node_or_null("Gear_" + part)
		if mount and not is_needed:
			mount.name = "Old"
			mount.queue_free()
		elif is_needed and mount == null:
			if parts == null:
				parts = PARTS.instantiate()
			_attach(skeleton, part, place[2], parts.find_child(part))
	if parts:
		parts.free()
	_wear_jetpack(skeleton, levels.get("jetpack", 0) > 0)


## Место на спине считаем от позы, в которой герой стоит с разведёнными
## руками: там же сделаны и остальные детали.
static func _wear_jetpack(skeleton: Skeleton3D, is_needed: bool) -> void:
	var mount: Node = skeleton.get_node_or_null("Gear_jetpack")
	if mount and not is_needed:
		mount.name = "Old"
		mount.queue_free()
	elif is_needed and mount == null:
		mount = BoneAttachment3D.new()
		mount.name = "Gear_jetpack"
		mount.bone_name = "chest"
		var model: Node3D = JETPACK.instantiate()
		model.name = "Jetpack"
		mount.add_child(model)
		skeleton.add_child(mount)
		var pose: Transform3D = get_bind_pose(skeleton, "chest")
		model.transform = pose.scaled_local(Vector3.ONE / pose.basis.get_scale().x) * Transform3D(Basis(Vector3.UP, PI), JETPACK_POINT)


## Пушка в руках. Держит её HeroAim: он же ставит на неё левую ладонь.
static func hold(skeleton: Skeleton3D, weapon: WeaponData) -> void:
	var aim: HeroAim = skeleton.get_node("Aim")
	aim.barrel_tip = weapon.get_tip()
	aim.support = weapon.hand_mount
	var mount: BoneAttachment3D = skeleton.get_node_or_null("WeaponMount")
	if mount == null:
		mount = BoneAttachment3D.new()
		mount.name = "WeaponMount"
		mount.bone_name = HeroAim.HAND_BONE
		skeleton.add_child(mount)
	for child: Node in mount.get_children():
		child.queue_free()
	var model: Node3D = weapon.model.instantiate()
	Attachments.dress(model, weapon)
	Paints.apply(model, weapon.paint)
	model.transform = aim.get_gun_in_hand()
	mount.add_child(model)


## Детали сделаны вокруг героя, стоящего с разведёнными руками.
## Привязка кожи (Skin) знает, где в этой позе была каждая кость.
static func _attach(skeleton: Skeleton3D, part: String, bone: String, source: MeshInstance3D) -> void:
	var mount := BoneAttachment3D.new()
	mount.name = "Gear_" + part
	mount.bone_name = bone
	var mesh := MeshInstance3D.new()
	mesh.mesh = source.mesh
	# Детали сделаны в размере костей, а кожа героя — чуть мельче.
	var pose: Transform3D = get_bind_pose(skeleton, bone)
	mesh.transform = pose.scaled_local(Vector3.ONE / pose.basis.get_scale().x)
	mount.add_child(mesh)
	skeleton.add_child(mount)


static func get_bind_pose(skeleton: Skeleton3D, bone: String) -> Transform3D:
	# Костюм бойца важнее спрятанного под ним робота.
	var suit: Node = skeleton.get_node_or_null(HeroSkins.SUIT)
	for mesh: MeshInstance3D in [suit] if suit else skeleton.find_children("*", "MeshInstance3D", true, false):
		if mesh.skin == null:
			continue
		var skin: Skin = mesh.skin
		for i in skin.get_bind_count():
			if skin.get_bind_name(i) == bone or skin.get_bind_bone(i) == skeleton.find_bone(bone):
				return skin.get_bind_pose(i)
	return skeleton.get_bone_global_rest(skeleton.find_bone(bone)).affine_inverse()
