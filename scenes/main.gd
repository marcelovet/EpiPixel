extends Control
## Cena principal. Único ponto que liga o núcleo (`core/`) aos componentes de
## interface (`ui/`).
## Cada mudança de parâmetro recalcula a trajetória inteira da EDO e reinicia o
## ABM (mesma seed). Com uma população (várias espécies), a EDO e o ABM têm um bloco
## de compartimentos por espécie e β vem da WAIFW. Sem ABM, os controles de tempo movem um cursor sobre a EDO;
## com ABM, o tempo é o da simulação de agentes, que roda ao vivo e só avança
## (para voltar, reinicie).

## Limite de passos de integração (custo por recálculo); Δt é aumentado se preciso.
## Só animais vivem assim (`_setup_actions`).
const ANIMAL_MOVEMENTS := [AbmConfig.Movement.CONFINED, AbmConfig.Movement.HERD, AbmConfig.Movement.TERRITORY,
	AbmConfig.Movement.NOCTURNAL]
const MAX_STEPS := 50000
const DEFAULT_MODEL := "sir"
## μ ao ligar a dinâmica vital (expectativa de vida 1/μ = 1000 dias).
const DEFAULT_MU := 0.001
## Probabilidade de infecção por um só contato em meio subpasso a partir da qual avisar.
const SATURATION_WARNING := 0.2
const CHART_KEYS := ["CHART_COMPARTMENTS", "CHART_INCIDENCE", "CHART_RT"]
const PANEL_BG := Color(0.12, 0.13, 0.17)
## Atualização do gráfico e dos indicadores durante a simulação (~10 Hz).
const UI_INTERVAL := 0.1
## Coluna ao lado do mapa ampliado.
const SIDE_WIDTH := 230.0
## Tempo máximo (ms) que um pedido de avanço do cursor roda de uma vez com ABM;
## o restante continua nos quadros seguintes, sem congelar a interface.
const SEEK_SYNC_MS := 1500.0
const SEEK_FRAME_MS := 12.0

var definition: ModelDefinition
var values: Dictionary = {}
var density: bool = false
var vital: bool = false
var reparam: bool = false
var chart_mode: int = 0
var model: CompiledModel
var recorder: Recorder
## Trajetória da EDO sem as medidas de controle (null = não há medidas).
var free_recorder: Recorder = null
var timeline: Timeline
var summary: Dictionary = {}
var effective_dt: float = 0.1
var cursor_t: float = 0.0
var playing: bool = false
var speed: float = 1.0
var abm_enabled: bool = true
var abm: AbmController
## Espécies (null = uma espécie).
var population: Population = null

var _paths := PackedStringArray()
var _pop_paths := PackedStringArray()
var _pop_select: OptionButton
var _maps: Array[WorldMap] = []
var _map_select: OptionButton
var _root: VBoxContainer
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
var _abm_panel: AbmPanel
var _actions_panel: ActionsPanel
var _world: WorldView
var _inspector: Inspector
var _level_select: OptionButton
## Partes que somem no mapa ampliado, a coluna que as substitui e os lugares de origem.
var _side_panels: Array[Control] = []
var _side: VBoxContainer
var _center: VBoxContainer
var _right_box: VBoxContainer
var _style_legend: Label
var _abm_report: AbmReport
var _ui_timer: float = 0.0
## Tempo-alvo pendente de um avanço do ABM (< 0: nenhum).
var _seek_target: float = -1.0


func _ready() -> void:
	abm = AbmController.new()
	add_child(abm)
	abm.ensemble_finished.connect(func() -> void:
		_update_chart()
		_update_abm_info())
	_build_ui()
	_paths = ModelLoader.list_models()
	var default_index := 0
	for i in _paths.size():
		var def := ModelLoader.load_model(_paths[i])
		_model_select.add_item(tr(def.name_key) if def.error == "" else _paths[i].get_file())
		if def.id == DEFAULT_MODEL:
			default_index = i
	_pop_select.add_item(tr("UI_ONE_SPECIES"))
	_pop_paths = Population.list_files()
	for path in _pop_paths:
		var pop := Population.load_file(path)
		_pop_select.add_item(tr(pop.name_key) if pop.error == "" else path.get_file())
	_map_select.add_item(tr("UI_OPEN_FIELD"))
	for path in WorldMap.list_files():
		var map := WorldMap.load_file(path)
		if map.error == "":
			_maps.append(map)
			_map_select.add_item(tr(map.name_key))
	_model_select.select(default_index)
	select_model(default_index)


func map_count() -> int:
	return _maps.size() + 1


## Id do mapa no índice i do seletor ("" = campo aberto).
func map_id(index: int) -> String:
	return "" if index == 0 else _maps[index - 1].id


