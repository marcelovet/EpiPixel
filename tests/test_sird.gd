extends TestCase
## Modelo com morte pela doença: soluções exatas da EDO, agentes e referência com população
## que diminui, e o que acontece com quem morre.

const SimTests := preload("res://tests/test_abm_sim.gd")
const LETHAL := {"beta": 0.6, "gamma": 0.05, "alpha": 0.15, "I0": 20}


func _model(over: Dictionary = {}, density: bool = false) -> CompiledModel:
	var def := ModelLoader.load_model("res://models/sird.json")
	var params := def.param_defaults()
	params.merge(over, true)
	return CompiledModel.new(def, params, density)


func _mixed() -> AbmConfig:
	var c := AbmConfig.new()
	c.movement = AbmConfig.Movement.WELL_MIXED
	c.seed = 34
	return c


func _sim(over: Dictionary, config: AbmConfig, days: float = 60.0) -> AbmSim:
	var rules := AbmRules.new(_model(over))
	return AbmSim.new(rules, config, 0.1, days, config.seed, AbmCalibration.measure(rules, config, 0.1, config.seed))


func test_r0_and_fatality() -> void:
	var m := _model()
	var s := Summary.compute(m, OdeRK4.integrate(m, 100.0, 0.1))
	assert_near(s["r0_ngm"], 0.3 / 0.15, 1e-12, "R₀ = β/(γ + α)")
	assert_near(s["r0_analytic"], s["r0_ngm"], 1e-12, "fórmula")
	assert_near(s["fatality"][0], 1.0 / 3.0, 1e-12, "letalidade = α/(γ + α)")
	# Com k estágios, morre-se em qualquer um deles: sobrevive quem passa por todos.
	var k3 := _model({"k_I": 3})
	var survive := pow(0.3 / 0.35, 3)
	assert_near(Summary.compute(k3, OdeRK4.integrate(k3, 10.0, 0.1))["fatality"][0], 1.0 - survive, 1e-12, "k = 3")
	var sir := CompiledModel.new(ModelLoader.load_model("res://models/sir.json"), {})
	assert_true(Summary.compute(sir, OdeRK4.integrate(sir, 10.0, 0.1))["fatality"].is_empty(), "SIR não tem letalidade")


## d ln S = (β/α) d ln N (frequência): S∞/S₀ = (N∞/N₀)^(β/α), e morre a fração α/(γ + α) dos infectados.
func test_ode_final_state_is_exact() -> void:
	for over: Dictionary in [{}, LETHAL, {"alpha": 0.1}]:
		var m := _model(over)
		var rec := OdeRK4.integrate(m, 3000.0, 0.1)
		var last: PackedFloat64Array = rec.states[-1]
		var n0: float = m.group_vars(0)["N"]
		var alive := m.alive_total(last)
		assert_rel(last[0], (n0 - m.group_vars(0)["I0"]) * pow(alive / n0, m.group_vars(0)["beta"] / m.group_vars(0)["alpha"]), 1e-5, "S∞ %s" % over)
		var fatality: float = Summary.compute(m, rec)["fatality"][0]
		assert_rel(last[3], fatality * (n0 - last[0]), 1e-5, "mortos %s" % over)
		assert_near(Summary.compute(m, rec)["deaths"][0], last[3], 1e-9)


## O tamanho final na tela confere com a EDO, por frequência e densidade, com qualquer k.
func test_final_size_theory() -> void:
	for density: bool in [false, true]:
		for over: Dictionary in [{}, LETHAL, {"alpha": 0.3}, {"alpha": 0.0}, {"k_I": 3}, {"alpha": 1.0, "gamma": 0.005, "beta": 2.0}]:
			var values := {"beta": 0.3}
			values.merge(over, true)
			if density:
				values["beta"] /= 1000.0
			var m := _model(values, density)
			var s := Summary.compute(m, OdeRK4.integrate(m, 3000.0, 0.1))
			assert_near(s["final_size_theory"], s["final_size_obs"], 1e-5, "%s, densidade %s" % [over, density])
	var births := _model({"mu": 0.01})
	assert_true(is_nan(Summary.compute(births, OdeRK4.integrate(births, 10.0, 0.1))["final_size_theory"]), "com nascimentos não vale")


