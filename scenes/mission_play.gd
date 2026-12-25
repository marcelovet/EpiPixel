class_name MissionPlay
extends Control
## Uma missão: a epidemia avança, o jogador pausa e decide no dia atual; ao fim, o plano é
## repetido em outras epidemias (`MissionEvaluation`). Só aparece o ABM durante a rodada: a EDO
## entra na explicação do resultado.

signal menu_requested
signal next_requested
## Estrelas da avaliação (0 a 3).
signal graded(stars: int)

const PANEL_WIDTH := 372.0
const UI_INTERVAL := 0.1
## Dias por quadro pedidos ao avançar até o fim (o orçamento do quadro limita).
const RUSH_DAYS := 20.0
const LIMIT_COLOR := Color("#d95763")
const PLAN_COLOR := Color("#fbf236")

var mission: Mission
var has_next: bool = false
var abm: AbmController
## Decisões tomadas, com gatilho, e quantas vezes cada medida foi usada.
var decisions: Array[Intervention] = []
var used := PackedInt32Array()
var evaluation: MissionEvaluation
var result: Dictionary = {}
var playing: bool = false
var speed: float = 1.0
## Tentativa atual: muda só a seed da rodada visível.
var attempt: int = 0
var data_files: DataFiles

var _model: CompiledModel
var _rushing: bool = false
var _ui_timer: float = 0.0
var _panel: VBoxContainer
var _status: Label
var _log: Label
var _tools: Array[Dictionary] = []
var _progress: Label
var _world: WorldView
var _chart: LineChart
var _time: TimeControls
var _rush: Button
## EDO com o plano e sem ele, para o gráfico do resultado (null antes dele).
var _ode: ScenarioRun


func _ready() -> void:
	abm = AbmController.new()
	abm.full_report = false
	add_child(abm)
	data_files = DataFiles.new()
	add_child(data_files)
	_build_ui()


func start(m: Mission, another_after: bool) -> void:
	mission = m
	has_next = another_after
	attempt = 0
	var run := ScenarioRun.new()
	var s := mission.scenario.copy()
	s.config.actions = s.effective_actions()
	run.compute(s, abm)
	_model = run.model
	_world.setup(s.definition, s.config, s.species_count(),
		s.population.species_ids if s.population != null else PackedStringArray())
	abm.restart(_model, s.config, run.effective_dt, float(run.params["t_max"]))
	_begin()


## Outra epidemia da mesma missão, do dia 0.
func retry() -> void:
	attempt += 1
	_begin()


func _begin() -> void:
	_drop_evaluation()
	result = {}
	_ode = null
	decisions.clear()
	used.resize(mission.tools.size())
	used.fill(0)
	abm.config.actions = _events()
	# A calibração é sempre a da seed da missão; a tentativa muda só esta rodada.
	abm.config.seed = mission.scenario.config.seed + attempt
	abm.config.calibration_seed = mission.scenario.config.seed
	abm.rewind()
	_set_playing(false)
	_build_plan_panel()
	_refresh()


func _events() -> Array[Intervention]:
	return mission.scenario.effective_actions()


## Toma a decisão `tool` agora, com as escolhas da tela (ou as dadas). Falso se já não pode.
func decide(tool: int, picks: Dictionary = {}) -> bool:
	if not can_decide(tool):
		return false
	var chosen := _picks(tool)
	chosen.merge(picks, true)
	var a := mission.action(tool, chosen)
	Mission.decide(a, abm.sim)
	abm.sim.add_action(a)
	decisions.append(a)
	used[tool] += 1
	_refresh()
	return true


func can_decide(tool: int) -> bool:
	return result.is_empty() and evaluation == null and not abm.sim.done() and used[tool] < int(mission.tools[tool]["uses"])


func _set_playing(on: bool) -> void:
	playing = on
	_rushing = _rushing and on
	_time.set_playing(on)


func _process(delta: float) -> void:
	if mission == null:
		return
	if evaluation != null:
		_progress.text = tr("MISSION_EVALUATING") % [Mission.REPLICAS, int(round(100.0 * evaluation.progress()))]
		if evaluation.is_done():
			evaluation.wait()
			_finish(evaluation.result)
		return
	if playing and not abm.sim.done():
		abm.advance(RUSH_DAYS if _rushing else delta * speed * TimeControls.DAYS_PER_SECOND, delta)
		_ui_timer -= delta
		if _ui_timer <= 0.0:
			_ui_timer = UI_INTERVAL
			_refresh()
		if abm.sim.done():
			_evaluate()
	_world.show_sim(abm.sim, abm.alpha)