## Escolhe o mapa (0 = campo aberto) e um comportamento que sirva nele.
func select_map(index: int) -> void:
	_apply_map(index)
	_suit_movements()
	_abm_panel.refresh_map()
	_update_description()
	recompute()


func _apply_map(index: int) -> void:
	var config := _abm_panel.config
	_map_select.select(index)
	config.set_map(_maps[index - 1] if index > 0 else null)
	config.contact_rule = AbmConfig.ContactRule.MIXED if population != null and population.count() > 1 \
		else AbmConfig.ContactRule.SAME_CONTACTS


## Troca os comportamentos que não servem no mapa atual, e usa os lugares se houver.
func _suit_movements() -> void:
	var map := _abm_panel.config.map
	for g in _abm_panel.config.profiles.size():
		var profile := _abm_panel.config.profile(g)
		var id := population.species_ids[g] if population != null else ""
		if MovementBehavior.residence(profile.movement) >= 0:
			profile.movement = AbmConfig.Movement.RANDOM_WALK
		if map == null:
			continue
		for movement: AbmConfig.Movement in [AbmConfig.Movement.CONFINED, AbmConfig.Movement.ROUTINE, AbmConfig.Movement.HERD,
				AbmConfig.Movement.NOCTURNAL]:
			if not map.zones_for(MovementBehavior.residence(movement), id).is_empty():
				profile.movement = movement
				break


func population_count() -> int:
	return _pop_paths.size() + 1


## Id da população no índice i do seletor ("" = uma espécie).
func population_id(index: int) -> String:
	return "" if index == 0 else Population.load_file(_pop_paths[index - 1]).id


## Escolhe a população (0 = uma espécie). Os perfis do ABM vêm do arquivo.
func select_population(index: int) -> void:
	_pop_select.select(index)
	population = null
	if index > 0:
		population = Population.load_file(_pop_paths[index - 1])
		if density:
			_scale_waifw(false)
	var profiles: Array[AbmProfile] = []
	var names := PackedStringArray()
	if population == null:
		profiles.append(AbmProfile.new())
	else:
		for g in population.count():
			profiles.append(AbmProfile.from_dict(population.species_abm[g], AbmProfile.new()))
			names.append(population.species_names[g])
	_abm_panel.config.profiles = profiles
	var map_index := 0
	for i in _maps.size():
		if population != null and _maps[i].id == population.map_id:
			map_index = i + 1
	_apply_map(map_index)
	_abm_panel.set_species(names, profiles)
	_abm_panel.refresh_map()
	_reparam_check.disabled = population != null
	if population != null and reparam:
		reparam = false
		_reparam_check.set_pressed_no_signal(false)
	_update_description()
	_setup_params()
	recompute()


## β_gh da WAIFW pela grade (como se o usuário a editasse).
func set_waifw(g: int, h: int, value: float) -> void:
	_params.waifw.set_entry(g, h, value)


## Parâmetro de uma espécie pela aba (como se o usuário o editasse).
func set_species_param(g: int, pid: String, value: float) -> void:
	_params.set_species_value(g, pid, value)


func indicator_text(key: String) -> String:
	return _indicators.value_text(key)


func _setup_params() -> void:
	_params.setup(definition, values, density, vital, reparam, population)


func _update_description() -> void:
	if definition == null:
		return
	_description.text = tr(definition.description_key)
	if population != null:
		_description.text += "\n" + tr(population.description_key)
	elif _abm_panel.config.map != null:
		_description.text += "\n" + tr(_abm_panel.config.map.description_key)


## Converte a WAIFW entre frequência e densidade (β_gh ÷ N_h ao ir para densidade).
func _scale_waifw(to_frequency: bool) -> void:
	for h in population.count():
		var n_h := maxf(1.0, float(population.values_for(definition, h, values)["N"]))
		for g in population.count():
			population.set_beta(g, h, population.beta(g, h) * (n_h if to_frequency else 1.0 / n_h))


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
	_update_description()
	_setup_params()
	recompute()


func set_density(on: bool) -> void:
	if on == density:
		return
	density = on
	_transmission.select(1 if on else 0)
	var n := float(values["N"])
	_scale_transmission(1.0 / n if on else n)
	if population != null:
		_scale_waifw(not on)
	_setup_params()
	recompute()


func set_vital(on: bool) -> void:
	vital = on
	_vital_check.set_pressed_no_signal(on)
	values["mu"] = DEFAULT_MU if on else 0.0
	if population != null:
		for d in population.species_params:
			d.erase("mu")
	_setup_params()
	recompute()


func set_reparam(on: bool) -> void:
	reparam = on and population == null
	_reparam_check.set_pressed_no_signal(reparam)
	_setup_params()
	recompute()


