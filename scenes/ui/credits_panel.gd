class_name CreditsPanel
extends Control
## Экран «Авторы». Лицензия CC-BY требует назвать авторов моделей и звуков
## в самой игре. Полный список с изменениями — в CREDITS.md.


func _ready() -> void:
	hide()
	%BackButton.pressed.connect(hide)
	%Text.meta_clicked.connect(func(link: Variant) -> void: OS.shell_open(str(link)))


func _input(event: InputEvent) -> void:
	if is_visible_in_tree() and event.is_action_pressed("ui_cancel"):
		hide()
		get_viewport().set_input_as_handled()
