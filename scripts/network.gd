class_name Network
extends RefCounted
## Общие сведения о сетевой игре: какой сейчас режим и куда подключаемся.
## Узла в сцене не нужно, обращайся прямо так: Network.is_host().

enum Mode {
	SOLO, ## Один игрок, без сети.
	CLIENT, ## Игрок, подключённый к серверу.
	SERVER, ## Сервер без картинки. Сам не играет.
}

const MAX_PLAYERS: int = 4
## Версия сетевых правил, у сервера и игроков должна совпадать. Меняй её, только
## если изменилось то, что передаётся по сети: тогда нужно обновить и сервер.
const PROTOCOL: String = "0.28.0"
## Наш сервер в интернете: сюда подключаемся и отсюда берём обновления.
const SERVER_ADDRESS: String = "56.228.131.45"
const DEFAULT_PORT: int = 7777
const LEVEL: String = "res://scenes/levels/test_level.tscn"
## Режим обороны: в одиночку и по сети.
const DEFENSE_LEVEL: String = "res://scenes/defense/defense_level.tscn"
## Две базы: команда против команды.
const BASES_LEVEL: String = "res://scenes/defense/two_bases_level.tscn"
## Четыре базы: каждый сам за себя.
const FOUR_LEVEL: String = "res://scenes/defense/four_bases_level.tscn"
## Плотина: та же оборона, но в каньоне.
const DAM_LEVEL: String = "res://scenes/defense/dam_level.tscn"
## Все режимы: название, уровень, можно ли по сети и есть ли враждующие команды.
const KINDS: Dictionary[String, Dictionary] = {
	"defense": {"title": "Оборона базы", "level": DEFENSE_LEVEL, "is_online": true, "is_versus": false, "teams": 1},
	"dam": {"title": "Плотина", "level": DAM_LEVEL, "is_online": true, "is_versus": false, "teams": 1},
	"bases": {"title": "Две базы", "level": BASES_LEVEL, "is_online": true, "is_versus": true, "teams": 2},
	"four": {"title": "Четыре базы", "level": FOUR_LEVEL, "is_online": true, "is_versus": true, "teams": 4},
	"arena": {"title": "Арена", "level": LEVEL, "is_online": false, "is_versus": false, "teams": 1},
}
## Наши серверы для окна «Серверы»: адрес, порт, название и показывать ли,
## только когда отвечает.
const SERVERS: Array[Array] = [
	[SERVER_ADDRESS, DEFAULT_PORT, "Стокгольм 1", false],
	[SERVER_ADDRESS, DEFAULT_PORT + 1, "Стокгольм 2", true],
]
const MENU: String = "res://scenes/ui/main_menu.tscn"

static var mode: Mode = Mode.SOLO
## Играем в оборону или в старые волны на арене. По сети обычно оборона.
static var is_defense: bool = true
## Режим «Две базы». Он построен на обороне, поэтому is_defense тоже true.
static var is_bases: bool = false
## Режим «Четыре базы». Он построен на «Двух базах», поэтому is_bases тоже true.
static var is_four: bool = false
## Карта «Плотина». Правила те же, что в обороне.
static var is_dam: bool = false
## За кого хотим играть по сети: номер команды, −1 — всё равно.
static var wished_team: int = -1
static var address: String = SERVER_ADDRESS
static var port: int = DEFAULT_PORT
## С какого адреса сервер принимает игроков. Звёздочка — с любого.
static var bind_address: String = "*"
## Что показать в главном меню, например почему оборвалась игра.
static var message: String = ""


static func is_online() -> bool:
	return mode != Mode.SOLO


## Здесь ли решается, что происходит с роботами и здоровьем.
## Верно для сервера и для одиночной игры.
static func is_host() -> bool:
	return mode != Mode.CLIENT


static func get_kind() -> String:
	if not is_defense:
		return "arena"
	return "four" if is_bases and is_four else ("bases" if is_bases else ("dam" if is_dam else "defense"))


static func set_kind(kind: String) -> void:
	is_defense = kind != "arena"
	is_bases = KINDS[kind].is_versus
	is_four = kind == "four"
	is_dam = kind == "dam"


## Карта круглая и большая: оборона и «Четыре базы». У «Двух баз» она длинная.
static func is_round() -> bool:
	return not is_bases or is_four


## От середины карты до края, в метрах.
static func get_map_radius() -> float:
	return 58.0 if not is_round() else 115.0 if is_four else 125.0 if is_dam else 180.0


## Сколько команд воюет.
static func get_team_count() -> int:
	return 4 if is_bases and is_four else 2


## Версия самой игры, по ней работает автообновление.
static func get_version() -> String:
	return ProjectSettings.get_setting("application/config/version", "")


static func open_level(tree: SceneTree) -> void:
	set_kind(get_kind())
	var level: Node = (load(KINDS[get_kind()].level) as PackedScene).instantiate()
	if is_online():
		# В сетевой игре героев создаёт сервер, готовый нам не нужен.
		level.get_node("Player").free()
	if mode == Mode.SERVER:
		# Картинка и музыка серверу не нужны.
		for unused: String in ["HUD", "GameMenu", "Decor", "Music", "SkyLife", "Wind", "Snowfall", "Commander", "Arsenal", "SkillsMenu", "BaseMenu", "Workbench", "ArmyPanel", "ProgressTracker"]:
			if level.has_node(unused):
				level.get_node(unused).free()
	_replace_scene(tree, level)


## Пустой сервер переходит в другой режим: первый вошедший выбирает, во что играть.
static func switch_server(tree: SceneTree, kind: String) -> void:
	tree.root.multiplayer.multiplayer_peer.close()
	tree.root.multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	set_kind(kind)
	open_level(tree)


static func open_defense(tree: SceneTree, bases: bool = false) -> void:
	mode = Mode.SOLO
	message = ""
	set_kind("bases" if bases else "defense")
	open_level(tree)


static func open_menu(tree: SceneTree, reason: String = "") -> void:
	message = reason
	if is_online():
		tree.root.multiplayer.multiplayer_peer.close()
		tree.root.multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	mode = Mode.SOLO
	tree.paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_replace_scene(tree, (load(MENU) as PackedScene).instantiate())


static func _replace_scene(tree: SceneTree, scene: Node) -> void:
	# Старую сцену убираем сразу: у всех игроков узлы должны лежать
	# по одинаковым путям, а две сцены с одним именем это сломают.
	if tree.current_scene:
		tree.current_scene.free()
	tree.root.add_child(scene)
	tree.current_scene = scene