func set_abm_enabled(on: bool) -> void:
	abm_enabled = on
	if _abm_panel.enabled != on:
		_abm_panel.set_enabled(on)
	recompute()


func set_chart_mode(mode: int) -> void:
	chart_mode = mode
	_chart_tabs.current_tab = mode
	_update_chart()


## Sem ABM, move o cursor sobre a EDO. Com ABM, só avança: roda a simulação de
## agentes até `time` (voltar exige reiniciar com a mesma seed).
func set_cursor(time: float) -> void:
	if _abm_active():
		_seek_target = time
		_seek(SEEK_SYNC_MS)
		return
	cursor_t = clampf(time, 0.0, _t_end())
	_update_cursor()


func _seek(budget_ms: float) -> void:
	var start := Time.get_ticks_usec()
	while abm.sim.t < _seek_target - 1e-9 and not abm.sim.done():
		abm.sim.substep()
		if (Time.get_ticks_usec() - start) / 1000.0 > budget_ms:
			break
	if abm.sim.t >= _seek_target - 1e-9 or abm.sim.done():
		_seek_target = -1.0
	cursor_t = abm.sim.t
	_refresh_abm_views()


func _abm_active() -> bool:
	return abm_enabled and abm.sim != null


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
	model = CompiledModel.new(definition, p, density, population)
	if model.error != "":
		warnings.append(tr("WARN_MODEL_ERROR") % model.error)
		_warnings.text = "\n".join(warnings)
		return
	if abm_enabled:
		model = abm.prepare(model, _abm_panel.config, effective_dt)
		p.merge(model.params, true)
	_setup_actions()
	timeline = abm.plan(model, _abm_panel.config, effective_dt, t_max)
	abm.timeline = timeline
	recorder = OdeRK4.integrate(model, t_max, effective_dt)
	summary = Summary.compute(model, recorder)
	free_recorder = null
	var config := _abm_panel.config
	if Intervention.resolve(config.actions, population).size() < config.actions.size():
		warnings.append(tr("WARN_GATHERINGS"))
	if not timeline.represented:
		warnings.append(tr("WARN_CULLING"))
		summary["averted"] = NAN
		_integrate_events(t_max)
	elif not config.actions.is_empty():
		_integrate_actions(t_max)
	recorder.rt.resize(recorder.t.size())
	_flux_scale = 0.0
	for i in recorder.t.size():
		var current := timeline.model_for(recorder.t[i], recorder.states[i])
		recorder.rt[i] = R0Ngm.compute(current, recorder.states[i])
		for f in current.transition_fluxes(recorder.states[i]):
			_flux_scale = maxf(_flux_scale, f)
	var r0: float = summary["r0_ngm"]
	if r0 < 1.0:
		warnings.append(tr("WARN_R0_BELOW_1"))
	elif summary["rv"] < 1.0:
		warnings.append(tr("WARN_RV_BELOW_1"))
	if population == null and float(p["I0"]) > float(p["N"]):
		warnings.append(tr("WARN_I0_GT_N"))
	if recorder.clipped:
		warnings.append(tr("WARN_CLIPPED"))
	if density:
		warnings.append(tr("WARN_DENSITY"))
	if definition.has_parameter("epsilon") and summary["critical_coverage"] > 1.0:
		warnings.append(tr("WARN_PC_UNREACHABLE"))
	_restart_abm(warnings)
	_warnings.text = "\n".join(warnings)
	_diagram.setup(definition, p, density)
	_equations.show_model(definition, p, density, model)
	_update_chart()
	if _abm_active():
		_refresh_abm_views()
	else:
		cursor_t = minf(cursor_t, _t_end())
		_update_cursor()


## Medidas com efeito no modelo e no mapa atuais, para a EDO e o ABM.
func _setup_actions() -> void:
	var config := _abm_panel.config
	var with_places := abm_enabled and config.map != null
	var moves := []
	for g in model.species:
		moves.append(config.profile(g).movement)
	var animals := population == null and abm_enabled and ANIMAL_MOVEMENTS.has(moves[0])
	var routine := moves.has(AbmConfig.Movement.ROUTINE)
	var pens := with_places and moves.has(AbmConfig.Movement.CONFINED)
	var exposure := CompiledModel.exposure_transition(definition) >= 0
	# Sem população definida, os indivíduos são genéricos, a menos que vivam como animais.
	var people := population.people if population != null else PackedByteArray([1])
	var human := people.has(1) and not animals
	var available := [CompiledModel.vaccine_transition(definition) >= 0, human, true, with_places and routine, _can_cull(routine),
		human, human, true, exposure, exposure and human, pens]
	var names := population.species_names if population != null and population.count() > 1 else PackedStringArray()
	var cullable := population.cullable if population != null else PackedByteArray([1])
	if _actions_panel.needs_setup(names, available, cullable, people):
		_actions_panel.setup(names, available, cullable, people)
	config.actions = _actions_panel.effective()


