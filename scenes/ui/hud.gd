extends CanvasLayer
## Показывает здоровье, волну, очки и красную вспышку при уроне.

@onready var _health_bar: ProgressBar = $HealthBar
@onready var _damage_flash: ColorRect = $Back/DamageFlash
@onready var _wave_label: Label = $WaveLabel
@onready var _score_label: Label = $ScoreLabel
@onready var _announcement: Label = $Announcement

## Столько секунд между убийствами, чтобы они считались подряд.
const CHAIN_TIME: float = 2.5
const CHAIN_WORDS: Array[String] = ["", "", "Двойное убийство", "Тройное убийство", "Серия", "Серия"]

var _hero: Player
## «X — добить» рядом с врагом, которого можно добить.
var _finish_label := Label.new()
var _chain: int = 0
var _hit_streak: int = 0
var _last_hit: float = 0.0
var _last_kill: float = -10.0
var _rewards: Array[String] = []
var _news_tween: Tween
var _last_threat: float = -10.0
var _last_health: int
var _flash_tween: Tween
var _announce_tween: Tween


func _ready() -> void:
	_finish_label.text = "X — добить"
	_finish_label.add_theme_font_size_override("font_size", 20)
	_finish_label.add_theme_constant_override("outline_size", 8)
	_finish_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_finish_label.modulate = Color(1.0, 0.8, 0.25)
	_finish_label.hide()
	$Back.add_child(_finish_label)
	HudLayout.bind("base", [$Back/WavePanel, $WaveLabel])
	HudLayout.bind("money", [$Back/ScorePanel, $ScoreLabel])
	HudLayout.bind("weapon", [$Back/WeaponPanel, $Crosshair/AmmoLabel])
	HudLayout.bind("health", [$HealthPanel, $HealthBar])
	# В «Двух базах» под нашей базой ещё и чужая.
	if Network.is_bases:
		$Back/WavePanel.offset_bottom = 130.0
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
	$DeathScreen.watch(player)
	_last_health = player.health.current
	_health_bar.max_value = player.health.maximum
	_health_bar.value = _last_health
	# Подписываемся на сигналы: герой ничего не знает об экране,
	# он просто сообщает, что здоровье изменилось.
	player.health.changed.connect(_on_health_changed)
	player.hit_confirmed.connect(_on_hit_confirmed)
	player.threat_felt.connect(_on_threat_felt)
	_show_health(player.health.current, player.health.maximum)
	if Network.is_online():
		player.health.revived.connect(_announce.bind("Снова в бою!"))
		_announce("Приготовься!")


## Сколько осталось зарядов. Мало — цифры краснеют.
func _process(_delta: float) -> void:
	if not is_instance_valid(_hero):
		return
	_show_prey()
	var arsenal: Arsenal = get_tree().get_first_node_in_group("arsenal")
	$Back/WeaponPanel.visible = arsenal != null and arsenal.is_bar_visible() and _hero.vehicle == null
	var ammo: int = _hero.gun.get_ammo()
	var magazine: int = _hero.gun.get_magazine()
	var label: Label = $Crosshair/AmmoLabel
	label.visible = _hero.health.is_alive() and _hero.vehicle == null and _hero.is_controlled()
	# Подробный экран выше: в нём ещё и клавиши.
	var top: float = -226.0 if HudLayout.is_full else -124.0
	label.offset_top = top
	label.offset_bottom = top + 56.0
	$Back/WeaponPanel.offset_top = top
	$Back/WeaponPanel.offset_left = -330.0 if HudLayout.is_full else -260.0
	if arsenal:
		_score_label.visible = HudLayout.is_full and not Network.is_bases
		$Back/ScorePanel.offset_bottom = 90.0 if _score_label.visible or Network.is_bases else 54.0
	label.text = "Перезарядка" if _hero.gun.is_reloading() else "%d / %d" % [ammo, magazine]
	label.modulate = Color(1.0, 0.4, 0.3) if ammo <= magazine / 4 and not _hero.gun.is_reloading() else Color.WHITE


func _show_prey() -> void:
	var prey: Robot = null
	if _hero.is_inside_tree() and _hero.health.is_alive() and _hero.is_controlled() and _hero.vehicle == null and _hero.moves.kind != HeroMoves.Kind.FINISH:
		prey = _hero.moves.find_prey()
	_finish_label.visible = prey != null
	if prey:
		var point: Vector2 = _hero.get_camera().unproject_position(prey.get_aim_point() + Vector3.UP * 0.5)
		_finish_label.position = point - _finish_label.size * Vector2(0.5, 1.0)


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
	_show_health(current, maximum)
	if current < _last_health:
		_flash()
		_guess_threat()
		$HurtSound.play()
	_last_health = current


func _show_health(current: int, maximum: int) -> void:
	var part: float = float(current) / maxi(maximum, 1)
	var label: Label = $HealthPanel/HealthLabel
	label.text = "%d / %d" % [current, maximum]
	var is_low: bool = part <= 0.35
	label.modulate = Color(1.0, 0.4, 0.3) if is_low else Color.WHITE
	$HealthPanel.accent = Color(1.0, 0.25, 0.15) if is_low else Color(0.33, 0.8, 1.0)
	var look: ShaderMaterial = _damage_flash.material
	look.set_shader_parameter("danger", clampf((0.35 - part) / 0.35, 0.0, 1.0) if current > 0 else 0.0)


