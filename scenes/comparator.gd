class_name Comparator
extends Control
## Comparador: dois cenários que diferem em um único fator, com as mesmas seeds. B é sempre
## refeito a partir de A com o fator escolhido; trocar o fator desfaz o anterior.

signal menu_requested
signal lab_requested

const COLOR_A := Color("#5fcde4")
const COLOR_B := Color("#df7126")
const SHAPES := ["circle", "triangle"]
## Tempo de simulação por quadro, para as duas rodadas juntas (ms).
const FRAME_BUDGET_MS := 8.0
const UI_INTERVAL := 0.1
## Espera após a última mudança antes de recalcular B.
const DEBOUNCE := 0.25
const DEFAULT_REPLICAS := 20
## As três primeiras e a última (só com morte pela doença) vêm de ode_outcome e
## paired_differences, na ordem de OUTCOMES; COMPARE_EXTINCT, de early_extinct.
const ROWS := ["COMPARE_CASES", "COMPARE_PEAK", "COMPARE_PEAK_DAY", "COMPARE_EXTINCT", "COMPARE_DEATHS"]
const OUTCOMES := {"cases": 0, "peaks": 1, "peak_times": 2, "deaths": 4}
## Com alguma rodada extinta e menos réplicas que isto, a tela sugere aumentar.
const ENOUGH_REPLICAS := 100
const COLUMNS := ["", "COMPARE_ODE_A", "COMPARE_ODE_B", "COMPARE_DIFF", "COMPARE_ABM_A", "COMPARE_ABM_B", "COMPARE_DIFF_CI"]

var a: Scenario
var b: Scenario
var factor: ScenarioFactor
var playing: bool = false
var speed: float = 1.0
## Dia comum às duas rodadas.
var clock: float = 0.0
var data_files: DataFiles
var runs: Array[ScenarioRun] = [null, null]
var controllers: Array[AbmController] = []

var _factors: Array[ScenarioFactor] = []
var _factor_value: Variant
var _worlds: Array[WorldView] = []
var _world_titles: Array[Label] = []
var _factor_select: OptionButton
var _value_a: Label
var _value_b: HBoxContainer
var _base_label: Label
var _tabs: TabBar
var _chart: LineChart
var _cells: Array[Label] = []
var _time: TimeControls
var _note: Label
var _pending: float = -1.0
var _ui_timer: float = 0.0


func _ready() -> void:
	for k in 2:
		var controller := AbmController.new()
		controller.full_report = false
		controller.ensemble_finished.connect(_refresh)
		controllers.append(controller)
		add_child(controller)
	_build_ui()


## Começa a comparação com o cenário A; B nasce igual a ele.
func set_base(scenario: Scenario) -> void:
	a = scenario.copy()
	a.abm_enabled = true
	if a.config.replicas < 2:
		a.config.replicas = DEFAULT_REPLICAS
	_factors = ScenarioFactor.list_for(a)
	_factor_select.clear()
	var group := -1
	for k in _factors.size():
		if _factors[k].group != group:
			group = _factors[k].group
			_factor_select.add_separator(tr(ScenarioFactor.GROUPS[group]))
		_factor_select.add_item(_factors[k].label, k)
	_base_label.text = tr("COMPARE_BASE") % [tr(a.definition.name_key),
		tr(a.population.name_key) if a.population != null else tr("UI_ONE_SPECIES"),
		tr(a.config.map.name_key) if a.config.map != null else tr("UI_OPEN_FIELD"), a.actions.size()]
	select_factor(_factors[0].id)
	_start(0, a)
	apply_now()


func factor_ids() -> PackedStringArray:
	var out := PackedStringArray()
	for f in _factors:
		out.append(f.id)
	return out


## Troca o fator. O valor de B volta ao de A: nunca há duas diferenças.
func select_factor(id: String) -> void:
	for k in _factors.size():
		if _factors[k].id == id:
			factor = _factors[k]
			_factor_select.select(_factor_select.get_item_index(k))
	_factor_value = factor.value(a)
	_value_a.text = tr("COMPARE_VALUE_A") % factor.value_text(a)
	_build_value_control()
	_schedule()