## O abate só existe para animais. Sem população definida, os indivíduos são genéricos, a menos
## que tenham rotina de casa e trabalho: aí são pessoas.
func _can_cull(routine: bool) -> bool:
	return population.cullable.has(1) if population != null else not routine


## Integra a EDO com as ações. `free_recorder` é a mesma epidemia sem as medidas, com os
## eventos; só com eventos, sem eles. Em `summary`, pico e casos são os com as ações; as demais
## grandezas (R₀, tamanho final teórico...) são as da epidemia sem elas.
func _integrate_actions(t_max: float) -> void:
	var actions := _abm_panel.config.actions
	var measures := Intervention.only_events(actions).size() < actions.size()
	free_recorder = recorder
	var with_events := _integrate_events(t_max)
	if measures:
		free_recorder = with_events
		summary["free_peak"] = _infectious_peak(free_recorder).y
		summary["free_cases"] = free_recorder.cumulative[-1]
		recorder = timeline.integrate(t_max, effective_dt)
		summary["averted"] = summary["free_cases"] - recorder.cumulative[-1]
	else:
		recorder = with_events
	var peak := _infectious_peak(recorder)
	summary["peak_t"] = peak.x
	summary["peak_value"] = peak.y
	summary["final_size_obs"] = (recorder.cumulative[-1] + summary["infected_initial"]) / float(model.expression_vars()["N"])


## A epidemia só com os eventos (sem nenhum: a de `recorder`, sem ações), e o que eles
## acrescentam, em `summary`.
func _integrate_events(t_max: float) -> Recorder:
	var events := Intervention.only_events(_abm_panel.config.actions)
	if events.is_empty():
		return recorder
	var event_config := _abm_panel.config.copy()
	event_config.actions = events
	var out := abm.plan(model, event_config, effective_dt, t_max).integrate(t_max, effective_dt)
	summary["event_cases"] = out.cumulative[-1] - recorder.cumulative[-1]
	summary["event_peak"] = _infectious_peak(out).y - _infectious_peak(recorder).y
	return out


func _infectious_peak(rec: Recorder) -> Vector2:
	return AbmMetrics.peak(Summary.infectious_series(model, rec), rec.t)


func _restart_abm(warnings: PackedStringArray) -> void:
	clear_selection()
	_world.setup(definition, _abm_panel.config, model.species,
		population.species_ids if population != null else PackedStringArray())
	_indicators.set_abm_visible(abm_enabled)
	_abm_report.get_parent().visible = abm_enabled
	_world.get_parent().visible = abm_enabled
	_level_select.visible = abm_enabled
	if not abm_enabled:
		set_world_level(WorldView.Level.OVERVIEW)
		abm.stop()
		return
	abm.restart(model, _abm_panel.config, effective_dt, float(values["t_max"]))
	cursor_t = 0.0
	_seek_target = -1.0
	if abm.error != "":
		warnings.append(tr("WARN_ABM_OFF") % abm.error)
		return
	var saturation := abm.sim.contact_saturation()
	if saturation > SATURATION_WARNING:
		warnings.append(tr("WARN_SATURATION") % Fmt.pct(saturation))
	_warn_capacity(warnings)


## Avisa se alguma espécie passa da capacidade das moradias ou baias do mapa.
func _warn_capacity(warnings: PackedStringArray) -> void:
	var map := abm.config.map
	if map == null:
		return
	if map.homes_closer_than(abm.config.radius):
		warnings.append(tr("WARN_CLOSE_HOMES"))
	for g in abm.rules.species:
		var profile := abm.config.profile(g)
		if profile.movement == AbmConfig.Movement.ROUTINE and profile.schedule_sd < 1.0:
			warnings.append(tr("WARN_SCHEDULE"))
		var kind := MovementBehavior.residence(abm.config.profile(g).movement)
		if kind < 0:
			continue
		var capacity := map.capacity(kind, abm.rules.species_id(g))
		if abm.rules.species_agents[g] > capacity:
			warnings.append(tr("WARN_CAPACITY") % [abm.rules.species_agents[g], capacity, tr(WorldMap.KIND_NAMES[kind])])


## Reinicia só o ABM (mesma seed), mantendo a EDO.
func restart_abm() -> void:
	if not abm_enabled or model == null:
		return
	clear_selection()
	abm.restart(model, _abm_panel.config, effective_dt, float(values["t_max"]))
	cursor_t = 0.0
	_seek_target = -1.0
	_refresh_abm_views()


