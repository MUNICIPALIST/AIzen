class_name Attachments
extends RefCounted
## Обвесы: прицел, ствол, рукоять, батарея и планка. Здесь их цены,
## что они меняют в оружии и где стоят. Ноль в любом месте — пусто.

const SLOTS: Array[String] = ["optic", "barrel", "grip", "cell", "side"]
const SLOT_TITLES: Dictionary[String, String] = {
	"optic": "Прицел", "barrel": "Ствол", "grip": "Рукоять", "cell": "Батарея", "side": "Планка",
}
## Числа — множители: 0.8 — на 20% меньше. zoom — кратность прицела.
const PARTS: Dictionary[String, Array] = {
	"optic": [
		{"title": "×1 Точка", "price": 0, "zoom": 1.0, "hint": "Быстрый и открытый: видно всё вокруг."},
		{"title": "×1.5 Голограф", "price": 30, "zoom": 1.5, "hint": "Широкое окно и кольцо: удобно на бегу."},
		{"title": "×2 Призма", "price": 40, "zoom": 2.0, "aim_time": 1.1, "hint": "На каждый день: средняя дальность."},
		{"title": "×3 Боевой", "price": 60, "zoom": 3.0, "aim_time": 1.2, "hint": "Для тех, кто стреляет с крыши или со стены."},
		{"title": "×4 Оптика", "price": 80, "zoom": 4.0, "aim_time": 1.35, "hint": "Далеко. Прицел чуть плывёт, Shift — задержать дыхание."},
		{"title": "×6 Дальний", "price": 105, "zoom": 6.0, "aim_time": 1.5, "hint": "Между ×4 и ×8: голову видно с другого края поля."},
		{"title": "×8 Снайперский", "price": 130, "zoom": 8.0, "aim_time": 1.7, "hint": "Через всю карту. Вблизи с ним трудно."},
	],
	"barrel": [
		{"title": "Компенсатор", "price": 80, "kick": 0.65, "spread": 1.15, "hint": "Гасит отдачу, но с бедра разброс больше."},
		{"title": "Тяжёлый ствол", "price": 120, "damage": 1.25, "falloff": 1.5, "aim_time": 1.25, "kick": 1.15, "hint": "Сильнее и дальше, но прицел поднимается медленнее."},
		{"title": "Глушитель", "price": 90, "is_silent": true, "kick": 0.85, "spread": 0.85, "damage": 0.9, "hint": "Тихий выстрел без вспышки. Урон чуть меньше."},
		{"title": "Дульный тормоз", "price": 90, "kick_side": 0.35, "kick": 0.8, "aim_time": 1.1, "hint": "Пушку почти не водит в стороны: для длинных очередей."},
		{"title": "Ускоритель", "price": 140, "falloff": 2.2, "damage": 1.4, "fire_interval": 1.2, "hint": "Каждый выстрел гораздо сильнее, но стреляешь реже."},
	],
	"grip": [
		{"title": "Прямая рукоять", "price": 70, "kick": 0.8, "kick_side": 0.6, "hint": "Пушку меньше водит в стороны."},
		{"title": "Угловая рукоять", "price": 70, "aim_time": 0.65, "move_spread": 0.6, "hint": "Быстрее целишься и точнее стреляешь на ходу."},
		{"title": "Сошки", "price": 85, "low": 0.45, "aim_time": 1.15, "hint": "Присядь (Ctrl) или ляг (Z): отдача и разброс вдвое меньше."},
		{"title": "Короткий упор", "price": 60, "spread": 0.6, "bloom": 0.8, "hint": "Точнее с бедра: для боя вплотную."},
	],
	"cell": [
		{"title": "Быстрая батарея", "price": 100, "fire_interval": 0.83, "kick": 1.15, "hint": "Стреляет чаще, но сильнее подбрасывает."},
		{"title": "Большая батарея", "price": 80, "magazine": 1.6, "reload_time": 1.2, "hint": "Больше зарядов, но дольше перезарядка."},
		{"title": "Лёгкая батарея", "price": 70, "reload_time": 0.6, "magazine": 0.85, "hint": "Перезарядка почти вдвое быстрее, зарядов чуть меньше."},
		{"title": "Перегретая батарея", "price": 130, "damage": 1.35, "magazine": 0.7, "kick": 1.2, "hint": "Больше урона, но магазин меньше и отдача сильнее."},
	],
	"side": [
		{"title": "Лазер", "price": 60, "has_pointer": true, "spread": 0.55, "hint": "Красная точка там, куда полетит выстрел. Точнее с бедра."},
		{"title": "Дальномер", "price": 50, "has_ranger": true, "sway": 0.4, "hint": "Показывает метры до цели, а сильная оптика почти не дрожит."},
		{"title": "Радиатор", "price": 80, "bloom": 0.45, "hint": "Ствол не перегревается: длинные очереди летят кучнее."},
	],
}
const MODELS: PackedScene = preload("res://assets/models/weapons/attachments.glb")
## Прицелы до ×3: через них смотрят вплотную, поэтому у них свои чёткие текстуры.
const SIGHTS: PackedScene = preload("res://assets/models/weapons/sights.glb")
## Сдвиги, на которые номер каждого обвеса лежит в общем числе.
const SHIFTS: Dictionary[String, int] = {"optic": 0, "barrel": 3, "grip": 6, "cell": 9, "side": 12}
const MASKS: Dictionary[String, int] = {"optic": 7, "barrel": 7, "grip": 7, "cell": 7, "side": 3}
## Высота оси прицела над планкой в моделях.
const SIGHT_HEIGHT: float = 0.075
## На сколько насадка удлиняет ствол.
const BARREL_LENGTHS: Array[float] = [0.0, 0.107, 0.213, 0.25, 0.1, 0.16]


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
		weapon.bloom *= part.get("bloom", 1.0)
		weapon.low_factor *= part.get("low", 1.0)
		weapon.sway_factor *= part.get("sway", 1.0)
		weapon.has_pointer = weapon.has_pointer or part.has("has_pointer")
		weapon.has_ranger = weapon.has_ranger or part.has("has_ranger")
		weapon.is_silent = weapon.is_silent or part.has("is_silent")
	weapon.barrel_extra = BARREL_LENGTHS[get_part(packed, "barrel")] * weapon.muzzle_size
	return weapon


## Ставит обвесы на модель пушки.
static func dress(model: Node3D, weapon: WeaponData) -> void:
	if weapon.parts == 0:
		return
	var models: Node = MODELS.instantiate()
	models.add_child(SIGHTS.instantiate())
	var places: Dictionary[String, Vector3] = {
		"optic": weapon.optic_mount, "barrel": weapon.barrel_tip, "grip": weapon.grip_mount,
		"cell": weapon.cell_mount, "side": weapon.side_mount,
	}
	for slot: String in SLOTS:
		var index: int = get_part(weapon.parts, slot)
		if index == 0:
			continue
		var part: Node3D = models.find_child(slot + str(index), true, false)
		part.owner = null
		part.reparent(model, false)
		part.position = places[slot]
		if slot == "barrel":
			part.scale = Vector3.ONE * weapon.muzzle_size
		elif slot == "side":
			# Стоит на верхней планке, а не сбоку: так его видно из глаз.
			part.rotation.z = PI / 2.0
		elif slot == "cell":
			# Батарея надета на магазин и вынимается вместе с ним.
			var magazine: Node3D = model.find_child("Mag")
			part.reparent(magazine, false)
			part.position -= magazine.position
	models.free()
