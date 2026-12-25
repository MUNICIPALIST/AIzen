class_name StyleList
extends RefCounted
## Названия стилей карты. Отдельно от MapStyle, чтобы меню не загружало
## вместе с ними все модели.

enum { SNOW, WAR, DESERT, CITY, CHANGING }

const TITLES: Array[String] = ["Снежная база", "Военная база", "Красная пустыня", "Ночной город", "Меняется в бою"]
const SHORT_TITLES: Array[String] = ["Снег", "База", "Пустыня", "Город", "Меняется"]
