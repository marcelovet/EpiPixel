extends Control
## Cena principal do MVP determinístico (Fase 1). Único ponto que liga o
## núcleo (`core/`) aos componentes de interface (`ui/`).
## Cada mudança de parâmetro recalcula a trajetória inteira; os controles de
## tempo movem um cursor que anima o diagrama e os indicadores instantâneos.

## Limite de passos de integração (custo por recálculo); Δt é aumentado se preciso.
const MAX_STEPS := 50000
const DEFAULT_MODEL := "sir"
## μ ao ligar a dinâmica vital (expectativa de vida 1/μ = 1000 dias).
const DEFAULT_MU := 0.001
const CHART_KEYS := ["CHART_COMPARTMENTS", "CHART_INCIDENCE", "CHART_RT"]
const PANEL_BG := Color(0.12, 0.13, 0.17)

var definition: ModelDefinition
var values: Dictionary = {}
var density: bool = false
var vital: bool = false
var reparam: bool = false
var chart_mode: int = 0
var model: CompiledModel
var recorder: Recorder
var summary: Dictionary = {}
var effective_dt: float = 0.1
var cursor_t: float = 0.0
var playing: bool = false
var speed: float = 1.0

var _paths := PackedStringArray()
var _flux_scale: float = 1.0
var _dirty: bool = false
var _model_select: OptionButton
var _transmission: OptionButton
var _vital_check: CheckBox
var _reparam_check: CheckBox
var _description: Label
var _params: ParameterPanel
var _warnings: Label
var _chart_tabs: TabBar
var _chart: LineChart
var _time: TimeControls
var _diagram: CompartmentDiagram
var _equations: EquationView
var _indicators: IndicatorsPanel


func _ready() -> void:
	_build_ui()
	_paths = ModelLoader.list_models()
	var default_index := 0
	for i in _paths.size():
		var def := ModelLoader.load_model(_paths[i])
		_model_select.add_item(tr(def.name_key) if def.error == "" else _paths[i].get_file())
		if def.id == DEFAULT_MODEL:
			default_index = i
	_model_select.select(default_index)
	select_model(default_index)


func model_count() -> int:
	return _paths.size()


func select_model(index: int) -> void:
	definition = ModelLoader.load_model(_paths[index])
	_model_select.select(index)
	values = definition.param_defaults()
	if density:
		_scale_transmission(1.0 / float(values["N"]))
	if vital:
		values["mu"] = DEFAULT_MU
	playing = false
	_time.set_playing(false)
	cursor_t = 0.0
	_description.text = tr(definition.description_key)
	_params.setup(definition, values, density, vital, reparam)
	recompute()


func set_density(on: bool) -> void:
	if on == density:
		return
	density = on
	_transmission.select(1 if on else 0)
	var n := float(values["N"])
	_scale_transmission(1.0 / n if on else n)
	_params.setup(definition, values, density, vital, reparam)
	recompute()


func set_vital(on: bool) -> void:
	vital = on
	_vital_check.set_pressed_no_signal(on)
	values["mu"] = DEFAULT_MU if on else 0.0
	_params.setup(definition, values, density, vital, reparam)
	recompute()


func set_reparam(on: bool) -> void:
	reparam = on
	_reparam_check.set_pressed_no_signal(on)
	_params.setup(definition, values, density, vital, reparam)
	recompute()


func set_chart_mode(mode: int) -> void:
	chart_mode = mode
	_chart_tabs.current_tab = mode
	_update_chart()


func set_cursor(time: float) -> void:
	cursor_t = clampf(time, 0.0, _t_end())
	_update_cursor()


func _scale_transmission(factor: float) -> void:
	for p in definition.parameters:
		if p.transmission:
			values[p.id] = float(values[p.id]) * factor


