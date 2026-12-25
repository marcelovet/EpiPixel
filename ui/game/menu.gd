class_name GameMenu
extends Control
## Menu do jogo: os quatro modos, com as listas de tutoriais e de missões.

signal tutorial_requested(index: int)
signal mission_requested(index: int)
signal comparator_requested
signal lab_requested
## Uma opção mudou (já está em `Settings`): as telas precisam ser refeitas.
signal options_changed

## Cada língua com o próprio nome.
const LANGUAGE_NAMES := {"pt_BR": "Português", "en": "English"}
## Largura de cada cartão: três colunas em 1280 px.
const WIDTH := 366.0

var _tutorial_buttons: Array[Button] = []
var _tutorials: Array[Tutorial] = []
var _mission_buttons: Array[Button] = []
var _missions: Array[Mission] = []
## Controles das opções, por nome.
var options := {}


func setup(tutorials: Array[Tutorial], missions: Array[Mission]) -> void:
	_tutorials = tutorials
	_missions = missions
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var box := GameUi.page(self)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 14)
	var title := GameUi.title("APP_TITLE", 44)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var subtitle := GameUi.text(tr("MENU_SUBTITLE"), 15)
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(subtitle)
	var columns := HBoxContainer.new()
	columns.alignment = BoxContainer.ALIGNMENT_CENTER
	columns.add_theme_constant_override("separation", 24)
	box.add_child(columns)
	var learn := _card(columns, "MENU_TUTORIALS", "MENU_TUTORIALS_DESC")
	for k in tutorials.size():
		var button := _button("", func() -> void: tutorial_requested.emit(k))
		button.tooltip_text = tr(tutorials[k].key("OBJECTIVE"))
		learn.add_child(button)
		_tutorial_buttons.append(button)
	var play := _card(columns, "MENU_MISSIONS", "MENU_MISSIONS_DESC")
	for k in missions.size():
		var button := _button("", func() -> void: mission_requested.emit(k))
		button.tooltip_text = tr(missions[k].key("GOAL")) % Fmt.num(missions[k].limit, 0)
		play.add_child(button)
		_mission_buttons.append(button)
	var explore := VBoxContainer.new()
	explore.add_theme_constant_override("separation", 14)
	columns.add_child(explore)
	_card(explore, "MENU_COMPARATOR", "MENU_COMPARATOR_DESC").add_child(
		_button(tr("MENU_OPEN"), func() -> void: comparator_requested.emit()))
	_card(explore, "MENU_LAB", "MENU_LAB_DESC").add_child(_button(tr("MENU_OPEN"), func() -> void: lab_requested.emit()))
	_build_options(box)
	refresh()


func _build_options(box: Control) -> void:
	var row := HFlowContainer.new()
	row.alignment = FlowContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("h_separation", 20)
	box.add_child(row)
	var names := Settings.LOCALES.map(func(code: String) -> String: return LANGUAGE_NAMES[code])
	_choice(row, "locale", "OPTIONS_LANGUAGE", names, Settings.LOCALES.find(Settings.locale),
		func(i: int) -> void: Settings.locale = Settings.LOCALES[i])
	var sizes := Settings.TEXT_SCALES.map(func(s: float) -> String: return Fmt.pct(s, 0))
	_choice(row, "text_scale", "OPTIONS_TEXT_SIZE", sizes, Settings.TEXT_SCALES.find(Settings.text_scale),
		func(i: int) -> void: Settings.text_scale = Settings.TEXT_SCALES[i])
	_check(row, "colorblind", "OPTIONS_COLORS", Settings.colorblind, func(on: bool) -> void: Settings.colorblind = on)
	_check(row, "less_motion", "OPTIONS_MOTION", Settings.less_motion, func(on: bool) -> void: Settings.less_motion = on)
	var keys := GameUi.text(tr("KEYS_HELP"), 12)
	keys.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	keys.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(keys)


func _choice(row: Control, name_: String, key: String, items: Array, selected: int, on_pick: Callable) -> void:
	var pair := HBoxContainer.new()
	pair.add_child(GameUi.text(tr(key), 14))
	var option := OptionButton.new()
	for item: String in items:
		option.add_item(item)
	option.select(selected)
	option.tooltip_text = tr(key + "_TIP")
	option.accessibility_name = tr(key)
	option.item_selected.connect(func(i: int) -> void:
		on_pick.call(i)
		options_changed.emit())
	pair.add_child(option)
	row.add_child(pair)
	options[name_] = option


func _check(row: Control, name_: String, key: String, on: bool, on_toggle: Callable) -> void:
	var check := CheckBox.new()
	check.text = tr(key)
	check.tooltip_text = tr(key + "_TIP")
	check.button_pressed = on
	check.toggled.connect(func(now: bool) -> void:
		on_toggle.call(now)
		options_changed.emit())
	row.add_child(check)
	options[name_] = check


func focus_first() -> void:
	GameUi.focus(_tutorial_buttons[0])


## Marca os tutoriais concluídos e as estrelas das missões.
func refresh() -> void:
	var done := Progress.done()
	for k in _tutorial_buttons.size():
		var t := _tutorials[k]
		_tutorial_buttons[k].text = "%d. %s%s" % [k + 1, tr(t.key("TITLE")), "  ✔" if done.has(t.id) else ""]
	for k in _mission_buttons.size():
		var stars := Progress.stars(_missions[k].id)
		_mission_buttons[k].text = "%d. %s%s" % [k + 1, tr(_missions[k].key("TITLE")), "  " + MissionPlay.stars_text(stars) if stars >= 0 else ""]


func _card(parent: Control, title_key: String, text_key: String) -> VBoxContainer:
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.12, 0.13, 0.17)
	style.set_content_margin_all(14)
	style.set_corner_radius_all(4)
	panel.add_theme_stylebox_override("panel", style)
	parent.add_child(panel)
	var box := VBoxContainer.new()
	box.custom_minimum_size.x = WIDTH
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)
	box.add_child(GameUi.title(title_key, 18))
	var text := GameUi.text(tr(text_key), 13)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.custom_minimum_size.x = WIDTH
	box.add_child(text)
	return box


func _button(text: String, on_press: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	if on_press.is_valid():
		button.pressed.connect(on_press)
	return button