func set_value(v: Variant) -> void:
	_factor_value = v
	_show_value()
	_schedule()


func apply_now() -> void:
	_pending = -1.0
	b = factor.applied(a, _factor_value)
	_start(1, b)
	_restart()


func _schedule() -> void:
	_pending = DEBOUNCE


func _start(k: int, scenario: Scenario) -> void:
	scenario.config.actions = scenario.effective_actions()
	var run := ScenarioRun.new()
	run.compute(scenario, controllers[k])
	runs[k] = run
	if run.failed:
		controllers[k].stop()
		return
	_worlds[k].setup(scenario.definition, scenario.config, scenario.species_count(),
		scenario.population.species_ids if scenario.population != null else PackedStringArray())
	controllers[k].restart(run.model, scenario.config, run.effective_dt, float(run.params["t_max"]))


## Volta as duas rodadas ao dia 0, com as mesmas seeds. As réplicas já prontas continuam valendo.
func _restart() -> void:
	clock = 0.0
	for k in 2:
		if controllers[k].sim != null and controllers[k].sim.t > 0.0:
			controllers[k].rewind()
	_refresh()


## Leva as duas rodadas ao dia `time` (só para a frente).
func seek(time: float) -> void:
	clock = clampf(time, clock, _t_end())
	_step_to_clock(INF)
	_refresh()


func _process(delta: float) -> void:
	if _pending >= 0.0:
		_pending -= delta
		if _pending < 0.0:
			apply_now()
	if a == null:
		return
	if playing:
		clock = minf(clock + delta * speed * TimeControls.DAYS_PER_SECOND, _t_end())
		if clock >= _t_end():
			_stop_playing()
	_step_to_clock(FRAME_BUDGET_MS)
	for k in 2:
		var sim := controllers[k].sim
		if sim != null:
			_worlds[k].show_sim(sim, clampf((clock - sim.t) / sim.sub_dt, 0.0, 1.0))
	_ui_timer -= delta
	if _ui_timer <= 0.0 and playing:
		_ui_timer = UI_INTERVAL
		_refresh()


## Avança sempre a rodada mais atrasada, para as duas mostrarem o mesmo dia. Se o tempo acaba,
## o relógio espera.
func _step_to_clock(budget_ms: float) -> void:
	var start := Time.get_ticks_usec()
	while true:
		var behind: AbmSim = null
		for controller in controllers:
			var sim := controller.sim
			if sim != null and not sim.done() and sim.t + sim.sub_dt <= clock + 1e-9 and (behind == null or sim.t < behind.t):
				behind = sim
		if behind == null:
			return
		behind.substep()
		if (Time.get_ticks_usec() - start) / 1000.0 > budget_ms:
			clock = minf(clock, behind.t + behind.sub_dt)
			return


func _t_end() -> float:
	return float(a.values["t_max"]) if a != null else 0.0


func _stop_playing() -> void:
	playing = false
	_time.set_playing(false)


## Os arquivos dos dois cenários, em pastas A e B.
func export_files() -> Dictionary:
	var out := {}
	for k in 2:
		var run := runs[k]
		var data := RunExport.new()
		data.scenario = [a, b][k]
		data.model = run.model
		data.ode = run.recorder
		data.free_ode = run.free_recorder
		data.ode_represents_actions = run.timeline.represented
		data.step = run.effective_dt
		data.sim = controllers[k].sim
		data.replicas = controllers[k].ensemble_result
		data.extra = {"comparison": "AB"[k], "factor": factor.id}
		var files := data.files()
		for name: String in files:
			out["%s/%s" % ["AB"[k], name]] = files[name]
	return out