## Fim da rodada: repete o plano nas outras epidemias.
func _evaluate() -> void:
	_set_playing(false)
	var config := abm.config.copy()
	evaluation = MissionEvaluation.new(mission, abm.rules, config, abm.dt, abm.t_max, abm.c_bar)
	evaluation.start()
	_refresh()


## Leva a rodada ao fim e espera a avaliação (testes).
func finish_now() -> void:
	if evaluation == null and result.is_empty():
		abm.sim.run()
		_evaluate()
	if evaluation != null:
		evaluation.wait()
		_finish(evaluation.result)


func _finish(outcome: Dictionary) -> void:
	evaluation = null
	result = outcome
	var s := mission.scenario.copy()
	s.config.actions = _events()
	s.config.actions.append_array(decisions)
	_ode = ScenarioRun.new()
	_ode.compute(s, abm)
	_build_result_panel()
	_refresh()
	graded.emit(result["stars"])


## Os dados da missão terminada: a rodada, a EDO com o plano e a avaliação.
func run_export() -> RunExport:
	var out := RunExport.new()
	out.scenario = mission.scenario.copy()
	out.scenario.config = abm.config.copy()
	out.scenario.actions.append_array(decisions)
	out.model = _ode.model
	out.ode = _ode.recorder
	out.free_ode = _ode.free_recorder
	out.ode_represents_actions = _ode.timeline.represented
	out.step = _ode.effective_dt
	out.sim = abm.sim
	out.evaluation = result
	out.extra = {"mission": mission.id, "attempt": attempt + 1, "goal_measure": mission.measure, "goal_limit": mission.limit,
		"cost_measure": mission.cost}
	return out


func export_data() -> void:
	data_files.save(run_export().files(), "epipixel_missao_" + mission.id,
		tr("EXPORT_MISSION") % [abm.sim.case_agent.size(), result["n"]])


func _drop_evaluation() -> void:
	if evaluation != null:
		evaluation.cancel()
		evaluation.wait()
		evaluation = null


func _exit_tree() -> void:
	_drop_evaluation()


# --- Textos ----------------------------------------------------------------------

func _species_name(g: int) -> String:
	return tr(mission.scenario.population.species_names[g])


static func _amount(cost: String, value: float) -> String:
	return "%s %s" % [Fmt.num(value, 0), TranslationServer.translate("MISSION_COST_" + cost.to_upper())]


## "Vacinação: 200 doses, 40 por dia, todos".
func _describe(a: Intervention) -> String:
	var parts := PackedStringArray()
	for tool in mission.tools:
		if tool["kind"] == Intervention.KIND_IDS[a.kind]:
			for field: String in tool["choices"]:
				parts.append(_choice_text(a.kind, field, WorldMap.KIND_IDS[a.place] if field == "place"
					else (WorldMap.KIND_IDS[a.site] if a.site >= 0 else "") if field == "site" else a.get(field)))
	return "%s: %s" % [tr(ActionsPanel.KIND_KEYS[a.kind]), ", ".join(parts)]


func _choice_text(kind: Intervention.Kind, field: String, value: Variant) -> String:
	if field == "place":
		return tr(WorldMap.KIND_NAMES[WorldMap.KIND_IDS.find(value)])
	if field == "site":
		return tr("MISSION_SITE_ALL") if value == "" else tr("MISSION_SITE") % tr(WorldMap.KIND_NAMES[WorldMap.KIND_IDS.find(value)])
	if field == "rate" and kind == Intervention.Kind.CULLING:
		return tr("MISSION_PICK_DETECTION") % Fmt.num(1.0 / float(value), 0)
	return tr("MISSION_PICK_" + field.to_upper()) % Fmt.num(float(value), 0)


## Uma linha por decisão: o dia e a regra que vale nas outras epidemias.
func _decision_log() -> String:
	if decisions.is_empty():
		return tr("MISSION_NO_DECISIONS")
	var lines := PackedStringArray()
	for a in decisions:
		var rule := tr("MISSION_RULE_DAY") % Fmt.num(a.start, 0)
		if a.trigger > 0 and a.wait < 0.95:
			rule = tr("MISSION_RULE_CASES") % [Fmt.num(a.start, 0), a.trigger]
		elif a.trigger > 0:
			rule = tr("MISSION_RULE_WAIT") % [Fmt.num(a.start, 0), Fmt.num(a.wait, 0), a.trigger]
		lines.append("• %s\n   %s" % [_describe(a), rule])
	return "\n".join(lines)


