extends Button
## Карточка режима в главном меню. Всё о режиме написано в её настройках,
## поэтому новый режим добавляют ещё одной карточкой в main_menu.tscn.

## Имя режима: по нему меню понимает, что запускать.
@export var mode: String = ""
@export var title: String = ""
@export var subtitle: String = ""
@export_multiline var description: String = ""
@export var picture: Texture2D
## Можно ли играть с друзьями на сервере.
@export var has_online: bool = true


func _ready() -> void:
	$Title.text = title
	$Subtitle.text = subtitle
	$Picture.texture = picture
