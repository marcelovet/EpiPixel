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
## Desenhados, porque estes símbolos faltam nas fontes. Cada peça: [barra ou seta, x inicial, x final], em 0–1.
enum Icon { RESTART, PLAY, PAUSE, STEP }
const ICONS := [
	[["bar", 0.05, 0.2], ["arrow", 0.95, 0.25]],
	[["arrow", 0.15, 0.95]],
	[["bar", 0.15, 0.4], ["bar", 0.6, 0.85]],
	[["arrow", 0.05, 0.75], ["bar", 0.8, 0.95]],
]
const DAYS_PER_SECOND := 5.0

var _icons: Array[Texture2D] = []
var _play: Button
var _timeline: HSlider
var _time_label: Label


func _ready() -> void:
	for icon: Array in ICONS:
		_icons.append(_draw_icon(icon))
	var restart := _button(Icon.RESTART, "TIME_RESTART")
	restart.pressed.connect(func() -> void: restart_pressed.emit())
	_play = _button(Icon.PLAY, "TIME_PLAY")
	_play.toggle_mode = true
	_play.toggled.connect(_on_play)
	var step := _button(Icon.STEP, "TIME_STEP")
	step.pressed.connect(func() -> void: step_pressed.emit())
	var speed := OptionButton.new()
	speed.tooltip_text = tr("TIME_SPEED_TIP")
	speed.accessibility_name = speed.tooltip_text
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
	_timeline.accessibility_name = tr("CHART_X")
	_timeline.value_changed.connect(func(v: float) -> void: scrubbed.emit(v))
	add_child(_timeline)
	_time_label = Label.new()
	_time_label.custom_minimum_size.x = 120.0 * Settings.text_scale
	add_child(_time_label)


## Espaço toca e pausa; ponto avança um dia. O botão em foco usa o espaço e não
## consome o evento: aqui ele precisa ser ignorado.
func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo or not is_visible_in_tree():
		return
	match key.keycode:
		KEY_SPACE:
			if get_viewport().gui_get_focus_owner() is BaseButton:
				return
			_play.button_pressed = not _play.button_pressed
		KEY_PERIOD, KEY_KP_PERIOD:
			step_pressed.emit()
		_:
			return
	get_viewport().set_input_as_handled()


func focus_play() -> void:
	GameUi.focus(_play)


## A linha do tempo só mostra o dia (missões: ninguém volta nem salta no tempo).
func lock_timeline() -> void:
	_timeline.editable = false
	_timeline.tooltip_text = ""


func _button(icon: Icon, tip_key: String) -> Button:
	var b := Button.new()
	b.icon = _icons[icon]
	b.accessibility_name = tr(tip_key)
	b.tooltip_text = tr(tip_key)
	b.custom_minimum_size = Vector2(36, 0)
	add_child(b)
	return b


static func _draw_icon(parts: Array) -> Texture2D:
	var side := Settings.font(14)
	var img := Image.create_empty(side, side, false, Image.FORMAT_RGBA8)
	for y in side:
		for x in side:
			var u := (x + 0.5) / side
			var v := absf((y + 0.5) / side - 0.5) * 2.0
			for part: Array in parts:
				var from: float = part[1]
				var to: float = part[2]
				var along := (u - from) / (to - from)
				if along >= 0.0 and along <= 1.0 and v <= (0.9 if part[0] == "bar" else 1.0 - along):
					img.set_pixel(x, y, Color.WHITE)
	return ImageTexture.create_from_image(img)


func _on_play(on: bool) -> void:
	set_playing(on)
	play_toggled.emit(on)


func set_playing(on: bool) -> void:
	_play.set_pressed_no_signal(on)
	_play.icon = _icons[Icon.PAUSE if on else Icon.PLAY]
	_play.tooltip_text = tr("TIME_PAUSE") if on else tr("TIME_PLAY")
	_play.accessibility_name = _play.tooltip_text


## `show_hour`: acrescenta a hora do dia (mapas com lugares).
func set_time(time: float, t_max: float, show_hour: bool = false) -> void:
	_timeline.max_value = t_max
	_timeline.set_value_no_signal(time)
	_time_label.text = tr("TIME_T") % Fmt.num(time, 1)
	if show_hour:
		_time_label.text = tr("TIME_T_HOUR") % [Fmt.num(floorf(time + 1e-6), 0), int(fposmod(time + 1e-6, 1.0) * 24.0)]
