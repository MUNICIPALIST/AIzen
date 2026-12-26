class_name PhraseBook
extends Translation
## Переводит надписи на английский в момент показа. Весь остальной код и сеть
## работают с русским текстом, поэтому игроки с разными языками играют вместе.
## Сами переводы лежат в EnglishTexts.
##
## Готовая надпись «Волна 3 из 7» ищется по записи «Волна %d из %d». Если целой
## записи нет, строку делим на части и переводим знакомые слова внутри неё.

const RUSSIAN: String = "ru"
const ENGLISH: String = "en"
## Сколько готовых переводов держим в памяти.
## Знаки по краям, которые к словам не относятся.
const EDGES: String = " \n·→—:,★☆●○✓✕•"
## Сколько кусков подряд пробуем найти одной записью.
const LONGEST_RUN: int = 12
const CACHE_LIMIT: int = 1500

static var _book: PhraseBook

## Надпись без чисел -> перевод. Есть и варианты БОЛЬШИМИ буквами.
var _phrases: Dictionary[String, String] = {}
## Записи с метками: правило поиска, перевод по кускам и кусок для быстрой проверки.
var _templates: Array[Array] = []
## Фразы от длинной к короткой: ими переводим куски.
var _parts: Array[String] = []
var _cache: Dictionary[String, String] = {}
var _cyrillic := RegEx.create_from_string("[а-яёА-ЯЁ]")
var _marks := RegEx.create_from_string("%[\\d.]*[dsf%]")
var _breaks := RegEx.create_from_string("\\n|\\s{3,}|\\s+[·→]\\s+|\\[/?[a-z][^\\]]*\\]|(?<=»),\\s+")


## Включает язык. По-русски словарь не нужен: надписи уже русские.
static func set_language(language: String) -> void:
	if _book == null:
		_book = PhraseBook.new()
		_book.locale = ENGLISH
		_book._learn()
	TranslationServer.remove_translation(_book)
	if language == ENGLISH:
		TranslationServer.add_translation(_book)
	TranslationServer.set_locale(language)


static func is_english() -> bool:
	return TranslationServer.get_locale().begins_with(ENGLISH)


## Язык для первого запуска: русский тем, у кого Windows на близком языке.
static func guess_language() -> String:
	return RUSSIAN if OS.get_locale_language() in ["ru", "uk", "be", "kk"] else ENGLISH


## Английский вариант, даже если на экране русский: нужен диктору.
static func to_english(text: String) -> String:
	return _book.translate_text(text) if _book else text


func _get_message(source: StringName, _context: StringName) -> StringName:
	return StringName(translate_text(String(source)))


func translate_text(text: String) -> String:
	if _cyrillic.search(text) == null:
		return text
	if _cache.has(text):
		return _cache[text]
	if _cache.size() > CACHE_LIMIT:
		_cache.clear()
	var result: String = _translate(text)
	_cache[text] = result
	return result


func _learn() -> void:
	for key: String in EnglishTexts.TEXTS:
		var value: String = EnglishTexts.TEXTS[key]
		if _marks.search(key):
			_add_template(key, value)
			# Отступ в начале записи может отрезаться вместе с соседней надписью.
			var bare: String = key.lstrip(EDGES).rstrip(EDGES)
			if bare != key and _cyrillic.search(bare):
				_add_template(bare, value.lstrip(EDGES).rstrip(EDGES))
			# Код иногда переводит сам шаблон, а числа ставит потом.
			_phrases[key] = value
			continue
		_phrases[key] = value
		_phrases.get_or_add(key.strip_edges(), value.strip_edges())
		_phrases.get_or_add(key.to_upper(), value.to_upper())
		_phrases.get_or_add(key.left(1).to_upper() + key.substr(1), value.left(1).to_upper() + value.substr(1))
	_templates.sort_custom(func(a: Array, b: Array) -> bool: return a[3] > b[3])
	for key: String in _phrases:
		if key.length() > 1 and not key.contains("\n") and _marks.search(key) == null:
			_parts.append(key)
	_parts.sort_custom(func(a: String, b: String) -> bool: return a.length() > b.length())