func recompute() -> void:
	var p := values.duplicate()
	if not vital:
		p["mu"] = 0.0
	var warnings := PackedStringArray()
	var t_max := float(p["t_max"])
	effective_dt = float(p["dt"])
	if t_max / effective_dt > MAX_STEPS:
		effective_dt = t_max / MAX_STEPS
		warnings.append(tr("WARN_STEPS") % [Fmt.num(effective_dt, 3), str(MAX_STEPS)])
	model = CompiledModel.new(definition, p, density)
	if model.error != "":
		warnings.append(tr("WARN_MODEL_ERROR") % model.error)
		_warnings.text = "\n".join(warnings)
		return
	recorder = OdeRK4.integrate(model, t_max, effective_dt)
	Summary.fill_rt(model, recorder)
	summary = Summary.compute(model, recorder)
	_flux_scale = 0.0
	for x in recorder.states:
		for f in model.transition_fluxes(x):
			_flux_scale = maxf(_flux_scale, f)
	var r0: float = summary["r0_ngm"]
	if r0 < 1.0:
		warnings.append(tr("WARN_R0_BELOW_1"))
	elif summary["rv"] < 1.0:
		warnings.append(tr("WARN_RV_BELOW_1"))
	if float(p["I0"]) > float(p["N"]):
		warnings.append(tr("WARN_I0_GT_N"))
	if recorder.clipped:
		warnings.append(tr("WARN_CLIPPED"))
	if density:
		warnings.append(tr("WARN_DENSITY"))
	if definition.has_parameter("epsilon") and summary["critical_coverage"] > 1.0:
		warnings.append(tr("WARN_PC_UNREACHABLE"))
	_warnings.text = "\n".join(warnings)
	_diagram.setup(definition, p, density)
	_equations.show_model(definition, p, density, model)
	_update_chart()
	cursor_t = minf(cursor_t, _t_end())
	_update_cursor()


func _t_end() -> float:
	if recorder == null or recorder.t.is_empty():
		return 0.0
	return recorder.t[recorder.t.size() - 1]


func _update_chart() -> void:
	if recorder == null:
		return
	var series: Array[Dictionary] = []
	var refs: Array[Dictionary] = []
	var y_label := ""
	match chart_mode:
		0:
			for ci in definition.compartments.size():
				var c := definition.compartments[ci]
				series.append({"name": tr(c.name_key), "color": c.color, "shape": c.shape, "values": recorder.totals[ci]})
				var endemic: Dictionary = summary.get("endemic", {})
				if endemic.has(c.id) and c.is_infectious():
					refs.append({"value": endemic[c.id], "color": c.color.lightened(0.3),
						"label": tr("CHART_ENDEMIC_REF") % c.id})
			y_label = tr("CHART_Y_INDIVIDUALS")
		1:
			var c := _first_infectious()
			series.append({"name": tr("CHART_INCIDENCE_SERIES"), "color": c.color, "shape": c.shape,
				"values": recorder.incidence})
			y_label = tr("CHART_Y_INCIDENCE")
		2:
			series.append({"name": "Rₜ", "color": Color(0.98, 0.84, 0.45), "shape": "diamond", "values": recorder.rt})
			refs.append({"value": 1.0, "color": Color(0.9, 0.4, 0.4), "label": tr("CHART_RT_THRESHOLD")})
			y_label = tr("CHART_Y_RT")
	_chart.set_data(recorder.t, series, refs, tr("CHART_X"), y_label)
	_chart.tooltip_text = tr(CHART_KEYS[chart_mode] + "_TIP")


func _first_infectious() -> CompartmentDef:
	for c in definition.compartments:
		if c.is_infectious():
			return c
	return definition.compartments[0]


func _update_cursor() -> void:
	if recorder == null or recorder.t.is_empty():
		return
	var idx := recorder.index_at(cursor_t)
	var x := recorder.states[idx]
	_diagram.set_state(model.transition_fluxes(x), _flux_scale, model.compartment_totals(x))
	_chart.set_cursor(cursor_t)
	_time.set_time(cursor_t, _t_end())
	_indicators.show_summary(summary, recorder.rt[idx], float(model.expression_vars()["N"]), definition)


func _process(delta: float) -> void:
	if _dirty:
		_dirty = false
		recompute()
	if playing:
		cursor_t += delta * speed * TimeControls.DAYS_PER_SECOND
		if cursor_t >= _t_end():
			cursor_t = _t_end()
			playing = false
			_time.set_playing(false)
		_update_cursor()


# --- Construção da interface -------------------------------------------------