## Os nascimentos (μN, com N dos vivos) não repõem quem morre da doença: a população some.
func test_births_do_not_replace_disease_deaths() -> void:
	var m := _model({"mu": 0.01})
	var rec := OdeRK4.integrate(m, 3000.0, 0.1)
	assert_near(m.alive_total(rec.states[-1]), 3.95, 0.01, "vivos no dia 3000")
	assert_true(Summary.compute(m, rec)["endemic"].is_empty(), "sem equilíbrio")


## Por densidade, a população menor já diminui os contatos: vale a equação clássica do tamanho final.
func test_density_final_size() -> void:
	var m := _model({"beta": 0.3 / 1000.0}, true)
	var last: PackedFloat64Array = OdeRK4.integrate(m, 3000.0, 0.1).states[-1]
	assert_rel(last[0], 995.0 * exp(-2.0 * (1000.0 - last[0]) / 1000.0), 1e-5)


## Com 3/4 dos casos morrendo, dividir pela população inicial erra muito: os agentes, a
## referência e a EDO precisam concordar.
func test_agents_and_reference_follow_the_ode() -> void:
	for density: bool in [false, true]:
		var over := LETHAL.duplicate()
		if density:
			over["beta"] = 0.6 / 1000.0
		var m := _model(over, density)
		var ode := OdeRK4.integrate(m, 150.0, 0.1)
		var rules := AbmRules.new(m)
		var c := _mixed()
		var e := Ensemble.new(rules, c, 0.1, 150.0, AbmCalibration.measure(rules, c, 0.1, 34), 100)
		e.reference_runs = 1000
		e.start()
		e.wait()
		var peaks := IndicatorsPanel._mean_se(e.result["peaks"])
		var reference := IndicatorsPanel._mean_se(e.result["reference"]["peaks"])
		var deaths := IndicatorsPanel._mean_se(e.result["deaths"])
		print("    densidade %s: suscetíveis no fim ABM %.1f, EDO %.1f; mortos %.1f, %.1f; pico %.1f, referência %.1f" % [
			density, e.result["mean"][0][-1], ode.totals[0][-1], deaths.x, ode.totals[3][-1], peaks.x, reference.x])
		assert_near(e.result["mean"][0][-1], ode.totals[0][-1], 6.0, "suscetíveis no fim")
		assert_rel(deaths.x, ode.totals[3][-1], 0.02, "mortos")
		assert_near(peaks.x, reference.x, 0.01 * reference.x + 3.0 * Vector2(peaks.y, reference.y).length(), "pico")


func test_the_dead_stay_where_they_died() -> void:
	var c := AbmConfig.new()
	c.seed = 3
	var sim := _sim(LETHAL, c)
	var places := {}
	while not sim.done():
		sim.substep()
		for i in sim.n:
			if sim.comp[i] == 3:
				var here := Vector2(sim.px[i], sim.py[i])
				if places.has(i):
					assert_eq(here, places[i], "morto que anda")
					assert_eq(Vector2(sim.prev_x[i], sim.prev_y[i]), here, "desenhado parado")
				places[i] = here
	assert_true(places.size() > 300, "houve mortes")
	assert_eq(sim.counts[3], places.size(), "ninguém volta")


func test_case_list_tells_death_from_recovery() -> void:
	var sim := _sim(LETHAL, _mixed(), 150.0)
	sim.run()
	assert_eq(sim.case_reason.count(AbmSim.CaseEnd.DISEASE_DEATH), sim.counts[3], "mortos")
	assert_eq(sim.case_reason.count(AbmSim.CaseEnd.RECOVERED), sim.counts[2], "curados")
	assert_eq(RunExport.END_REASONS[AbmSim.CaseEnd.DISEASE_DEATH], "disease_death")
	assert_eq(RunExport.END_REASONS.size(), AbmSim.CaseEnd.size())