func _add_template(key: String, value: String) -> void:
	var pattern: String = "^"
	var longest: String = ""
	var size: int = 0
	var from: int = 0
	for mark: RegExMatch in _marks.search_all(key) + [null]:
		var piece: String = key.substr(from, (mark.get_start() if mark else key.length()) - from)
		pattern += _escape(piece)
		size += piece.length()
		longest = piece if piece.length() > longest.length() else longest
		if mark:
			from = mark.get_end()
			match mark.get_string().right(1):
				"%":
					pattern += "%"
				"s":
					# Название в кавычках кончается на первой же закрывающей.
					pattern += "([^\\n»]*?)" if key.substr(from, 1) == "»" else "([^\\n]*?)"
				_:
					pattern += "(-?[\\d.]+)"
	_templates.append([RegEx.create_from_string(pattern + "\\z"), value, longest, size])


func _escape(text: String) -> String:
	var result: String = ""
	for letter: String in text:
		result += "\\" + letter if letter in "\\^$.|?*+()[]{}" else letter
	return result


func _translate(text: String) -> String:
	var whole: String = _find_whole(text)
	if whole:
		return whole
	# Надпись собрана из нескольких записей. Режем её на куски и с каждого места
	# берём самую длинную запись, которая подходит целиком.
	var pieces: Array[String] = _split(text)
	if pieces.size() == 1:
		# Русским могло остаться имя игрока: тогда годится и такая запись.
		var close: String = _find_whole(text, false)
		return close if close else _replace_parts(text)
	var result: String = ""
	var at: int = 0
	while at < pieces.size():
		if _cyrillic.search(pieces[at]) == null:
			result += pieces[at]
			at += 1
			continue
		var found: String = ""
		var end: int = mini(at + LONGEST_RUN, pieces.size())
		while end > at:
			found = _find_whole("".join(pieces.slice(at, end)))
			if found:
				break
			end -= 1
		if found:
			result += found
			at = end
		else:
			result += translate_text(pieces[at])
			at += 1
	return result


## Куски надписи и то, что стоит между ними: переносы, точки, цвет.
func _split(text: String) -> Array[String]:
	var pieces: Array[String] = []
	var from: int = 0
	for cut: RegExMatch in _breaks.search_all(text):
		if cut.get_start() > from:
			pieces.append(text.substr(from, cut.get_start() - from))
		pieces.append(cut.get_string())
		from = cut.get_end()
	if from < text.length():
		pieces.append(text.substr(from))
	return pieces


## Перевод одной записью. Если такой нет, пробуем без знаков по краям.
## is_strict: запись, после которой остались русские буквы, не подходит.
func _find_whole(text: String, is_strict: bool = true) -> String:
	if _phrases.has(text):
		return _phrases[text]
	for template: Array in _templates:
		if not text.contains(template[2]):
			continue
		var found: RegExMatch = template[0].search(text)
		if found:
			var made: String = _fill(template[1], found)
			if not is_strict or _cyrillic.search(made) == null:
				return made
	var bare: String = text.lstrip(EDGES)
	var left: String = text.left(text.length() - bare.length())
	var right: String = bare.substr(bare.rstrip(EDGES).length())
	bare = bare.rstrip(EDGES)
	if bare.is_empty() or bare == text:
		return ""
	var inside: String = _find_whole(bare, is_strict)
	return left + inside + right if inside else ""


## Ставит найденные числа и слова на места меток. Слова тоже переводим.
func _fill(value: String, found: RegExMatch) -> String:
	var result: String = ""
	var from: int = 0
	var index: int = 1
	for mark: RegExMatch in _marks.search_all(value):
		result += value.substr(from, mark.get_start() - from)
		from = mark.get_end()
		if mark.get_string() == "%%":
			result += "%"
		else:
			result += translate_text(found.get_string(index))
			index += 1
	return result + value.substr(from)


func _replace_parts(text: String) -> String:
	for part: String in _parts:
		var at: int = text.find(part)
		while at >= 0:
			var end: int = at + part.length()
			# Только целые слова: «Бой» внутри «Бойца» не трогаем.
			var is_whole: bool = not _is_letter(text, at - 1, part.left(1)) and not _is_letter(text, end, part.right(1))
			if is_whole:
				text = text.left(at) + _phrases[part] + text.substr(end)
				end = at + _phrases[part].length()
			at = text.find(part, end)
		if _cyrillic.search(text) == null:
			break
	return text


func _is_letter(text: String, index: int, edge: String) -> bool:
	return index >= 0 and index < text.length() and _cyrillic.search(edge) != null and _cyrillic.search(text[index]) != null
