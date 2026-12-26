class_name Updater
extends Node
## Автообновление готовой игры. Спрашивает у сервера последнюю версию,
## скачивает её, проверяет и заменяет ею файл игры.
##
## Сведения о версии подписаны закрытым ключом, который есть только у автора.
## Здесь лежит открытый ключ: им можно проверить подпись, но не подделать.

## Нашлась новая версия, начинаем скачивать.
signal update_found(version: String)
## Обновлять нечего, или не получилось. Во втором случае есть причина.
signal finished(problem: String)

const DEFAULT_URL: String = "https://aizen.jeanark.dev/"
## Запасной адрес того же сервера, если сайт не ответил. Подделать обновление
## нельзя и здесь: сведения о версии подписаны.
const SPARE_URL: String = "http://" + Network.SERVER_ADDRESS + "/"
const PUBLIC_KEY: String = """-----BEGIN PUBLIC KEY-----
MIIBojANBgkqhkiG9w0BAQEFAAOCAY8AMIIBigKCAYEAo1/WWZnT65DbL5qafz8I
unUicwPFQAeNAD7iJCuDM6Js82LwIg1CV/i1MnNqw3LTb58YiWGoHhGQ0OSWQKSd
z22Uh0vbolMtw1ORZV8i3ZOu4gSq1FgYjhLiZhrkkMZDlu/KDvOYhSKWdcyvK6iV
tSibN++jbuU43A4+6b5Ybib98PNzuXglVqC/j3e1ywq0oSWkU4rpz6r1w0u2JAg/
lOu0JBzAzjJ7B/XpGDYu1T135Ef0G5teUmwio4LJNNN6dWd2hDZg7aoho5mVX+l/
kF8LLQbrNg7tDikZ9n3X+fC1GvfLSGTCcfRyrTY4QTlOmXclPlk+WVbmfP86iEWE
dTmitQiJG3lm7WX4Tt7oTWJ2OoJMQYuMst+1hJeV7Qdek6VP03R8XxBuMXIrtMWa
yhuSHPICewX2H2ARib9W5zNcNJS+MQe/+473N9uGDy/2ONg3iX9g2MbVn0ID0SM3
d8ORCsJk2mVW4MtHeB7vVaf+XP+orOQcLmPNYV3geoqpAgMBAAE=
-----END PUBLIC KEY-----
"""
const CHECK_TIMEOUT: float = 5.0
## Больше этого файл обновления быть не может, в байтах.
## Если столько секунд ничего не приходит, считаем, что связь оборвалась.
const STALL_TIMEOUT: float = 15.0
## Сколько раз пробуем скачать, если связь обрывается.
const ATTEMPTS: int = 3
const MAX_SIZE: int = 1024 * 1024 * 1024
## С этим ключом игра запускается после обновления и второй раз не проверяет.
const UPDATED_ARGUMENT: String = "--updated"

var url: String = DEFAULT_URL

var _request: HTTPRequest
var _download_size: int = 0
var _received: int = 0
var _stall_time: float = 0.0


## Обновлять можно только собранную игру для Windows, но не запуск из редактора.
static func is_supported() -> bool:
	return OS.has_feature("template") and OS.has_feature("windows")


## Убирает файлы прошлого обновления.
static func clean_up() -> void:
	for suffix: String in [".old", ".new", ".download"]:
		var path: String = OS.get_executable_path() + suffix
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)


func _process(delta: float) -> void:
	if not is_instance_valid(_request) or _request.download_file.is_empty():
		return
	var received: int = _request.get_downloaded_bytes()
	_stall_time = 0.0 if received != _received else _stall_time + delta
	_received = received
	if _stall_time > STALL_TIMEOUT:
		_stall_time = 0.0
		_request.cancel_request()
		_request.request_completed.emit(HTTPRequest.RESULT_TIMEOUT, 0, PackedStringArray(), PackedByteArray())


func run() -> void:
	var info: Dictionary = await _load_info()
	if info.is_empty() and url == DEFAULT_URL:
		url = SPARE_URL
		info = await _load_info()
	if info.is_empty() or not _is_newer(info.version, Network.get_version()):
		finished.emit("")
		return
	print("Обновление: скачиваем версию ", info.version)
	update_found.emit(info.version)
	var path: String = OS.get_executable_path() + ".download"
	_download_size = int(info.size)
	var is_downloaded: bool = false
	for attempt in ATTEMPTS:
		is_downloaded = await _fetch(url + String(info.file), 0.0, path)
		if is_downloaded:
			break
	if not is_downloaded:
		DirAccess.remove_absolute(path)
		finished.emit("Не удалось скачать обновление")
		return
	print("Обновление: скачано, проверяем и ставим")
	var problem: String = _install(path, info)
	if problem.is_empty():
		OS.create_process(OS.get_executable_path(), ["--", UPDATED_ARGUMENT])
		get_tree().quit()
	else:
		clean_up()
		finished.emit(problem)