func _build_ui() -> void:
	var theme_res := Theme.new()
	theme_res.default_font_size = 14
	theme = theme_res
	var bg := ColorRect.new()
	bg.color = Color(0.07, 0.075, 0.1)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 8)
	add_child(margin)
	var root := VBoxContainer.new()
	margin.add_child(root)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 14)
	root.add_child(top)
	var title := Label.new()
	title.text = tr("APP_TITLE")
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", Color(0.42, 0.75, 0.19))
	top.add_child(title)
	top.add_child(_label("UI_MODEL"))
	_model_select = OptionButton.new()
	_model_select.tooltip_text = tr("UI_MODEL_TIP")
	_model_select.item_selected.connect(select_model)
	top.add_child(_model_select)
	top.add_child(_label("UI_TRANSMISSION"))
	_transmission = OptionButton.new()
	_transmission.add_item(tr("UI_FREQUENCY"))
	_transmission.add_item(tr("UI_DENSITY"))
	_transmission.tooltip_text = tr("UI_TRANSMISSION_TIP")
	_transmission.item_selected.connect(func(i: int) -> void: set_density(i == 1))
	top.add_child(_transmission)
	_vital_check = CheckBox.new()
	_vital_check.text = tr("UI_VITAL")
	_vital_check.tooltip_text = tr("UI_VITAL_TIP")
	_vital_check.toggled.connect(set_vital)
	top.add_child(_vital_check)
	_reparam_check = CheckBox.new()
	_reparam_check.text = tr("UI_REPARAM")
	_reparam_check.tooltip_text = tr("UI_REPARAM_TIP")
	_reparam_check.toggled.connect(set_reparam)
	top.add_child(_reparam_check)

	_description = Label.new()
	_description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_description.add_theme_font_size_override("font_size", 13)
	_description.add_theme_color_override("font_color", Color(0.7, 0.73, 0.8))
	root.add_child(_description)

	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(body)

	var left := _panel(310)
	body.add_child(left)
	var left_box := VBoxContainer.new()
	left.add_child(left_box)
	left_box.add_child(_header("PANEL_PARAMETERS"))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left_box.add_child(scroll)
	_params = ParameterPanel.new()
	_params.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_params.values_changed.connect(func() -> void: _dirty = true)
	scroll.add_child(_params)
	_warnings = Label.new()
	_warnings.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_warnings.custom_minimum_size.x = 290
	_warnings.add_theme_font_size_override("font_size", 13)
	_warnings.add_theme_color_override("font_color", Color(0.96, 0.6, 0.3))
	left_box.add_child(_warnings)

	var center := VBoxContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(center)
	_chart_tabs = TabBar.new()
	for key in CHART_KEYS:
		_chart_tabs.add_tab(tr(key))
	_chart_tabs.tab_changed.connect(set_chart_mode)
	center.add_child(_chart_tabs)
	_chart = LineChart.new()
	_chart.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_chart.cursor_requested.connect(set_cursor)
	center.add_child(_chart)
	_time = TimeControls.new()
	center.add_child(_time)
	_time.restart_pressed.connect(func() -> void: set_cursor(0.0))
	_time.play_toggled.connect(func(on: bool) -> void:
		if on and cursor_t >= _t_end():
			cursor_t = 0.0
		playing = on)
	_time.step_pressed.connect(func() -> void: set_cursor(cursor_t + 1.0))
	_time.speed_changed.connect(func(s: float) -> void: speed = s)
	_time.scrubbed.connect(set_cursor)

	var right := _panel(410)
	body.add_child(right)
	var right_scroll := ScrollContainer.new()
	right_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right.add_child(right_scroll)
	var right_box := VBoxContainer.new()
	right_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_scroll.add_child(right_box)
	right_box.add_child(_header("PANEL_DIAGRAM"))
	_diagram = CompartmentDiagram.new()
	_diagram.custom_minimum_size = Vector2(390, 200)
	_diagram.tooltip_text = tr("DIAGRAM_TIP")
	right_box.add_child(_diagram)
	right_box.add_child(_header("PANEL_EQUATIONS"))
	_equations = EquationView.new()
	_equations.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_box.add_child(_equations)
	right_box.add_child(_header("PANEL_INDICATORS"))
	_indicators = IndicatorsPanel.new()
	right_box.add_child(_indicators)


func _panel(width: float) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = width
	var style := StyleBoxFlat.new()
	style.bg_color = PANEL_BG
	style.set_content_margin_all(8)
	style.set_corner_radius_all(4)
	panel.add_theme_stylebox_override("panel", style)
	return panel


func _label(key: String) -> Label:
	var l := Label.new()
	l.text = tr(key)
	return l


func _header(key: String) -> Label:
	var l := Label.new()
	l.text = tr(key)
	l.add_theme_font_size_override("font_size", 15)
	l.add_theme_color_override("font_color", Color(0.39, 0.61, 1.0))
	return l
