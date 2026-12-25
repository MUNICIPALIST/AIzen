class_name Nickname
extends RefCounted
## Ник игрока: чистим то, что ввели или прислали по сети.

const MAX_LENGTH: int = 16


## Убирает переносы и невидимые знаки, лишние пробелы и обрезает длинное.
static func clean(text: String) -> String:
	var result: String = ""
	for symbol: String in text.left(200):
		# Невидимые знаки, которые меняют направление текста, тоже ни к чему.
		var code: int = symbol.unicode_at(0)
		if code < 32 or code == 127 or (code >= 0x200B and code <= 0x200F) or (code >= 0x202A and code <= 0x202E) or (code >= 0x2060 and code <= 0x206F):
			continue
		result += symbol
	return result.strip_edges().left(MAX_LENGTH).strip_edges()