func _status_text() -> String:
	var sim := abm.sim
	var lines := PackedStringArray()
	var now := 0
	for s in abm.rules.slots:
		if abm.rules.infectivity[s] > 0.0:
			now += sim.counts[s]
	lines.append(tr("MISSION_STATUS") % [now, sim.index_ids.size() + sim.ev_t.size()])
	lines.append(tr("MISSION_MEASURE_" + mission.measure.to_upper()) % Fmt.num(mission.value(sim), 0))
	var budget := mission.scenario.config.budget
	for name: String in budget:
		lines.append(tr("MISSION_BUDGET") % [Fmt.num(Mission.spent(sim, name), 0), _amount(name, budget[name])])
	if not budget.has(mission.cost):
		lines.append(tr("MISSION_SPENT") % _amount(mission.cost, Mission.spent(sim, mission.cost)))
	return "\n".join(lines)


## O resultado em frases: plano, não agir, custo, sorte e EDO.
func result_text() -> String:
	var n: int = result["n"]
	var good: int = result["successes"]
	var ci := MissionEvaluation.wilson(good, n)
	var lines := PackedStringArray([tr("MISSION_RESULT_PLAN") % [good, n, Fmt.pct(ci.x, 0), Fmt.pct(ci.y, 0)],
		tr("MISSION_RESULT_IDLE") % [mission.idle_successes, n]])
	if ci.x < Mission.PASS and ci.y > Mission.PASS:
		lines.append(tr("MISSION_RESULT_CLOSE"))
	lines.append(tr("MISSION_RESULT_COST") % [_amount(mission.cost, result["cost"]), Fmt.num(mission.cost_target, 0)])
	var own := mission.success(mission.value(abm.sim))
	var met: bool = result["rate"] >= Mission.PASS
	var luck: String = {[true, true]: "MISSION_LUCK_BOTH", [true, false]: "MISSION_LUCK_GOOD", [false, true]: "MISSION_LUCK_BAD",
		[false, false]: "MISSION_LUCK_NONE"}[[own, met]]
	lines.append(tr(luck) % (n - good) if luck == "MISSION_LUCK_GOOD" else tr(luck))
	if not decisions.is_empty():
		lines.append(_ode_text())
	return "\n\n".join(lines)


func _ode_text() -> String:
	if not _ode.timeline.represented:
		return tr("MISSION_ODE_CULLING")
	var summary := _ode.summary
	# Com os casos iniciais, como a contagem do mapa.
	var initial: float = summary["infected_initial"]
	var text := tr("MISSION_ODE") % [Fmt.num(summary["free_peak"], 0), Fmt.num(summary["peak_value"], 0),
		Fmt.num(summary["free_cases"] + initial, 0), Fmt.num(_ode.recorder.cumulative[-1] + initial, 0)]
	if mission.measure == "cases":
		text = tr("MISSION_ODE_CASES") % [_mean(Summary.ever_infected(_ode.model, _ode.free_recorder, mission.species)),
			_mean(Summary.ever_infected(_ode.model, _ode.recorder, mission.species))]
	if decisions.any(func(a: Intervention) -> bool: return a.site >= 0):
		text += " " + tr("WARN_VACCINE_SITE")
	# O motor reserva um passo de fechamento: "acabou" é quase tudo gasto.
	var limit := float(mission.scenario.config.budget.get("home_days", INF))
	if Mission.spent(abm.sim, "home_days") >= 0.98 * limit:
		text += " " + tr("MISSION_ODE_BUDGET")
	return text


## Uma média da EDO, com uma casa quando é menor que 1.
static func _mean(value: float) -> String:
	return Fmt.num(value, 1 if value < 1.0 else 0)


static func stars_text(stars: int) -> String:
	return "★".repeat(stars) + "☆".repeat(3 - stars)


# --- Atualização -----------------------------------------------------------------

func _refresh() -> void:
	var sim := abm.sim
	_time.set_time(sim.t, abm.t_max, abm.config.map != null)
	_status.text = _status_text()
	_update_chart()
	_rush.disabled = sim.done()
	if not result.is_empty():
		return
	_log.text = _decision_log()
	_progress.visible = evaluation != null
	for k in _tools.size():
		var button: Button = _tools[k]["button"]
		var left := int(mission.tools[k]["uses"]) - used[k]
		button.disabled = not can_decide(k)
		button.text = tr("MISSION_DECIDE") % Fmt.num(sim.t, 0) if left > 0 else tr("MISSION_USED")
		(_tools[k]["left"] as Label).text = tr("MISSION_USES") % left if int(mission.tools[k]["uses"]) > 1 else ""