func export_data() -> void:
	if runs[0] == null or runs[1] == null or runs[0].failed or runs[1].failed:
		return
	if _pending >= 0.0:
		apply_now()
	data_files.save(export_files(), "epipixel_comparacao", tr("EXPORT_COMPARISON") % [Fmt.num(clock, 0),
		controllers[0].ensemble_result.get("runs", []).size(), controllers[1].ensemble_result.get("runs", []).size()])


# --- Resultados -----------------------------------------------------------------

func _refresh() -> void:
	if a == null or runs[0] == null or runs[1] == null or runs[0].failed or runs[1].failed:
		return
	_time.set_time(clock, _t_end(), controllers[0].config.map != null)
	_update_chart()
	_update_table()
	var notes := PackedStringArray([tr("COMPARE_NOTE")])
	if factor.id == "map":
		notes.append(tr("COMPARE_NOTE_MAP"))
	for k in 2:
		if controllers[k].error != "":
			notes.append(tr("WARN_ABM_OFF") % controllers[k].error)
		elif controllers[k].ensemble != null:
			notes.append(tr("COMPARE_PROGRESS") % ["AB"[k], int(round(100.0 * controllers[k].ensemble_progress()))])
	_add_extinction_notes(notes)
	_note.text = " ".join(notes)


func _add_extinction_notes(notes: PackedStringArray) -> void:
	var diffs := paired_differences()
	if diffs.is_empty() or controllers[0].ensemble_result["early_extinct"] + controllers[1].ensemble_result["early_extinct"] == 0:
		return
	var pairs := int(IndicatorsPanel._mean_se(diffs[2]).z)
	notes.append(tr("COMPARE_NOTE_EXTINCT") % [pairs, diffs[2].size()])
	if diffs[2].size() < ENOUGH_REPLICAS:
		notes.append(tr("COMPARE_NOTE_MORE") % ENOUGH_REPLICAS)


func _update_chart() -> void:
	var series: Array[Dictionary] = []
	for k in 2:
		var run := runs[k]
		var color: Color = [COLOR_A, COLOR_B][k]
		var name := "AB"[k]
		var ode := run.recorder.incidence if _tabs.current_tab == 1 else Summary.infectious_series(run.model, run.recorder)
		if run.timeline.represented:
			series.append({"name": tr("COMPARE_SERIES_ODE") % name, "color": color, "shape": SHAPES[k], "values": ode, "t": run.recorder.t})
		var result := controllers[k].ensemble_result
		if result.has("mean"):
			var key := "inc" if _tabs.current_tab == 1 else "inf"
			series.append({"name": tr("COMPARE_SERIES_ABM") % name, "color": color.lightened(0.3), "shape": SHAPES[k],
				"values": result[key + "_mean"], "t": result["t"], "band_lo": result[key + "_lo"], "band_hi": result[key + "_hi"],
				"dashed": true, "width": 1.5, "markers": false})
	_chart.set_data(runs[0].recorder.t, series, [], tr("CHART_X"),
		tr("CHART_Y_INCIDENCE") if _tabs.current_tab == 1 else tr("COMPARE_Y_INFECTIOUS"))
	_chart.set_cursor(clock)


## Novos casos, pico e dia do pico na EDO; NAN quando ela não representa as ações.
func ode_outcome(k: int) -> PackedFloat64Array:
	var run := runs[k]
	if not run.timeline.represented:
		return PackedFloat64Array([NAN, NAN, NAN, NAN])
	var dead := 0.0
	for v: float in run.summary["deaths"]:
		dead += v
	return PackedFloat64Array([run.recorder.cumulative[-1], run.summary["peak_value"], run.summary["peak_t"], dead])


func _lethal() -> bool:
	return not runs[0].summary["deaths"].is_empty()


## B − A em cada réplica (mesma seed): casos, pico, dia do pico (NAN se uma das duas rodadas
## se apagou cedo) e mortes pela doença. Vazio enquanto rodam.
func paired_differences() -> Array[PackedFloat64Array]:
	var out: Array[PackedFloat64Array] = []
	var ra := controllers[0].ensemble_result
	var rb := controllers[1].ensemble_result
	if not ra.has("cases") or not rb.has("cases"):
		return out
	for key: String in OUTCOMES:
		var diff := PackedFloat64Array()
		for i in ra[key].size():
			diff.append(rb[key][i] - ra[key][i])
		out.append(diff)
	return out


