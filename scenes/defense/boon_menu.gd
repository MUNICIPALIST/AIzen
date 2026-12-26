class_name BoonMenu
extends CanvasLayer
## После каждой волны предлагает герою три усиления. Мышь не нужна:
## F1, F2 или F3 берут карту, и бой при этом не останавливается.

const KEYS: Array[Key] = [KEY_F1, KEY_F2, KEY_F3]

@export var waves: DefenseWaves

var offer: Array[String] = []

var _hero: Player
## После какой волны уже предлагали и сколько выборов ещё ждут.
var _offered: int = 0
var _waiting: int = 0


func _ready() -> void:
	hide()
	add_to_group(BattleSave.GROUP)
	waves.match_restarted.connect(_reset)
	var hero: Player = Player.find_local(get_tree())
	if hero:
		watch(hero)


## В сетевой игре герой появляется не сразу и сам зовёт этот метод.
func watch(hero: Player) -> void:
	_hero = hero


func get_save() -> Dictionary:
	# Сохраняемся в тот же миг, когда волна отбита: выбор ещё не предложили.
	var is_new: bool = waves.wave > _offered and waves.is_preparing()
	return {"owned": _hero.boons.owned, "waiting": _waiting + int(is_new)}


func load_save(state: Dictionary) -> void:
	_offered = waves.wave
	_waiting = state.waiting
	for id: String in state.owned:
		if HeroBoons.BOONS.has(id):
			_hero.boons.owned[id] = state.owned[id]
	_hero.boons.changed.emit()
	if _waiting > 0:
		_deal()


func _process(_delta: float) -> void:
	if _hero == null:
		return
	if waves.wave > _offered and waves.is_preparing():
		_offered = waves.wave
		_waiting += 1
		if offer.is_empty():
			_deal()
	# В режиме командира справа список башен: карточки сдвигаем, чтобы не мешали.
	offset = Vector2(-62, 74) if not _hero.is_controlled() and _hero.health.is_alive() else Vector2.ZERO
	visible = not offer.is_empty() and waves.outcome == WaveManager.Outcome.NONE and not ArmyPanel.is_window_open(get_tree())


func _unhandled_key_input(event: InputEvent) -> void:
	if not visible or not event.is_pressed() or event.is_echo():
		return
	var index: int = KEYS.find((event as InputEventKey).physical_keycode)
	if index >= 0 and index < offer.size():
		get_viewport().set_input_as_handled()
		take(index)


func take(index: int) -> void:
	var id: String = offer[index]
	_hero.boons.add(id)
	_waiting -= 1
	offer.clear()
	$TakeSound.play()
	get_tree().call_group("hud", "show_news", "Усиление: %s" % HeroBoons.BOONS[id][0], Color(0.75, 0.65, 1.0))
	if _waiting > 0:
		_deal()


func _deal() -> void:
	offer = _hero.boons.offer()
	if offer.is_empty():
		_waiting = 0
		return
	for i in %Cards.get_child_count():
		var card: Control = %Cards.get_child(i)
		card.visible = i < offer.size()
		if card.visible:
			var boon: Array = HeroBoons.BOONS[offer[i]]
			card.get_node("Title").text = boon[0]
			card.get_node("Text").text = boon[1]
			card.get_node("Key").text = "F%d" % (i + 1) + ("   ступень %d" % (_hero.boons.get_count(offer[i]) + 1) if _hero.boons.get_count(offer[i]) else "")
	# Карты выезжают снизу, чтобы их заметили.
	%Cards.modulate.a = 0.0
	create_tween().tween_property(%Cards, "modulate:a", 1.0, 0.35)
	$OfferSound.play()


func _reset() -> void:
	# Бесконечные волны — тот же бой: усиления остаются.
	if waves.is_endless:
		return
	offer.clear()
	_offered = 0
	_waiting = 0
	if _hero:
		_hero.boons.clear()
