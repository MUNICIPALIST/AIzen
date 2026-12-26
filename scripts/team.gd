class_name Team
extends RefCounted
## Команды. В обороне игроки — синие, а мобы — красные.
## В режимах «Две базы» и «Четыре базы» у каждой стороны свои герои, башни и армия.

const BLUE: int = 0
const RED: int = 1
const NAMES: Array[String] = ["Синие", "Красные", "Зелёные", "Жёлтые"]
const COLORS: Array[Color] = [Color(0.3, 0.7, 1.0), Color(1.0, 0.32, 0.22), Color(0.35, 0.95, 0.4), Color(1.0, 0.78, 0.2)]
## Одно попадание по герою отнимает не больше: у него всего 10 здоровья.
const MAX_HERO_HIT: int = 5


## На сколько повёрнута сторона команды вокруг середины карты.
## Синие всегда на юге, остальные стоят по кругу.
static func get_turn(team: int) -> float:
	return TAU * team / Network.get_team_count()


## Команда узла. У хитбокса робота спрашиваем самого робота. Минус один — ничей.
static func of(node: Object) -> int:
	if "robot" in node:
		node = node.robot
	return node.team if "team" in node else -1


## Свой ли это. Выстрелы армии пролетают сквозь своих.
static func is_friend(node: Object, team: int) -> bool:
	return Network.is_bases and of(node) == team


## Команда игрока за этим компьютером.
static func get_local(tree: SceneTree) -> int:
	var hero: Player = Player.find_local(tree)
	return hero.team if hero else BLUE


## Луч, который не замечает своих. mask — какие слои проверять.
## with_heroes: свои герои тоже не мешают.
static func cast_ray(world: World3D, from: Vector3, to: Vector3, mask: int, exclude: Array[RID], team: int, with_heroes: bool = true) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(from, to, mask, exclude)
	var hit: Dictionary = world.direct_space_state.intersect_ray(query)
	if not Network.is_bases:
		return _stop_at_dome(from, to, team, hit)
	var skipped: Array[RID] = exclude.duplicate()
	while hit and is_friend(hit.collider, team) and (with_heroes or not hit.collider is Player):
		skipped.append(hit.rid)
		query.exclude = skipped
		hit = world.direct_space_state.intersect_ray(query)
	return _stop_at_dome(from, to, team, hit)


## Чужой энергокупол по пути ближе всего остального? Тогда луч останавливает он.
static func _stop_at_dome(from: Vector3, to: Vector3, team: int, hit: Dictionary) -> Dictionary:
	var end: Vector3 = hit.position if hit else to
	var dome: Dictionary = EnergyDome.find_hit(Engine.get_main_loop(), from, end, team)
	return dome if dome else hit


## Взрыв в режиме «Две базы»: ранит чужих героев и постройки.
## Мобов взрывы считают сами, как и в обороне.
static func hurt_others(tree: SceneTree, point: Vector3, radius: float, team: int, hero_damage: int, tower_damage: int, core_damage: int) -> void:
	if not Network.is_bases:
		return
	EnergyDome.take_blast(tree, point, radius, team, maxi(tower_damage, core_damage))
	for hero: Player in tree.get_nodes_in_group("player"):
		if hero.team != team and hero.health.is_alive() and hero.get_aim_point().distance_to(point) < radius and not EnergyDome.is_covered(tree, point, hero.get_aim_point(), team):
			hero.take_damage(mini(hero_damage, MAX_HERO_HIT), Player.Source.SHOT, "Взрыв")
	for structure: Structure in tree.get_nodes_in_group("turrets") + tree.get_nodes_in_group("core"):
		var damage: int = core_damage if structure.is_in_group("core") else tower_damage
		if damage > 0 and structure.team != team and structure.health.is_alive() and structure.global_position.distance_to(point) < radius + structure.radius and not EnergyDome.is_covered(tree, point, structure.get_aim_point(), team):
			structure.hit_by_player(damage)


## Взрыв от моба: ранит чужих героев и башни в любом режиме. Зовёт сервер.
static func hurt_by_mob(tree: SceneTree, point: Vector3, radius: float, team: int, damage: int, title: String) -> void:
	EnergyDome.take_blast(tree, point, radius, team, damage)
	for hero: Player in tree.get_nodes_in_group("player"):
		if hero.team != team and hero.health.is_alive() and hero.global_position.distance_to(point) < radius and not EnergyDome.is_covered(tree, point, hero.get_aim_point(), team):
			hero.take_damage(damage, Player.Source.SHOT, title)
	for structure: Structure in tree.get_nodes_in_group("turrets") + tree.get_nodes_in_group("core"):
		if structure.team != team and structure.health.is_alive() and structure.global_position.distance_to(point) < radius + structure.radius and not EnergyDome.is_covered(tree, point, structure.get_aim_point(), team):
			structure.take_robot_damage(damage)


## Светящееся кольцо цвета команды под мобом или башней.
static func add_ring(node: Node3D, team: int, radius: float) -> void:
	add_glow_ring(node, COLORS[team], radius)


static func add_glow_ring(node: Node3D, color: Color, radius: float) -> void:
	if Network.mode == Network.Mode.SERVER:
		return
	var mesh := TorusMesh.new()
	mesh.inner_radius = radius
	mesh.outer_radius = radius + 0.13
	mesh.rings = 24
	mesh.ring_segments = 4
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = color
	material.set_meta(Toaster.KEEP, true)
	var ring := MeshInstance3D.new()
	ring.mesh = mesh
	ring.material_override = material
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.position.y = 0.08
	node.add_child(ring)