func _update_chart() -> void:
	var sim := abm.sim
	var definition := mission.scenario.definition
	var series: Array[Dictionary] = []
	var infectious: CompartmentDef = null
	for c in definition.compartments:
		if c.is_infectious():
			infectious = c
	var count := abm.rules.species
	for g in count:
		var color := WorldView.species_color(infectious.color, g)
		var label := tr(infectious.name_key) if count == 1 else "%s (%s)" % [tr(infectious.name_key), _species_name(g)]
		series.append({"name": label, "color": color, "shape": infectious.shape,
			"values": sim.recorder.totals[g * abm.rules.compartments + definition.compartment_index(infectious.id)], "t": sim.recorder.t})
	var refs: Array[Dictionary] = []
	if mission.measure == "healthy":
		var rest := definition.compartment_index(definition.initial["remainder"])
		var c := definition.compartments[rest]
		series.append({"name": tr(c.name_key), "color": c.color, "shape": c.shape, "values": sim.recorder.totals[rest], "t": sim.recorder.t})
	if mission.measure != "cases":
		refs.append({"value": mission.limit, "color": LIMIT_COLOR, "label": tr("MISSION_LIMIT_" + mission.measure.to_upper())})
	if _ode != null and _ode.timeline.represented:
		var whole := tr("MISSION_SERIES_ALL") if count > 1 else ""
		if _ode.free_recorder != null:
			series.append({"name": tr("MISSION_SERIES_FREE") + whole, "color": Color(0.75, 0.75, 0.8), "shape": "circle",
				"values": Summary.infectious_series(_ode.model, _ode.free_recorder), "t": _ode.free_recorder.t, "width": 1.0, "markers": false})
		series.append({"name": tr("MISSION_SERIES_PLAN") + whole, "color": PLAN_COLOR, "shape": "circle",
			"values": Summary.infectious_series(_ode.model, _ode.recorder), "t": _ode.recorder.t, "width": 1.0, "markers": false})
	var marks: Array[Dictionary] = []
	for a in decisions:
		marks.append({"t": a.begin(), "end": a.end(), "label": tr(ActionsPanel.KIND_KEYS[a.kind])})
	_chart.marks = marks
	_chart.set_data(PackedFloat64Array([0.0, abm.t_max]), series, refs, tr("CHART_X"), tr("CHART_Y_INDIVIDUALS"))
	_chart.set_cursor(sim.t)


# --- Construção da interface -----------------------------------------------------

func _build_ui() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var box := GameUi.page(self)
	# O painel da esquerda já rola sozinho até o foco.
	(box.get_parent() as ScrollContainer).follow_focus = false
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 12)
	box.add_child(body)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size.x = PANEL_WIDTH + 12.0
	scroll.follow_focus = true
	body.add_child(scroll)
	_panel = VBoxContainer.new()
	_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_panel)
	var center := VBoxContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(center)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	center.add_child(row)
	_world = WorldView.new()
	row.add_child(_world)
	var side := VBoxContainer.new()
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(side)
	side.add_child(GameUi.title("MISSION_SITUATION", 15))
	_status = _text("", 14, Color.WHITE)
	_status.custom_minimum_size.x = 0
	side.add_child(_status)
	_time = TimeControls.new()
	center.add_child(_time)
	_time.lock_timeline()
	_time.restart_pressed.connect(retry)
	_time.play_toggled.connect(func(on: bool) -> void: _set_playing(on and not abm.sim.done()))
	_time.step_pressed.connect(_step_day)
	_time.speed_changed.connect(func(s: float) -> void: speed = s)
	_rush = Button.new()
	_rush.text = tr("MISSION_RUSH")
	_rush.tooltip_text = tr("MISSION_RUSH_TIP")
	_rush.pressed.connect(func() -> void:
		_rushing = true
		_set_playing(true))
	_time.add_child(_rush)
	_chart = LineChart.new()
	_chart.size_flags_vertical = Control.SIZE_EXPAND_FILL
	center.add_child(_chart)


func _step_day() -> void:
	if evaluation != null or abm.sim.done():
		return
	var goal := floorf(abm.sim.t + 1e-6) + 1.0
	while abm.sim.t < goal - 1e-6 and not abm.sim.done():
		abm.sim.step()
	if abm.sim.done():
		_evaluate()
	_refresh()


func _clear_panel() -> void:
	for child in _panel.get_children():
		_panel.remove_child(child)
		child.queue_free()
	var top := HBoxContainer.new()
	top.add_child(GameUi.menu_button(func() -> void: menu_requested.emit()))
	var title := GameUi.title(mission.key("TITLE"), 19)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	_panel.add_child(top)


