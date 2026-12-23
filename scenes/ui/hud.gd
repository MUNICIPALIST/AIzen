extends CanvasLayer
## Показывает здоровье, волну, очки и красную вспышку при уроне.

@onready var _health_bar: ProgressBar = $HealthBar
@onready var _damage_flash: ColorRect = $DamageFlash
@onready var _wave_label: Label = $WaveLabel
@onready var _score_label: Label = $ScoreLabel
@onready var _announcement: Label = $Announcement

var _last_health: int
var _flash_tween: Tween


func _ready() -> void:
	var player: Player = get_tree().get_first_node_in_group("player")
	if player == null:
		return
	_last_health = player.health.current
	_health_bar.max_value = player.health.maximum
	_health_bar.value = _last_health
	# Подписываемся на сигнал: герой ничего не знает об экране,
	# он просто сообщает, что здоровье изменилось.
	player.health.changed.connect(_on_health_changed)

	var waves: WaveManager = get_tree().get_first_node_in_group("wave_manager")
	if waves == null:
		return
	waves.wave_started.connect(_on_wave_started)
	waves.score_changed.connect(_on_score_changed)
	_announce("Приготовься!")


func _on_health_changed(current: int, maximum: int) -> void:
	_health_bar.max_value = maximum
	_health_bar.value = current
	if current < _last_health:
		_flash()
	_last_health = current


func _flash() -> void:
	if _flash_tween:
		_flash_tween.kill()
	_damage_flash.color.a = 0.3
	_flash_tween = create_tween()
	_flash_tween.tween_property(_damage_flash, "color:a", 0.0, 0.35)


func _on_wave_started(number: int, total: int) -> void:
	_wave_label.text = "Волна %d из %d" % [number, total]
	_announce("Волна %d" % number)


func _on_score_changed(score: int) -> void:
	_score_label.text = "Очки: %d" % score


## Крупная надпись, которая сама плавно исчезает.
func _announce(text: String) -> void:
	_announcement.text = text
	_announcement.modulate.a = 1.0
	var tween: Tween = create_tween()
	tween.tween_interval(1.2)
	tween.tween_property(_announcement, "modulate:a", 0.0, 0.6)
