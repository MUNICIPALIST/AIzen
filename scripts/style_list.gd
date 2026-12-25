class_name StyleList
extends RefCounted
## Названия стилей карты. Отдельно от MapStyle, чтобы меню не загружало
## вместе с ними все модели.

enum { SNOW, WAR, DESERT, FOREST, VOLCANO, ALIEN, CHANGING }

const TITLES: Array[String] = ["Снежная база", "Военная база", "Красная пустыня", "Затерянный лес", "Вулкан", "Чужая планета", "Меняется в бою"]
const SHORT_TITLES: Array[String] = ["Снег", "База", "Пустыня", "Лес", "Вулкан", "Планета", "Меняется"]