## Quem morreu não usa máscara nem é abatido.
func test_the_dead_do_not_count_in_the_costs() -> void:
	var mask := Intervention.new(Intervention.Kind.MASK)
	mask.start = 0.0
	mask.duration = 1000.0
	mask.coverage = 1.0
	mask.efficacy = 0.0
	var c := _mixed()
	c.actions = [mask] as Array[Intervention]
	var sim := _sim(LETHAL, c, 100.0)
	sim.run()
	var alive := 0.0
	for k in range(1, sim.recorder.t.size()):
		alive += (1000.0 - sim.recorder.totals[3][k]) * (sim.recorder.t[k] - sim.recorder.t[k - 1])
	assert_rel(sim.control.mask_days, alive, 0.01, "pessoas-dia de máscara")
	var cull := Intervention.new(Intervention.Kind.CULLING)
	cull.start = 20.0
	cull.duration = 1000.0
	cull.rate = 0.2
	c.actions = [cull] as Array[Intervention]
	sim = _sim(LETHAL, c, 100.0)
	sim.run()
	assert_true(sim.control.culled > 0, "houve abate")
	assert_eq(sim.case_reason.count(AbmSim.CaseEnd.DISEASE_DEATH), sim.counts[3], "morto não é abatido")


## α = 0 é o SIR: mesma EDO e, nos agentes, a mesma rodada.
func test_without_fatality_it_is_the_sir() -> void:
	var sird := _sim({"alpha": 0.0}, _mixed())
	var rules := SimTests.rules_for("sir", {})
	var sir := AbmSim.new(rules, _mixed(), 0.1, 60.0, 34, sird.c_bar)
	sird.run()
	sir.run()
	assert_eq(sird.recorder.cumulative, sir.recorder.cumulative)


## Letalidade, mortes e a linha do Comparador só aparecem quando a doença mata.
func test_screens_show_deaths() -> void:
	var scene: Control = load("res://scenes/main.tscn").instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(scene)
	for path in scene._paths.size():
		scene.select_model(path)
		var lethal: bool = scene.definition.id == "sird"
		for key: String in ["IND_FATALITY", "IND_DEATHS", "IND_ABM_DEATHS"]:
			assert_eq((scene._indicators._values[key] as Label).visible, lethal, "%s em %s" % [key, scene.definition.id])
		assert_eq(scene._summary.text.contains("Mortes pela doença: "), lethal, scene.definition.id)
		assert_eq(scene._vital_check.tooltip_text.contains("não repõem"), lethal, "ajuda dos nascimentos em %s" % scene.definition.id)
		if lethal:
			assert_eq(scene._indicators.value_text("IND_DEATHS"), "291 (29,1% da população)")
			assert_eq(scene._indicators.value_text("IND_FATALITY"), "33,3%")
	scene.queue_free()


func test_comparator_shows_deaths() -> void:
	var c := Comparator.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(c)
	for id: String in ["sir", "sird"]:
		var s := Scenario.new(id)
		s.config.replicas = 6
		c.set_base(s)
		c.select_factor("gamma")
		c.set_value(0.2)
		c.apply_now()
		for controller in c.controllers:
			controller.finish_ensemble_now()
		var row := c._cells.slice(24, 30)
		assert_eq(row[0].visible, id == "sird", id)
		if id == "sird":
			assert_eq(row[0].text, "291,3")
			assert_true(row[5].text.begins_with("−"), row[5].text)
	c.queue_free()


func test_extinction_formula_is_not_used_where_it_is_wrong() -> void:
	for k: int in [1, 3]:
		var m := _model({"k_I": k})
		assert_eq(is_nan(Summary.compute(m, OdeRK4.integrate(m, 50.0, 0.1))["extinction_prob"]), k > 1, "k = %d" % k)


## Com 3/4 mortos: máscaras distribuídas depois das mortes e fechamento de lugares.
func test_actions_after_the_deaths_ignore_the_dead() -> void:
	var mask := Intervention.new(Intervention.Kind.MASK)
	mask.start = 90.0
	mask.duration = 5.0
	mask.coverage = 1.0
	var work := Intervention.new(Intervention.Kind.CLOSURE)
	work.start = 90.0
	work.duration = 5.0
	work.place = WorldMap.Kind.WORK
	var c := _mixed()
	c.set_map(WorldMap.load_file("res://data/mapas/vila.json"))
	c.movement = AbmConfig.Movement.ROUTINE
	c.actions = [mask, work] as Array[Intervention]
	var sim := _sim(LETHAL, c, 96.0)
	sim.run()
	var alive: float = 1000.0 - sim.counts[3]
	assert_true(alive < 500.0, "muitos mortos: %d vivos" % alive)
	assert_rel(sim.control.mask_days, alive * 5.0, 0.05, "máscaras só para os vivos")
	assert_rel(sim.control.home_days, alive * 0.75 * 9.0 / 24.0 * 5.0, 0.12, "em casa, só os vivos")
