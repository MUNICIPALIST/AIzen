extends Button
## Режим в главном меню: крупное название, под ним пояснение. Всё о режиме
## написано в настройках карточки, поэтому новый режим добавляют ещё одной
## карточкой в main_menu.tscn.

## Насколько выбранное название отъезжает вправо, давая место косой черте.
const SHIFT: float = 22.0
const DIM := Color(1.0, 1.0, 1.0, 0.42)
const HOT := Color(1.0, 1.0, 1.0, 0.8)

## Имя режима: по нему меню понимает, что запускать.
@export var mode: String = ""
@export var title: String = ""
@export var subtitle: String = ""
@export_multiline var description: String = ""
@export var picture: Texture2D
## Можно ли играть с друзьями на сервере.
@export var has_online: bool = true

## 0 — обычная карточка, 1 — выбранная.
var _on: float = 0.0


func _ready() -> void:
	$Title.text = title
	$Subtitle.text = subtitle
	_on = float(button_pressed)
	_place()


func _process(delta: float) -> void:
	var was: float = _on
	_on = move_toward(_on, float(button_pressed), delta * 6.0)
	if _on != was or is_hovered() != (self_modulate.r < 1.0):
		_place()


func _place() -> void:
	# Пометка «мышь здесь», чтобы не перекрашивать каждый кадр. Сама кнопка пустая.
	self_modulate.r = 0.99 if is_hovered() else 1.0
	var part: float = ease(_on, 0.4)
	$Title.position.x = SHIFT * part
	$Subtitle.position.x = SHIFT * part
	$Title.modulate = (HOT if is_hovered() else DIM).lerp(Color.WHITE, part)
	$Subtitle.modulate = Color(1.0, 1.0, 1.0, lerpf(0.34, 0.75, part))
	queue_redraw()


## Косая черта из логотипа рядом с выбранным режимом.
func _draw() -> void:
	if _on <= 0.0:
		return
	var high: float = 24.0 * ease(_on, 0.4)
	var bottom := Vector2(0.0, 28.0)
	var lean := Vector2(high * BrandLogo.SLANT, -high)
	draw_colored_polygon(PackedVector2Array([bottom, bottom + lean, bottom + lean + Vector2(6.0, 0.0), bottom + Vector2(6.0, 0.0)]), Color.WHITE)