## Nível do mapa. Fora da visão geral, os painéis dão lugar ao mapa; gráfico e ficha vão
## para uma coluna estreita. Não mexe na rodada.
func set_world_level(level: WorldView.Level) -> void:
	var large := level != WorldView.Level.OVERVIEW
	for panel: Control in _side_panels:
		panel.visible = not large
	_side.visible = large
	for part: Control in [_chart_tabs, _chart, _style_legend]:
		part.reparent(_side if large else _center, false)
	if not large:
		_center.move_child(_time, -1)
	_description.reparent(_center if large else _root, false)
	if not large:
		_root.move_child(_description, 1)
	# Na coluna estreita, a legenda quebra em linhas.
	_style_legend.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if large else TextServer.AUTOWRAP_OFF
	_inspector.reparent(_side if large else _right_box, false)
	_inspector.get_parent().move_child(_inspector, 0)
	_world.set_level(level)
	_level_select.select(level)


## Mostra a ficha do indivíduo e destaca a cadeia dele no mapa (−1 = fecha).
func inspect(id: int) -> void:
	if id < 0 or not _abm_active():
		clear_selection()
		return
	var names := population.species_names if population != null else PackedStringArray()
	var history := _inspector.show_agent(abm.sim, id, definition, names)
	var chain := history.ancestors.duplicate()
	chain.append_array(history.descendants)
	_world.select(id, chain)


func clear_selection() -> void:
	_inspector.clear()
	_world.select(-1)


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and _world.level != WorldView.Level.OVERVIEW:
		set_world_level(WorldView.Level.OVERVIEW)
		get_viewport().set_input_as_handled()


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
	var run: Recorder = abm.sim.recorder if _abm_active() else null
	var ens: Dictionary = abm.ensemble_result if _abm_active() else {}
	match chart_mode:
		0:
			var n_comp := definition.compartments.size()
			for s in model.slot_count():
				var c := definition.compartments[s % n_comp]
				var color := WorldView.species_color(c.color, s / n_comp)
				var label := c.id
				var name := tr(c.name_key)
				if population != null:
					label = "%s (%s)" % [c.id, tr(population.species_names[s / n_comp])]
					name = label
				series.append({"name": name, "color": color, "shape": c.shape, "values": recorder.totals[s]})
				# Com várias espécies, a leitura do cursor mostra só a EDO (senão são 3 linhas por slot).
				var readout := population == null
				if run != null:
					series.append(_abm_series(color, c.shape, label, run.totals[s], run.t))
					series[-1]["readout"] = readout
				if ens.has("mean"):
					series.append(_mean_series(color, c.shape, label, ens["mean"][s], ens["lo"][s], ens["hi"][s], ens["t"]))
					series[-1]["readout"] = readout
				var endemic: Dictionary = summary.get("endemic", {})
				if population == null and endemic.has(c.id) and c.is_infectious():
					refs.append({"value": endemic[c.id], "color": c.color.lightened(0.3),
						"label": tr("CHART_ENDEMIC_REF") % c.id})
			if free_recorder != null:
				var c := _first_infectious()
				series.append({"name": tr("CHART_FREE" if summary.has("averted") else "CHART_NO_EVENTS") % c.id, "color": Color(0.75, 0.75, 0.8), "shape": c.shape,
					"values": Summary.infectious_series(model, free_recorder), "width": 1.0, "markers": false})
			y_label = tr("CHART_Y_INDIVIDUALS")
		1:
			var c := _first_infectious()
			series.append({"name": tr("CHART_INCIDENCE_SERIES"), "color": c.color, "shape": c.shape,
				"values": recorder.incidence})
			if run != null:
				series.append(_abm_series(c.color, c.shape, tr("CHART_INCIDENCE_SHORT"), run.incidence, run.t))
			if ens.has("inc_mean"):
				series.append(_mean_series(c.color, c.shape, tr("CHART_INCIDENCE_SHORT"), ens["inc_mean"], ens["inc_lo"],
					ens["inc_hi"], ens["t"]))
			y_label = tr("CHART_Y_INCIDENCE")
		2:
			series.append({"name": "Rₜ", "color": Color(0.98, 0.84, 0.45), "shape": "diamond", "values": recorder.rt})
			if run != null:
				series.append({"name": tr("CHART_RT_COHORT"), "color": Color(0.98, 0.84, 0.45).lightened(0.3),
					"shape": "diamond", "values": AbmMetrics.cohort_rt(abm.sim), "t": run.t, "width": 1.0,
					"markers": false})
			refs.append({"value": 1.0, "color": Color(0.9, 0.4, 0.4), "label": tr("CHART_RT_THRESHOLD")})
			y_label = tr("CHART_Y_RT")
	_chart.marks = _action_marks()
	_chart.set_data(recorder.t, series, refs, tr("CHART_X"), y_label)
	_chart.tooltip_text = tr(CHART_KEYS[chart_mode] + "_TIP")
	_style_legend.visible = run != null
	var replicas := _abm_panel.config.replicas
	_style_legend.text = tr("CHART_STYLE_LEGEND") % replicas if replicas > 0 else tr("CHART_STYLE_LEGEND_RUN")