func _update_table() -> void:
	var ode := [ode_outcome(0), ode_outcome(1)]
	var diffs := paired_differences()
	for i in OUTCOMES.size():
		var key: String = OUTCOMES.keys()[i]
		var decimals := 1
		var texts := [Fmt.num(ode[0][i], decimals), Fmt.num(ode[1][i], decimals), _signed(ode[1][i] - ode[0][i])]
		for k in 2:
			var result := controllers[k].ensemble_result
			texts.append(Fmt.num(IndicatorsPanel._mean_ci(result[key]).x, decimals) if result.has(key) else "…")
		if diffs.is_empty():
			texts.append("…")
		else:
			var ci := IndicatorsPanel._mean_ci(diffs[i])
			texts.append(tr("COMPARE_CI") % [_signed(ci.x), _signed(ci.y), _signed(ci.z)] if not is_nan(ci.y) else _signed(ci.x))
		_set_row(OUTCOMES[key], texts)
	_show_deaths_row(_lethal())
	var extinct := ["—", "—", "—"]
	for k in 2:
		var result := controllers[k].ensemble_result
		extinct.append(tr("COMPARE_EXTINCT_VALUE") % [result["early_extinct"], result["n"]] if result.has("cases") else "…")
	extinct.append("…" if diffs.is_empty() else _signed(controllers[1].ensemble_result["early_extinct"]
		- controllers[0].ensemble_result["early_extinct"], 0))
	_set_row(3, extinct)


func _show_deaths_row(on: bool) -> void:
	var grid := _cells[0].get_parent()
	for k in range(ROWS.size() * COLUMNS.size(), grid.get_child_count()):
		(grid.get_child(k) as Control).visible = on


func _set_row(row: int, texts: Array) -> void:
	for column in texts.size():
		_cells[row * texts.size() + column].text = texts[column]


func focus_first() -> void:
	GameUi.focus(_factor_select)


static func _signed(v: float, decimals: int = 1) -> String:
	return ("+" if v > 0.0 else "") + Fmt.num(v, decimals)


# --- Construção da interface ----------------------------------------------------

