extends CanvasLayer
## Показывает здоровье героя и красную вспышку при уроне.

@onready var _health_bar: ProgressBar = $HealthBar
@onready var _damage_flash: ColorRect = $DamageFlash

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