## Дуга у прицела с той стороны, откуда прилетело.
func _on_threat_felt(from: Vector3) -> void:
	_last_threat = Time.get_ticks_msec() * 0.001
	$Crosshair.show_threat(from)


## Кто ударил, неизвестно (например, по сети): показываем на ближайшего врага.
func _guess_threat() -> void:
	if Time.get_ticks_msec() * 0.001 - _last_threat < 0.4 or not is_instance_valid(_hero):
		return
	var nearest: Robot = null
	for robot: Robot in get_tree().get_nodes_in_group("enemies"):
		if robot.team != _hero.team and robot.health.is_alive() and (nearest == null or robot.global_position.distance_squared_to(_hero.global_position) < nearest.global_position.distance_squared_to(_hero.global_position)):
			nearest = robot
	if nearest and nearest.global_position.distance_to(_hero.global_position) < 20.0:
		$Crosshair.show_threat(nearest.global_position)


## Короткая новость под прицелом: серия убийств, груз, усиление.
func show_news(text: String, color: Color = Color.WHITE) -> void:
	var label: Label = $News
	label.text = text
	label.modulate = color
	label.pivot_offset = label.size * 0.5
	label.scale = Vector2.ONE * 1.35
	if _news_tween:
		_news_tween.kill()
	_news_tween = create_tween()
	_news_tween.tween_property(label, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_news_tween.tween_interval(1.1)
	_news_tween.tween_property(label, "modulate:a", 0.0, 0.4)


## Награда между боями: новый уровень или задание. Своя строка, чтобы её
## не перебивали новости боя. Несколько наград ждут очереди.
func show_reward(text: String) -> void:
	_rewards.append(text)
	if _rewards.size() > 1:
		return
	var label: Label = $Reward
	while _rewards:
		label.text = _rewards[0]
		var tween: Tween = create_tween()
		tween.tween_property(label, "modulate:a", 1.0, 0.25)
		tween.tween_interval(2.6)
		tween.tween_property(label, "modulate:a", 0.0, 0.4)
		await tween.finished
		_rewards.pop_front()


func _count_chain() -> void:
	var now: float = Time.get_ticks_msec() * 0.001
	_chain = _chain + 1 if now - _last_kill < CHAIN_TIME else 1
	_last_kill = now
	if _chain >= 2:
		show_news("%s ×%d" % [CHAIN_WORDS[mini(_chain, CHAIN_WORDS.size() - 1)], _chain], Color(1.0, 0.75, 0.25).lerp(Color(1.0, 0.25, 0.1), minf(_chain / 6.0, 1.0)))


func _on_hit_confirmed(is_kill: bool, is_head: bool) -> void:
	if is_kill:
		_count_chain()
	$Crosshair.show_hit(is_kill, is_head)
	if is_head:
		(($HeadKillSound if is_kill else $HeadSound) as AudioStreamPlayer).play()
	elif is_kill:
		$KillSound.play()
	else:
		# Попадания подряд звучат всё выше: слышно, что очередь ложится в цель.
		var now: float = Time.get_ticks_msec() * 0.001
		_hit_streak = mini(_hit_streak + 1, 9) if now - _last_hit < 0.6 else 0
		_last_hit = now
		$HitSound.pitch_scale = 1.0 + _hit_streak * 0.04
		$HitSound.play()


func _flash() -> void:
	if _flash_tween:
		_flash_tween.kill()
	_damage_flash.color.a = 0.6
	_flash_tween = create_tween()
	_flash_tween.tween_property(_damage_flash, "color:a", 0.0, 0.35)


func _on_wave_started(number: int, total: int) -> void:
	var waves: WaveManager = get_tree().get_first_node_in_group("wave_manager")
	_wave_label.text = "Волна %d" % number if waves.is_endless else "Волна %d из %d" % [number, total]
	if total == 0:
		# В «Двух базах» волн нет, только отряды.
		_wave_label.text = "Отряд %d" % number
		return
	var twist: Dictionary = WaveTwist.KINDS[waves.twist] if waves is DefenseWaves else {}
	if twist.get("title"):
		_wave_label.text = "%s  ·  %s" % [tr(_wave_label.text), tr(twist.title)]
		show_news(twist.hint, twist.color)
	_announce("Волна %d" % number + (": %s" % twist.title if twist.get("title") else ""))
	$WaveSound.play()


## Бой продолжен из сохранения.
func show_resumed(number: int) -> void:
	_wave_label.text = "Подготовка"
	_announce("Бой продолжен: волна %d" % number)


func _on_match_restarted() -> void:
	var waves: WaveManager = get_tree().get_first_node_in_group("wave_manager")
	if waves.is_endless:
		_announce("Бесконечные волны!")
		return
	_wave_label.text = "Подготовка"
	_announce("Новый бой!")


func _on_score_changed(score: int) -> void:
	_score_label.text = "Очки: %d" % score


## Крупная надпись, которая сама плавно исчезает.
func _announce(text: String) -> void:
	show_status(text)
	_announce_tween = create_tween()
	_announce_tween.tween_interval(1.2)
	_announce_tween.tween_property(_announcement, "modulate:a", 0.0, 0.6)