func _build_ui() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var box := GameUi.page(self)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	box.add_child(top)
	top.add_child(GameUi.menu_button(func() -> void: menu_requested.emit()))
	top.add_child(GameUi.title("MENU_COMPARATOR", 20))
	_base_label = GameUi.text("", 13)
	_base_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_base_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(_base_label)
	var edit := Button.new()
	edit.text = tr("COMPARE_EDIT")
	edit.tooltip_text = tr("COMPARE_EDIT_TIP")
	edit.pressed.connect(func() -> void: lab_requested.emit())
	top.add_child(edit)
	data_files = DataFiles.new()
	add_child(data_files)
	top.add_child(GameUi.export_button(export_data))

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	box.add_child(row)
	var label := Label.new()
	label.text = tr("COMPARE_FACTOR")
	row.add_child(label)
	_factor_select = OptionButton.new()
	_factor_select.tooltip_text = tr("COMPARE_FACTOR_TIP")
	_factor_select.accessibility_name = label.text
	_factor_select.fit_to_longest_item = false
	_factor_select.clip_text = true
	_factor_select.custom_minimum_size.x = 430
	_factor_select.item_selected.connect(func(i: int) -> void: select_factor(_factors[_factor_select.get_item_id(i)].id))
	row.add_child(_factor_select)
	_value_a = Label.new()
	_value_a.add_theme_color_override("font_color", COLOR_A)
	row.add_child(_value_a)
	_value_b = HBoxContainer.new()
	row.add_child(_value_b)

	var worlds := HBoxContainer.new()
	worlds.alignment = BoxContainer.ALIGNMENT_CENTER
	worlds.add_theme_constant_override("separation", 40)
	box.add_child(worlds)
	for k in 2:
		var column := VBoxContainer.new()
		worlds.add_child(column)
		var title := Label.new()
		title.text = tr("COMPARE_WORLD") % "AB"[k]
		title.add_theme_color_override("font_color", [COLOR_A, COLOR_B][k])
		column.add_child(title)
		var world := WorldView.new()
		world.tooltip_text = tr("COMPARE_WORLD_TIP")
		column.add_child(world)
		_worlds.append(world)

	_time = TimeControls.new()
	box.add_child(_time)
	_time.restart_pressed.connect(_restart)
	_time.play_toggled.connect(func(on: bool) -> void:
		if on and clock >= _t_end():
			_restart()
		playing = on)
	_time.step_pressed.connect(func() -> void: seek(clock + 1.0))
	_time.speed_changed.connect(func(s: float) -> void: speed = s)
	_time.scrubbed.connect(func(t: float) -> void: clock = maxf(clock, t))

	var bottom := HBoxContainer.new()
	bottom.size_flags_vertical = Control.SIZE_EXPAND_FILL
	bottom.add_theme_constant_override("separation", 12)
	box.add_child(bottom)
	var charts := VBoxContainer.new()
	charts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom.add_child(charts)
	_tabs = TabBar.new()
	_tabs.add_tab(tr("COMPARE_TAB_INFECTIOUS"))
	_tabs.add_tab(tr("CHART_INCIDENCE"))
	_tabs.tab_changed.connect(func(_i: int) -> void: _refresh())
	charts.add_child(_tabs)
	_chart = LineChart.new()
	_chart.size_flags_vertical = Control.SIZE_EXPAND_FILL
	charts.add_child(_chart)
	var right := VBoxContainer.new()
	bottom.add_child(right)
	var grid := GridContainer.new()
	grid.columns = COLUMNS.size()
	grid.add_theme_constant_override("h_separation", 14)
	grid.tooltip_text = tr("COMPARE_TABLE_TIP")
	right.add_child(grid)
	for key: String in COLUMNS:
		grid.add_child(GameUi.text(tr(key) if key != "" else "", 12))
	for key: String in ROWS:
		grid.add_child(GameUi.text(tr(key), 13))
		for column in COLUMNS.size() - 1:
			var cell := Label.new()
			cell.text = "…"
			cell.add_theme_font_size_override("font_size", Settings.font(13))
			grid.add_child(cell)
			_cells.append(cell)
	_note = GameUi.text("", 12)
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_note.custom_minimum_size.x = 560
	right.add_child(_note)


func _build_value_control() -> void:
	for child in _value_b.get_children():
		_value_b.remove_child(child)
		child.queue_free()
	var label := Label.new()
	label.text = "B:"
	label.add_theme_color_override("font_color", COLOR_B)
	_value_b.add_child(label)
	if factor.choices.is_empty():
		var spin := SpinBox.new()
		spin.min_value = factor.min_value
		spin.max_value = maxf(factor.max_value, _factor_value)
		spin.step = factor.step
		spin.custom_minimum_size.x = 110.0 * Settings.text_scale
		spin.suffix = factor.unit
		spin.value_changed.connect(set_value)
		_value_b.add_child(spin)
		_show_value()
		return
	var option := OptionButton.new()
	for name in factor.choice_names:
		option.add_item(name)
	option.item_selected.connect(func(i: int) -> void: set_value(factor.choices[i]))
	_value_b.add_child(option)
	_show_value()


## Põe o valor de B no controle, sem disparar outra mudança.
func _show_value() -> void:
	var control := _value_b.get_child(1)
	if control is SpinBox:
		(control as SpinBox).set_value_no_signal(_factor_value)
		(control as SpinBox).get_line_edit().text = "%s %s" % [_factor_value, factor.unit]
	else:
		(control as OptionButton).select(maxi(0, factor.choices.find(_factor_value)))
