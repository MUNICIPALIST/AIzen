class_name HeroGear
extends RefCounted
## Снаряжение героя: что продаётся, сколько стоит и как выглядит.
## Одни и те же функции одевают героя в бою и куклу в магазине.

## Порядок задаёт клавиши 1–4 и номер оружия, который идёт по сети.
const WEAPONS: Array[WeaponData] = [
	preload("res://scenes/weapons/data/blaster.tres"),
	preload("res://scenes/weapons/data/shotgun.tres"),
	preload("res://scenes/weapons/data/storm.tres"),
	preload("res://scenes/weapons/data/needle.tres"),
]
const WEAPON_IDS: Array[String] = ["blaster", "shotgun", "storm", "needle"]
## Цены улучшений по ступеням.
const PRICES: Dictionary[String, Array] = {
	"armor": [100, 175, 250],
	"regen": [150],
	"speed": [120, 200, 300],
}
const CORE_PRICE: int = 100
const CORE_REPAIR: int = 30
## Каждая ступень прибавляет столько.
const ARMOR_STEP: int = 5
const FIRE_SPEED_STEP: float = 0.2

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
	if item in PRICES:
		return PRICES[item][owned] if owned < PRICES[item].size() else -1
	if Attachments.get_price(item) >= 0:
		return Attachments.get_price(item) if owned == 0 else -1
	var index: int = WEAPON_IDS.find(item)
	return WEAPONS[index].price if index > 0 and owned == 0 else -1


## Упаковывает снаряжение в одно число, чтобы передать по сети.
static func pack(weapon: int, levels: Dictionary[String, int], parts: int = 0) -> int:
	return weapon | levels.armor << 2 | levels.speed << 4 | levels.regen << 6 | parts << 7


## Обвесы оружия, которое сейчас в руках.
static func unpack_parts(value: int) -> int:
	return value >> 7 & 511


static func unpack_weapon(value: int) -> int:
	return value & 3


static func unpack_levels(value: int) -> Dictionary[String, int]:
	return {"armor": value >> 2 & 3, "speed": value >> 4 & 3, "regen": value >> 6 & 1}


## Надевает детали нужных ступеней и снимает лишние.
static func wear(skeleton: Skeleton3D, levels: Dictionary[String, int]) -> void:
	var parts: Node = null
	for part: String in PLACES:
		var place: Array = PLACES[part]
		var is_needed: bool = levels[place[0]] >= place[1]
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


## Насадка оружия на правой руке.
static func hold(skeleton: Skeleton3D, weapon: WeaponData) -> void:
	var mount: BoneAttachment3D = skeleton.get_node_or_null("WeaponMount")
	if mount == null:
		mount = BoneAttachment3D.new()
		mount.name = "WeaponMount"
		mount.bone_name = HeroAim.HAND_BONE
		skeleton.add_child(mount)
	for child: Node in mount.get_children():
		child.queue_free()
	if weapon.has_module or weapon.parts:
		var model: Node3D = weapon.model.instantiate()
		Attachments.dress(model, weapon)
		if not weapon.has_module:
			# Ствол бластера уже есть в модели героя, нужны только обвесы.
			model.find_child("Body").hide()
		# Ствол насадки смотрит в минус Z, а кисть — вдоль своей оси Y.
		model.rotation.x = PI / 2.0
		model.find_child("Arm").hide()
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
	var pose: Transform3D = _get_bind_pose(skeleton, bone)
	mesh.transform = pose.scaled_local(Vector3.ONE / pose.basis.get_scale().x)
	mount.add_child(mesh)
	skeleton.add_child(mount)


static func _get_bind_pose(skeleton: Skeleton3D, bone: String) -> Transform3D:
	for mesh: Node in skeleton.get_children():
		if not mesh is MeshInstance3D or mesh.skin == null:
			continue
		var skin: Skin = mesh.skin
		for i in skin.get_bind_count():
			if skin.get_bind_name(i) == bone or skin.get_bind_bone(i) == skeleton.find_bone(bone):
				return skin.get_bind_pose(i)
	return skeleton.get_bone_global_rest(skeleton.find_bone(bone)).affine_inverse()