## Какая часть уже скачана, от 0 до 1.
func get_progress() -> float:
	if _download_size == 0 or not is_instance_valid(_request):
		return 0.0
	return clampf(float(_request.get_downloaded_bytes()) / _download_size, 0.0, 1.0)


## Скачивает сведения о версии. Если подпись неверна, возвращает пустой словарь.
func _load_info() -> Dictionary:
	var body: Variant = await _fetch(url + "latest.json", CHECK_TIMEOUT)
	if not body is PackedByteArray:
		return {}
	var envelope: Variant = JSON.parse_string((body as PackedByteArray).get_string_from_utf8())
	if not envelope is Dictionary or not envelope.get("info") is String or not envelope.get("signature") is String:
		return {}
	var text: String = envelope.info
	var key := CryptoKey.new()
	if key.load_from_string(PUBLIC_KEY, true) != OK:
		return {}
	var signature: PackedByteArray = Marshalls.base64_to_raw(envelope.signature)
	if not Crypto.new().verify(HashingContext.HASH_SHA256, text.sha256_buffer(), signature, key):
		push_warning("Обновление: неверная подпись")
		return {}
	var info: Variant = JSON.parse_string(text)
	return info if info is Dictionary else {}


## Скачивает в память или, если задан path, в файл. При неудаче вернёт false.
func _fetch(address: String, time_limit: float, path: String = "") -> Variant:
	_request = HTTPRequest.new()
	_request.timeout = time_limit
	_request.max_redirects = 0
	# Отдельный поток не включаем: при обрыве связи его нельзя остановить,
	# и игра зависает. Вместо этого берём за кадр кусок побольше.
	_request.download_chunk_size = 1024 * 1024
	_request.download_file = path
	_request.body_size_limit = MAX_SIZE if path else 65536
	add_child(_request)
	if _request.request(address) != OK:
		return false
	var response: Array = await _request.request_completed
	# Ждём кадр, пока узел удалится и закроет файл: иначе Windows его не отдаст.
	_request.queue_free()
	await get_tree().process_frame
	print("Обновление: %s, итог %d, код %d" % [address.get_file(), response[0], response[1]])
	if response[0] != HTTPRequest.RESULT_SUCCESS or response[1] != 200:
		return false
	return true if path else response[3]


## Проверяет скачанный файл и ставит его на место игры.
## Возвращает причину неудачи или пустую строку.
func _install(path: String, info: Dictionary) -> String:
	if FileAccess.get_sha256(path) != info.sha256:
		return "Файл обновления повреждён"
	var packed: PackedByteArray = FileAccess.get_file_as_bytes(path)
	var game: PackedByteArray = packed.decompress(int(info.game_size), FileAccess.COMPRESSION_GZIP)
	if game.size() != int(info.game_size):
		return "Не удалось распаковать обновление"

	var current: String = OS.get_executable_path()
	var file: FileAccess = FileAccess.open(current + ".new", FileAccess.WRITE)
	if file == null or not file.store_buffer(game):
		return "Не удалось записать обновление. Хватает ли места на диске?"
	file.close()
	# Запущенный файл Windows не даёт удалить, но позволяет переименовать.
	if DirAccess.rename_absolute(current, current + ".old") != OK:
		return "Не удалось заменить файл игры"
	if DirAccess.rename_absolute(current + ".new", current) != OK:
		DirAccess.rename_absolute(current + ".old", current)
		return "Не удалось заменить файл игры"
	DirAccess.remove_absolute(path)
	return ""


## Сравнивает версии по частям: 0.10.0 новее, чем 0.9.0.
static func _is_newer(version: String, than: String) -> bool:
	var a: PackedStringArray = version.split(".")
	var b: PackedStringArray = than.split(".")
	for i in maxi(a.size(), b.size()):
		var left: int = a[i].to_int() if i < a.size() else 0
		var right: int = b[i].to_int() if i < b.size() else 0
		if left != right:
			return left > right
	return false
