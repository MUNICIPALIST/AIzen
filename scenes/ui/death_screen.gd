class_name DeathScreen
extends Control
## Экран смерти: кто сбил, сколько ждать и что герой успел за эту жизнь.
## Появляется сам, когда герой упал, и уходит, когда он вернулся.

const TIPS: Array[String] = [
	"Попадание в голову уничтожает почти любого врага сразу.",
	"Ляг на Z: пушка почти не дрожит, и в тебя труднее попасть.",
	"Присядь на Ctrl за ящиком: робот потеряет цель.",
	"На верстаке (F) можно поменять прицел, ствол и батарею.",
	"Взрывная бочка заберёт с собой всю толпу.",
	"Ремонтная станция лечит, если постоять рядом.",
	"С дробовиком подходи ближе: издалека он слабый.",
]

var _hero: Player
var _waves: WaveManager
var _time: float = 0.0
var _power: float = 0.0
var _kills: int = 0
var _heads: int = 0
var _hits: int = 0

@onready var _shade: ShaderMaterial = ($Shade as ColorRect).material


func _ready() -> void:
	hide()
	set_process(false)
	_waves = get_tree().get_first_node_in_group("wave_manager")


func watch(hero: Player) -> void:
	_hero = hero
	hero.health.died.connect(_open)
	hero.health.revived.connect(_close)
	hero.hit_confirmed.connect(_count_hit)


func _count_hit(is_kill: bool, is_head: bool) -> void:
	_hits += 1
	_kills += int(is_kill)
	_heads += int(is_head)


func _open() -> void:
	_time = 0.0
	_power = 0.0
	%Tip.text = "Совет: " + TIPS.pick_random()
	%Kills.text = str(_kills)
	%Heads.text = str(_heads)
	%Hits.text = str(_hits)
	set_process(true)


func _close() -> void:
	hide()
	set_process(false)
	_kills = 0
	_heads = 0
	_hits = 0


func _process(delta: float) -> void:
	# Товарищ, на которого смотрели, мог выйти из игры.
	if not is_instance_valid(_hero):
		_close()
		return
	_time += delta
	_power = move_toward(_power, 1.0, delta * 1.6)
	_shade.set_shader_parameter("power", _power)
	var is_over: bool = _waves != null and _waves.outcome != WaveManager.Outcome.NONE
	# В режиме командира и после конца боя этот экран мешал бы.
	visible = _hero.get_camera().current and not is_over
	%Content.modulate.a = smoothstep(0.25, 0.8, _time)
	%Title.scale = Vector2.ONE * lerpf(1.35, 1.0, smoothstep(0.2, 0.6, _time))
	%Title.pivot_offset = %Title.size / 2.0
	%Killer.text = _hero.killer if _hero.killer else "Опасное место"
	_show_wait()


## Полоса до возвращения. На старой арене ждать нужно новой волны.
func _show_wait() -> void:
	var total: float = _waves.get_respawn_time(_hero) if _waves is DefenseWaves else 0.0
	%Bar.visible = total > 0.0
	if total > 0.0:
		var left: float = maxf(total - _time, 0.0)
		%Bar.value = _time / total
		%Wait.text = "Вернёшься через %d" % ceili(left) if left > 0.0 else "Возвращаемся…"
	else:
		%Wait.text = "Вернёшься с новой волной" if Network.is_online() else ""