func _build_plan_panel() -> void:
	_clear_panel()
	_panel.add_child(_text(tr(mission.key("BRIEF")), 13, Color.WHITE))
	_panel.add_child(_text(tr("MISSION_GOAL") % (tr(mission.key("GOAL")) % Fmt.num(mission.limit, 0)), 14, GameUi.GREEN))
	_panel.add_child(_text(tr("MISSION_HOW") % [int(100.0 * Mission.PASS), Mission.REPLICAS,
		_amount(mission.cost, mission.cost_target), int(100.0 * Mission.EXCELLENT)], 12, GameUi.MUTED))
	_tools.clear()
	for k in mission.tools.size():
		_panel.add_child(HSeparator.new())
		_panel.add_child(_tool_block(k))
	_panel.add_child(HSeparator.new())
	_panel.add_child(GameUi.title("MISSION_DECISIONS", 15))
	_log = _text("", 12, GameUi.MUTED)
	_panel.add_child(_log)
	_progress = _text("", 14, PLAN_COLOR)
	_panel.add_child(_progress)
	_time.focus_play()


func _tool_block(k: int) -> Control:
	var tool := mission.tools[k]
	var kind := Intervention.KIND_IDS.find(tool["kind"]) as Intervention.Kind
	var box := VBoxContainer.new()
	var title := GameUi.title(ActionsPanel.KIND_KEYS[kind], 15)
	title.tooltip_text = tr(ActionsPanel.KIND_KEYS[kind] + "_TIP")
	title.mouse_filter = Control.MOUSE_FILTER_PASS
	box.add_child(title)
	var delay := float(tool.get("fixed", {}).get("delay", 0.0))
	box.add_child(_text(tr(mission.key("TOOL%d" % (k + 1))) + (" " + tr("MISSION_DELAY") % Fmt.num(delay, 0) if delay > 0.0 else ""),
		12, GameUi.MUTED))
	var grid := GridContainer.new()
	grid.columns = 2
	box.add_child(grid)
	var pickers := {}
	for field: String in tool["choices"]:
		var name := Label.new()
		name.text = tr("MISSION_FIELD_" + field.to_upper())
		name.add_theme_font_size_override("font_size", Settings.font(13))
		name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(name)
		var option := OptionButton.new()
		option.accessibility_name = name.text
		for value: Variant in tool["choices"][field]:
			option.add_item(_choice_text(kind, field, value))
		grid.add_child(option)
		pickers[field] = option
	var row := HBoxContainer.new()
	box.add_child(row)
	var button := Button.new()
	button.pressed.connect(decide.bind(k))
	row.add_child(button)
	var left := GameUi.text("", 12)
	row.add_child(left)
	_tools.append({"pickers": pickers, "button": button, "left": left})
	return box


## As escolhas que estão na tela para a medida k.
func _picks(k: int) -> Dictionary:
	var out := {}
	for field: String in _tools[k]["pickers"]:
		out[field] = mission.tools[k]["choices"][field][(_tools[k]["pickers"][field] as OptionButton).selected]
	return out


func _build_result_panel() -> void:
	_clear_panel()
	var stars := _text(stars_text(result["stars"]), 34, PLAN_COLOR)
	_panel.add_child(stars)
	_panel.add_child(_text(tr("MISSION_MET" if result["stars"] > 0 else "MISSION_NOT_MET"), 16,
		GameUi.GREEN if result["stars"] > 0 else LIMIT_COLOR))
	_panel.add_child(_text(result_text(), 13, Color.WHITE))
	_panel.add_child(HSeparator.new())
	_panel.add_child(_text(tr(mission.key("LESSON")), 13, GameUi.MUTED))
	_panel.add_child(HSeparator.new())
	_panel.add_child(GameUi.title("MISSION_DECISIONS", 15))
	_panel.add_child(_text(_decision_log(), 12, GameUi.MUTED))
	if decisions.any(func(a: Intervention) -> bool: return a.trigger > 0):
		_panel.add_child(_text(tr("MISSION_RULE_NOTE"), 12, GameUi.MUTED))
	var again := Button.new()
	again.text = tr("MISSION_RETRY")
	again.tooltip_text = tr("MISSION_RETRY_TIP")
	again.pressed.connect(retry)
	_panel.add_child(again)
	GameUi.focus(again)
	_panel.add_child(GameUi.export_button(export_data))
	if has_next:
		var following := Button.new()
		following.text = tr("MISSION_NEXT")
		following.pressed.connect(func() -> void: next_requested.emit())
		_panel.add_child(following)
		GameUi.focus(following)


static func _text(content: String, size: int, color: Color) -> Label:
	var label := GameUi.text(content, size)
	label.add_theme_color_override("font_color", color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = PANEL_WIDTH
	return label
