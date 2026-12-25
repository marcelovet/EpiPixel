extends TestCase
## Registro de cada infecção (início, fase infecciosa, fim e quem transmitiu), para a exportação.


func _run(model_id: String, population: String = "", days: float = 120.0, actions: Array[Intervention] = [], vital: bool = false) -> AbmSim:
	var s := Scenario.new(model_id)
	if population != "":
		s.population = Population.load_file("res://data/populacoes/%s.json" % population)
		s.use_population_profiles()
	s.set_vital(vital)
	if vital:
		s.values["mu"] = 0.02
	s.actions = actions
	s.config.actions = s.effective_actions()
	var rules := AbmRules.new(CompiledModel.new(s.definition, s.model_values(), s.density, s.population))
	var c_bar := AbmCalibration.measure(rules, s.config, 0.1, 1)
	var sim := AbmSim.new(rules, s.config, 0.1, days, 5, c_bar)
	sim.run()
	return sim


## Vale para toda rodada: uma linha por infecção, tempos em ordem e contagens iguais às da tela.
func _check(sim: AbmSim, label: String) -> void:
	var first := sim.index_ids.size()
	var rows := sim.case_agent.size()
	assert_eq(rows, first + sim.ev_t.size(), "%s: uma linha por infecção" % label)
	var bad := 0
	var ongoing := 0
	for r in rows:
		var began := sim.case_t[r]
		var stop := INF if is_nan(sim.case_end[r]) else sim.case_end[r]
		if sim.case_reason[r] == AbmSim.CaseEnd.ONGOING:
			ongoing += 1
		if (sim.case_reason[r] == AbmSim.CaseEnd.ONGOING) != is_inf(stop) or stop < began:
			bad += 1
		if not is_nan(sim.case_onset[r]) and (sim.case_onset[r] < began or sim.case_onset[r] > stop):
			bad += 1
		if r >= first and (sim.case_t[r] != sim.ev_t[r - first] or sim.case_agent[r] != sim.ev_infectee[r - first]):
			bad += 1
		var source := sim.case_source[r]
		if r >= first and (source < 0) != (sim.ev_infector[r - first] < 0):
			bad += 1
		if source >= 0:
			var over := INF if is_nan(sim.case_end[source]) else sim.case_end[source]
			if source >= r or sim.case_agent[source] != sim.ev_infector[r - first] or is_nan(sim.case_onset[source]) \
					or sim.case_onset[source] > began or over < began:
				bad += 1
	assert_eq(bad, 0, "%s: linhas incoerentes" % label)
	var infected := 0
	for s in sim.rules.slots:
		infected += sim.counts[s] if sim.rules.infected[s] == 1 else 0
	assert_eq(ongoing, infected, "%s: em curso = infectados no fim" % label)


func test_every_model_keeps_a_coherent_record() -> void:
	for id: String in ["sir", "sis", "sirs", "seir", "sirv_leaky", "sirv_aon"]:
		var sim := _run(id, "", 60.0)
		assert_true(sim.ev_t.size() > 0, "%s: houve infecções" % id)
		_check(sim, id)


func test_latent_period_is_recorded() -> void:
	var sim := _run("seir")
	var latent := 0.0
	var count := 0
	for r in sim.case_agent.size():
		if not is_nan(sim.case_onset[r]) and r >= sim.index_ids.size():
			latent += sim.case_onset[r] - sim.case_t[r]
			count += 1
	var expected := 1.0 / float(sim.rules.model.expression_vars()["sigma"])
	assert_rel(latent / count, expected, 0.15, "período latente médio")


func test_deaths_and_culling_end_the_infection() -> void:
	var dying := _run("sis", "", 100.0, [], true)
	_check(dying, "SIS com mortes")
	assert_true(dying.case_reason.has(AbmSim.CaseEnd.DEATH) and dying.case_reason.has(AbmSim.CaseEnd.RECOVERED), "mortes e curas")
	var cull := Intervention.new(Intervention.Kind.CULLING)
	cull.start = 5.0
	var farm := _run("sir", "fazenda", 60.0, [cull] as Array[Intervention])
	_check(farm, "abate")
	assert_true(farm.case_reason.has(AbmSim.CaseEnd.CULLED), "abatidos")


func test_imported_cases_have_no_source_and_homes_are_named() -> void:
	var arrivals := Intervention.new(Intervention.Kind.TRAVELLERS)
	arrivals.start = 0.0
	var sim := _run("sir", "vila_rural", 40.0, [arrivals] as Array[Intervention])
	_check(sim, "viajantes")
	var imported := 0
	for e in sim.ev_t.size():
		if sim.ev_source_species[e] < 0:
			imported += 1
			assert_eq(sim.case_source[sim.index_ids.size() + e], -1, "de fora")
	assert_true(imported > 0, "chegaram viajantes")
	var homes := 0
	for z in sim.case_home:
		homes += 1 if z >= 0 and sim.config.map.kind[z] == WorldMap.Kind.HOME else 0
	assert_true(homes > 0, "moradia das pessoas")
