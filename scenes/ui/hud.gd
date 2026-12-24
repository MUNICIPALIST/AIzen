extends CanvasLayer
## Показывает здоровье, волну, очки и красную вспышку при уроне.

@onready var _health_bar: ProgressBar = $HealthBar
@onready var _damage_flash: ColorRect = $DamageFlash
@onready var _wave_label: Label = $WaveLabel
@onready var _score_label: Label = $ScoreLabel
@onready var _announcement: Label = $Announcement

var _hero: Player
var _last_health: int
var _flash_tween: Tween
var _announce_tween: Tween


func _ready() -> void:
	var player: Player = Player.find_local(get_tree())
	if player:
		watch(player)

	var waves: WaveManager = get_tree().get_first_node_in_group("wave_manager")
	if waves == null:
		return
	_score_label.visible = not Network.is_bases
	waves.wave_started.connect(_on_wave_started)
	waves.score_changed.connect(_on_score_changed)
	waves.match_restarted.connect(_on_match_restarted)
	waves.all_waves_cleared.connect($VictorySound.play)
	waves.team_defeated.connect($DefeatSound.play)
	if player:
		_announce("Приготовься!")


## Начинает показывать здоровье этого героя. В сетевой игре он появляется
## не сразу и сам зовёт этот метод.
func watch(player: Player) -> void:
	_hero = player
	$Crosshair.watch(player)
	_last_health = player.health.current
	_health_bar.max_value = player.health.maximum
	_health_bar.value = _last_health
	# Подписываемся на сигналы: герой ничего не знает об экране,
	# он просто сообщает, что здоровье изменилось.
	player.health.changed.connect(_on_health_changed)
	player.hit_confirmed.connect(_on_hit_confirmed)
	if Network.is_online():
		player.health.died.connect(show_status.bind("Тебя сбили! Скоро вернёшься" if Network.is_defense else "Тебя сбили! Вернёшься с новой волной"))
		player.health.revived.connect(_announce.bind("Снова в бою!"))
		_announce("Приготовься!")


## Сколько осталось зарядов. Мало — цифры краснеют.
func _process(_delta: float) -> void:
	if not is_instance_valid(_hero):
		return
	var ammo: int = _hero.gun.get_ammo()
	var magazine: int = _hero.get_weapon().magazine
	var label: Label = $Crosshair/AmmoLabel
	label.text = "Перезарядка" if _hero.gun.is_reloading() else "%d / %d" % [ammo, magazine]
	label.modulate = Color(1.0, 0.4, 0.3) if ammo <= magazine / 4 and not _hero.gun.is_reloading() else Color.WHITE


## Крупное предупреждение посреди боя.
func show_big(text: String) -> void:
	_announce(text)


## Надпись, которая остаётся на экране, пока её не сменит другая.
func show_status(text: String) -> void:
	if _announce_tween:
		_announce_tween.kill()
	_announcement.text = text
	_announcement.modulate.a = 1.0


## Враг ослепил нас: белый экран, который медленно проходит.
func dazzle() -> void:
	var white := ColorRect.new()
	white.color = Color(1.0, 1.0, 0.95)
	white.set_anchors_preset(Control.PRESET_FULL_RECT)
	white.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(white)
	var tween: Tween = white.create_tween()
	tween.tween_interval(1.0)
	tween.tween_property(white, "modulate:a", 0.0, 2.0)
	tween.tween_callback(white.queue_free)


func _on_health_changed(current: int, maximum: int) -> void:
	_health_bar.max_value = maximum
	_health_bar.value = current
	if current < _last_health:
		_flash()
		$HurtSound.play()
	_last_health = current


func _on_hit_confirmed(is_kill: bool, is_head: bool) -> void:
	$Crosshair.show_hit(is_kill, is_head)
	if is_head:
		(($HeadKillSound if is_kill else $HeadSound) as AudioStreamPlayer).play()
	elif is_kill:
		$KillSound.play()
	else:
		$HitSound.play()


func _flash() -> void:
	if _flash_tween:
		_flash_tween.kill()
	_damage_flash.color.a = 0.3
	_flash_tween = create_tween()
	_flash_tween.tween_property(_damage_flash, "color:a", 0.0, 0.35)


func _on_wave_started(number: int, total: int) -> void:
	var waves: WaveManager = get_tree().get_first_node_in_group("wave_manager")
	_wave_label.text = "Волна %d" % number if waves.is_endless else "Волна %d из %d" % [number, total]
	if total == 0:
		# В «Двух базах» волн нет, только отряды.
		_wave_label.text = "Отряд %d" % number
		return
	_announce("Волна %d" % number)
	$WaveSound.play()


func _on_match_restarted() -> void:
	var waves: WaveManager = get_tree().get_first_node_in_group("wave_manager")
	if waves.is_endless:
		_announce("Бесконечные волны!")
		return
	_wave_label.text = ""
	_announce("Новый бой!")


func _on_score_changed(score: int) -> void:
	_score_label.text = "Очки: %d" % score


## Крупная надпись, которая сама плавно исчезает.
func _announce(text: String) -> void:
	show_status(text)
	_announce_tween = create_tween()
	_announce_tween.tween_interval(1.2)
	_announce_tween.tween_property(_announcement, "modulate:a", 0.0, 0.6)
