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
const PROTOCOL: String = "0.22.0"
## Наш сервер в интернете: сюда подключаемся и отсюда берём обновления.
const SERVER_ADDRESS: String = "56.228.131.45"
const DEFAULT_PORT: int = 7777
const LEVEL: String = "res://scenes/levels/test_level.tscn"
## Режим обороны: в одиночку и по сети.
const DEFENSE_LEVEL: String = "res://scenes/defense/defense_level.tscn"
## Две базы: команда против команды.
const BASES_LEVEL: String = "res://scenes/defense/two_bases_level.tscn"
const MENU: String = "res://scenes/ui/main_menu.tscn"

static var mode: Mode = Mode.SOLO
## Играем в оборону или в старые волны на арене. По сети обычно оборона.
static var is_defense: bool = true
## Режим «Две базы». Он построен на обороне, поэтому is_defense тоже true.
static var is_bases: bool = false
## За кого хотим играть по сети: 0 — синие, 1 — красные, −1 — всё равно.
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


## Версия самой игры, по ней работает автообновление.
static func get_version() -> String:
	return ProjectSettings.get_setting("application/config/version", "")


static func open_level(tree: SceneTree) -> void:
	is_bases = is_bases and is_defense
	var path: String = BASES_LEVEL if is_bases else (DEFENSE_LEVEL if is_defense else LEVEL)
	var level: Node = (load(path) as PackedScene).instantiate()
	if is_online():
		# В сетевой игре героев создаёт сервер, готовый нам не нужен.
		level.get_node("Player").free()
	if mode == Mode.SERVER:
		# Картинка и музыка серверу не нужны.
		for unused: String in ["HUD", "GameMenu", "Decor", "Music", "Wind", "Snowfall", "Commander", "Arsenal", "SkillsMenu", "BaseMenu", "Workbench", "ArmyPanel", "ProgressTracker"]:
			if level.has_node(unused):
				level.get_node(unused).free()
	_replace_scene(tree, level)


## Пустой сервер переходит в другой режим: первый вошедший выбирает, во что играть.
static func switch_server(tree: SceneTree, bases: bool) -> void:
	tree.root.multiplayer.multiplayer_peer.close()
	tree.root.multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	is_bases = bases
	open_level(tree)


static func open_defense(tree: SceneTree, bases: bool = false) -> void:
	mode = Mode.SOLO
	message = ""
	is_defense = true
	is_bases = bases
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
