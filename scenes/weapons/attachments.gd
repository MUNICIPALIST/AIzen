class_name Attachments
extends RefCounted
## Обвесы: прицел, насадка на ствол, рукоять и батарея. Здесь их цены,
## что они меняют в оружии и где стоят. Ноль в любом месте — пусто.

const SLOTS: Array[String] = ["optic", "barrel", "grip", "cell"]
const SLOT_TITLES: Dictionary[String, String] = {
	"optic": "Прицел", "barrel": "Ствол", "grip": "Рукоять", "cell": "Батарея",
}
## Числа — множители: 0.8 — на 20% меньше. zoom — кратность прицела.
const PARTS: Dictionary[String, Array] = {
	"optic": [
		{"title": "×1 Точка", "price": 0, "zoom": 1.0, "hint": "Быстрый и открытый: видно всё вокруг."},
		{"title": "×2 Рамка", "price": 40, "zoom": 2.0, "aim_time": 1.1, "hint": "На каждый день: средняя дальность."},
		{"title": "×4 Оптика", "price": 80, "zoom": 4.0, "aim_time": 1.35, "hint": "Далеко. Прицел чуть плывёт, Shift — задержать дыхание."},
		{"title": "×8 Снайперский", "price": 130, "zoom": 8.0, "aim_time": 1.7, "hint": "Через всю карту. Вблизи с ним трудно."},
	],
	"barrel": [
		{"title": "Компенсатор", "price": 80, "kick": 0.65, "spread": 1.15, "hint": "Гасит отдачу, но с бедра разброс больше."},
		{"title": "Тяжёлый ствол", "price": 120, "damage": 1.25, "falloff": 1.5, "aim_time": 1.25, "kick": 1.15, "hint": "Сильнее и дальше, но прицел поднимается медленнее."},
	],
	"grip": [
		{"title": "Прямая рукоять", "price": 70, "kick": 0.8, "kick_side": 0.6, "hint": "Пушку меньше водит в стороны."},
		{"title": "Лёгкая рукоять", "price": 70, "aim_time": 0.65, "move_spread": 0.6, "hint": "Быстрее целишься и точнее стреляешь на ходу."},
	],
	"cell": [
		{"title": "Быстрая батарея", "price": 100, "fire_interval": 0.83, "kick": 1.15, "hint": "Стреляет чаще, но сильнее подбрасывает."},
		{"title": "Большая батарея", "price": 80, "magazine": 1.6, "reload_time": 1.2, "hint": "Больше зарядов, но дольше перезарядка."},
	],
}
const MODELS: PackedScene = preload("res://assets/models/weapons/attachments.glb")
## Сдвиги, на которые номер каждого обвеса лежит в общем числе.
const SHIFTS: Dictionary[String, int] = {"optic": 0, "barrel": 3, "grip": 5, "cell": 7}
const MASKS: Dictionary[String, int] = {"optic": 7, "barrel": 3, "grip": 3, "cell": 3}
## Высота оси прицела над планкой в моделях.
const SIGHT_HEIGHT: float = 0.065
## На сколько насадка удлиняет ствол.
const BARREL_LENGTHS: Array[float] = [0.0, 0.1, 0.16]


static func get_part(packed: int, slot: String) -> int:
	return mini(packed >> SHIFTS[slot] & MASKS[slot], PARTS[slot].size())


static func set_part(packed: int, slot: String, index: int) -> int:
	return packed & ~(MASKS[slot] << SHIFTS[slot]) | index << SHIFTS[slot]


## Цена обвеса по имени вроде «optic2». Минус один — такого нет.
static func get_price(item: String) -> int:
	for slot: String in SLOTS:
		if item.begins_with(slot):
			var index: int = item.trim_prefix(slot).to_int()
			if index >= 1 and index <= PARTS[slot].size():
				return PARTS[slot][index - 1].price
	return -1


## Делает из обычного оружия оружие с обвесами. Само описание не меняется.
static func fit(base: WeaponData, packed: int) -> WeaponData:
	var weapon: WeaponData = base.duplicate()
	weapon.parts = packed
	for slot: String in SLOTS:
		var index: int = get_part(packed, slot)
		if index == 0:
			continue
		var part: Dictionary = PARTS[slot][index - 1]
		weapon.zoom = part.get("zoom", weapon.zoom)
		weapon.damage_factor *= part.get("damage", 1.0)
		weapon.kick *= part.get("kick", 1.0)
		weapon.kick_side *= part.get("kick", 1.0) * part.get("kick_side", 1.0)
		weapon.spread *= part.get("spread", 1.0)
		weapon.move_spread *= part.get("move_spread", 1.0)
		weapon.aim_time *= part.get("aim_time", 1.0)
		weapon.fire_interval *= part.get("fire_interval", 1.0)
		weapon.falloff_start *= part.get("falloff", 1.0)
		weapon.falloff_end *= part.get("falloff", 1.0)
		weapon.magazine = roundi(weapon.magazine * part.get("magazine", 1.0))
		weapon.reload_time *= part.get("reload_time", 1.0)
	weapon.barrel_length += BARREL_LENGTHS[get_part(packed, "barrel")] * weapon.muzzle_size
	return weapon


## Ставит обвесы на модель пушки.
static func dress(model: Node3D, weapon: WeaponData) -> void:
	if weapon.parts == 0:
		return
	var models: Node = MODELS.instantiate()
	var places: Dictionary[String, Vector3] = {
		"optic": weapon.optic_mount, "barrel": Vector3(0.0, 0.0, model.find_child("Tip").position.z),
		"grip": weapon.grip_mount, "cell": weapon.cell_mount,
	}
	for slot: String in SLOTS:
		var index: int = get_part(weapon.parts, slot)
		if index == 0:
			continue
		var part: Node3D = models.find_child(slot + str(index))
		part.owner = null
		part.reparent(model, false)
		part.position = places[slot]
		if slot == "barrel":
			part.scale = Vector3.ONE * weapon.muzzle_size
	models.free()