func _abm_series(color: Color, shape: String, label: String, values_abm: PackedFloat64Array,
		t: PackedFloat64Array) -> Dictionary:
	return {"name": tr("CHART_ABM_RUN") % label, "color": color.lightened(0.25), "shape": shape, "values": values_abm,
		"t": t, "width": 1.0, "legend": false, "markers": false}


func _mean_series(color: Color, shape: String, label: String, mean: PackedFloat64Array, lo: PackedFloat64Array,
		hi: PackedFloat64Array, t: PackedFloat64Array) -> Dictionary:
	return {"name": tr("CHART_ABM_MEAN") % label, "color": color, "shape": shape, "values": mean, "t": t,
		"band_lo": lo, "band_hi": hi, "dashed": true, "width": 1.5, "legend": false, "markers": false}


## Início de cada medida, para o gráfico.
func _action_marks() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for a in _abm_panel.config.actions:
		out.append({"t": a.begin(), "end": a.end(), "label": tr(ActionsPanel.KIND_KEYS[a.kind])})
	return out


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
	_diagram.set_state(timeline.model_for(recorder.t[idx], x).transition_fluxes(x), _flux_scale, _by_compartment(model.compartment_totals(x)))
	_chart.set_cursor(cursor_t)
	_time.set_time(cursor_t, _t_end(), _abm_active() and abm.config.map != null)
	var names := population.species_names if population != null else PackedStringArray()
	_indicators.show_summary(summary, recorder.rt[idx], float(model.expression_vars()["N"]), definition, names)


## Soma os slots de todas as espécies por compartimento (diagrama).
func _by_compartment(slots: PackedFloat64Array) -> PackedFloat64Array:
	var n_comp := definition.compartments.size()
	var out := PackedFloat64Array()
	out.resize(n_comp)
	for s in slots.size():
		out[s % n_comp] += slots[s]
	return out


func _process(delta: float) -> void:
	if _dirty:
		_dirty = false
		recompute()
	if _abm_active():
		if _seek_target >= 0.0:
			_seek(SEEK_FRAME_MS)
		elif playing:
			abm.advance(delta * speed * TimeControls.DAYS_PER_SECOND, delta)
			if abm.sim.done():
				playing = false
				_time.set_playing(false)
		cursor_t = abm.sim.t
		_world.show_sim(abm.sim, abm.alpha)
		_ui_timer -= delta
		if _ui_timer <= 0.0:
			_ui_timer = UI_INTERVAL
			_refresh_abm_views()
		return
	if playing:
		cursor_t += delta * speed * TimeControls.DAYS_PER_SECOND
		if cursor_t >= _t_end():
			cursor_t = _t_end()
			playing = false
			_time.set_playing(false)
		_update_cursor()


## Gráfico, cursor, indicadores e quadro do ABM no tempo atual da simulação.
func _refresh_abm_views() -> void:
	if not _abm_active():
		return
	_world.show_sim(abm.sim, abm.alpha)
	_update_chart()
	_update_cursor()
	_update_abm_info()
	if _inspector.agent >= 0:
		inspect(_inspector.agent)


