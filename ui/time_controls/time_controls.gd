class_name TimeControls
extends HBoxContainer
## Controles de tempo: reiniciar, reproduzir/pausar, avançar um dia,
## velocidade (0,25×–16×) e linha do tempo. 1× = DAYS_PER_SECOND dias por segundo.

signal restart_pressed
signal play_toggled(playing: bool)
signal step_pressed
signal speed_changed(speed: float)
signal scrubbed(time: float)

const SPEEDS := [0.25, 0.5, 1.0, 2.0, 4.0, 8.0, 16.0]
const DEFAULT_SPEED_INDEX := 2
const DAYS_PER_SECOND := 5.0

var _play: Button
var _timeline: HSlider
var _time_label: Label


func _ready() -> void:
	var restart := _button("⏮", "TIME_RESTART")
	restart.pressed.connect(func() -> void: restart_pressed.emit())
	_play = _button("▶", "TIME_PLAY")
	_play.toggle_mode = true
	_play.toggled.connect(_on_play)
	var step := _button("⏭", "TIME_STEP")
	step.pressed.connect(func() -> void: step_pressed.emit())
	var speed := OptionButton.new()
	speed.tooltip_text = tr("TIME_SPEED_TIP")
	for s in SPEEDS:
		speed.add_item(Fmt.num(s, 2 if s < 1.0 else 0) + "×")
	speed.select(DEFAULT_SPEED_INDEX)
	speed.item_selected.connect(func(i: int) -> void: speed_changed.emit(SPEEDS[i]))
	add_child(speed)
	_timeline = HSlider.new()
	_timeline.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_timeline.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_timeline.step = 0.0
	_timeline.tooltip_text = tr("TIME_TIMELINE_TIP")
	_timeline.value_changed.connect(func(v: float) -> void: scrubbed.emit(v))
	add_child(_timeline)
	_time_label = Label.new()
	_time_label.custom_minimum_size.x = 120
	add_child(_time_label)


## A linha do tempo só mostra o dia (missões: ninguém volta nem salta no tempo).
func lock_timeline() -> void:
	_timeline.editable = false
	_timeline.tooltip_text = ""


func _button(text: String, tip_key: String) -> Button:
	var b := Button.new()
	b.text = text
	b.tooltip_text = tr(tip_key)
	b.custom_minimum_size = Vector2(36, 0)
	add_child(b)
	return b


func _on_play(on: bool) -> void:
	_play.text = "⏸" if on else "▶"
	_play.tooltip_text = tr("TIME_PAUSE") if on else tr("TIME_PLAY")
	play_toggled.emit(on)


func set_playing(on: bool) -> void:
	_play.set_pressed_no_signal(on)
	_play.text = "⏸" if on else "▶"


## `show_hour`: acrescenta a hora do dia (mapas com lugares).
func set_time(time: float, t_max: float, show_hour: bool = false) -> void:
	_timeline.max_value = t_max
	_timeline.set_value_no_signal(time)
	_time_label.text = tr("TIME_T") % Fmt.num(time, 1)
	if show_hour:
		_time_label.text = tr("TIME_T_HOUR") % [Fmt.num(floorf(time + 1e-6), 0), int(fposmod(time + 1e-6, 1.0) * 24.0)]