func _update_abm_info() -> void:
	if not _abm_active():
		return
	var sim := abm.sim
	var rules := abm.rules
	var rest := definition.compartment_index(definition.initial["remainder"])
	var beta_c := sim.per_contact_rate(rest, 0) if rules.contact_dest[rest].size() > 0 else 0.0
	# Com abate, a EDO exibida é a sem medidas: não se compara com o ABM.
	var ode_peak := Vector2(summary["peak_t"], summary["peak_value"]) if timeline.represented else Vector2(NAN, NAN)
	var extinction := _extinction_theory()
	var info := {
		"cbar": abm.contacts_mean, "beta_c": beta_c, "beta_implied": sim.implied_beta(),
		"r0_run": AbmMetrics.emergent_r0(sim), "result": abm.ensemble_result, "progress": abm.ensemble_progress(),
		"replicas": abm.config.replicas, "ode_peak": ode_peak, "extinction_theory": extinction,
		"r0_expected": summary["index_cases_expected"] if abm.config.calibrated and abm.config.actions.is_empty() else NAN,
	}
	_indicators.show_abm(info)
	_indicators.show_actions(summary, abm.ensemble_result.get("baseline", {}))
	var names := population.species_names if population != null and population.count() > 1 else PackedStringArray()
	_indicators.show_places(abm.ensemble_result.get("places", AbmMetrics.infections_by_place(sim)), abm.factors, abm.cv2,
		names, true, abm.contacts_error)
	var period := 0.0
	for ci in rules.compartments:
		var exit_rate := 0.0
		for r in rules.clock_rate[ci]:
			exit_rate += r
		if rules.infectivity[ci] > 0.0 and exit_rate > 0.0:
			period += 1.0 / exit_rate
	var beta := 0.0
	if population != null:
		beta = population.beta(0, 0)
	else:
		for p in definition.parameters:
			if p.transmission:
				beta = float(model.expression_vars()[p.id])
				break
	_abm_report.show_report({"config": abm.config, "species": model.species, "infectious_period": period,
		"n": sim.n, "i0": sim.index_ids.size(), "result": abm.ensemble_result, "ode_peak": ode_peak,
		"extinction_theory": extinction, "beta": beta, "beta_implied": sim.implied_beta(), "cv2": abm.cv2,
		"factors": abm.factors})
	var status := tr("ABM_STATUS") % [Fmt.num(abm.contacts_mean, 1), Fmt.num(abm.effective_rate
		/ TimeControls.DAYS_PER_SECOND, 2) if playing else "—"]
	if abm.ensemble != null:
		status += "\n" + tr("ABM_STATUS_REPLICAS") % int(round(100.0 * abm.ensemble_progress()))
	_abm_panel.set_status(status)


## Extinção precoce teórica para o ABM: q^I₀ da teoria de ramificação com média R_v
## (conta os imunes em t = 0) e a dispersão k dos superespalhadores (EQUACOES.md §8). NAN com várias espécies ou
## mais de um compartimento infeccioso.
func _extinction_theory() -> float:
	var stages: int = summary.get("offspring_m", 0)
	if model.species > 1 or stages <= 0 or not abm.config.actions.is_empty():
		return NAN
	var k := abm.config.profile(0).dispersion_k
	if k <= 0.0:
		return summary["extinction_prob"]
	var rv: float = summary["rv"]
	if is_inf(rv):
		return 0.0
	return pow(Offspring.extinction(rv, k, stages), float(summary["infected_initial"]))


## p inicial do modo livre que preserva a epidemia calibrada: p = 1 − exp(−b), com b
## a maior taxa por contato calibrada (o par mais transmissível, com várias espécies).
func _free_mode_p() -> float:
	if not _abm_active():
		return NAN
	var rest := definition.compartment_index(definition.initial["remainder"])
	var best := -1.0
	for g in model.species:
		var s := model.slot(g, rest)
		if abm.rules.contact_dest[s].is_empty():
			continue
		for h in model.species:
			best = maxf(best, abm.sim.per_contact_rate(s, 0, h))
	return NAN if best < 0.0 else 1.0 - exp(-best)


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
	_root = root

	# Quebra em mais linhas quando não cabe na janela.
	var top := HFlowContainer.new()
	top.add_theme_constant_override("h_separation", 14)
	root.add_child(top)
	var title := Label.new()
	title.text = tr("APP_TITLE")
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", Color(0.42, 0.75, 0.19))
	top.add_child(title)
	_model_select = OptionButton.new()
	_model_select.tooltip_text = tr("UI_MODEL_TIP")
	_model_select.item_selected.connect(select_model)
	top.add_child(_labeled("UI_MODEL", _model_select))
	_pop_select = OptionButton.new()
	_pop_select.tooltip_text = tr("UI_POPULATION_TIP")
	_pop_select.item_selected.connect(select_population)
	top.add_child(_labeled("UI_POPULATION", _pop_select))
	_map_select = OptionButton.new()
	_map_select.tooltip_text = tr("UI_MAP_TIP")
	_map_select.item_selected.connect(select_map)
	top.add_child(_labeled("UI_MAP", _map_select))
	_transmission = OptionButton.new()
	_transmission.add_item(tr("UI_FREQUENCY"))
	_transmission.add_item(tr("UI_DENSITY"))
	_transmission.tooltip_text = tr("UI_TRANSMISSION_TIP")
	_transmission.item_selected.connect(func(i: int) -> void: set_density(i == 1))
	top.add_child(_labeled("UI_TRANSMISSION", _transmission))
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
	var left_inner := VBoxContainer.new()
	left_inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(left_inner)
	_params = ParameterPanel.new()
	_params.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_params.values_changed.connect(func() -> void: _dirty = true)
	left_inner.add_child(_params)
	_actions_panel = ActionsPanel.new()
	_actions_panel.changed.connect(func() -> void: _dirty = true)
	left_inner.add_child(_actions_panel)
	left_inner.add_child(HSeparator.new())
	_abm_panel = AbmPanel.new()
	_abm_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_abm_panel.p_provider = _free_mode_p
	_abm_panel.changed.connect(func() -> void: _dirty = true)
	_abm_panel.enabled_changed.connect(func(on: bool) -> void:
		if on != abm_enabled:
			set_abm_enabled(on))
	left_inner.add_child(_abm_panel)
	_warnings = Label.new()
	_warnings.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_warnings.custom_minimum_size.x = 290
	_warnings.add_theme_font_size_override("font_size", 13)
	_warnings.add_theme_color_override("font_color", Color(0.96, 0.6, 0.3))
	left_box.add_child(_warnings)

	var center := VBoxContainer.new()
	_center = center
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(center)
	var world_row := HBoxContainer.new()
	world_row.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_child(world_row)
	_world = WorldView.new()
	_world.tooltip_text = tr("WORLD_TIP")
	world_row.add_child(_world)
	_world.agent_clicked.connect(inspect)
	_world.level_requested.connect(set_world_level)
	_chart_tabs = TabBar.new()
	for key in CHART_KEYS:
		_chart_tabs.add_tab(tr(key))
	_chart_tabs.tab_changed.connect(set_chart_mode)
	center.add_child(_chart_tabs)
	_chart = LineChart.new()
	_chart.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_chart.cursor_requested.connect(set_cursor)
	center.add_child(_chart)
	_style_legend = Label.new()
	_style_legend.add_theme_font_size_override("font_size", 11)
	_style_legend.add_theme_color_override("font_color", Color(0.7, 0.73, 0.8))
	center.add_child(_style_legend)
	_time = TimeControls.new()
	center.add_child(_time)
	_time.restart_pressed.connect(func() -> void:
		if _abm_active():
			restart_abm()
		else:
			set_cursor(0.0))
	_time.play_toggled.connect(func(on: bool) -> void:
		if on and _abm_active() and abm.sim.done():
			restart_abm()
		elif on and not _abm_active() and cursor_t >= _t_end():
			cursor_t = 0.0
		playing = on)
	_time.step_pressed.connect(func() -> void:
		if _abm_active():
			abm.step_once()
			_refresh_abm_views()
		else:
			set_cursor(cursor_t + 1.0))
	_time.speed_changed.connect(func(s: float) -> void: speed = s)
	_time.scrubbed.connect(set_cursor)
	_level_select = OptionButton.new()
	_level_select.tooltip_text = tr("WORLD_LEVEL_TIP")
	for key in ["WORLD_LEVEL_OVERVIEW", "WORLD_LEVEL_ENLARGED", "WORLD_LEVEL_CLOSE"]:
		_level_select.add_item(tr(key))
	_level_select.item_selected.connect(func(i: int) -> void: set_world_level(i as WorldView.Level))
	_time.add_child(_level_select)
	_side = VBoxContainer.new()
	_side.custom_minimum_size.x = SIDE_WIDTH
	_side.visible = false
	body.add_child(_side)

	var right := _panel(390)
	body.add_child(right)
	var right_scroll := ScrollContainer.new()
	right_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right.add_child(right_scroll)
	var right_box := VBoxContainer.new()
	right_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_scroll.add_child(right_box)
	_right_box = right_box
	_inspector = Inspector.new()
	_inspector.closed.connect(clear_selection)
	right_box.add_child(_inspector)
	_side_panels = [top, left, right]
	right_box.add_child(_header("PANEL_DIAGRAM"))
	_diagram = CompartmentDiagram.new()
	_diagram.custom_minimum_size = Vector2(370, 200)
	_diagram.tooltip_text = tr("DIAGRAM_TIP")
	right_box.add_child(_diagram)
	right_box.add_child(_header("PANEL_EQUATIONS"))
	_equations = EquationView.new()
	_equations.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_box.add_child(_equations)
	right_box.add_child(_header("PANEL_INDICATORS"))
	_indicators = IndicatorsPanel.new()
	right_box.add_child(_indicators)
	var report_box := VBoxContainer.new()
	right_box.add_child(report_box)
	report_box.add_child(_header("PANEL_ABM_REPORT"))
	_abm_report = AbmReport.new()
	_abm_report.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	report_box.add_child(_abm_report)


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


## Rótulo e seletor juntos, para não se separarem quando a barra quebra de linha.
func _labeled(key: String, control: Control) -> HBoxContainer:
	var box := HBoxContainer.new()
	box.add_child(_label(key))
	box.add_child(control)
	return box


func _header(key: String) -> Label:
	var l := Label.new()
	l.text = tr(key)
	l.add_theme_font_size_override("font_size", 15)
	l.add_theme_color_override("font_color", Color(0.39, 0.61, 1.0))
	return l
