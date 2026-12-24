extends TestCase
## Comportamentos e eventos (Fase 3c, 2ª entrega; critérios 8 a 10) na EDO, na referência e no ABM.

const K := Intervention.Kind
const T := preload("res://tests/test_timeline.gd")
const C := preload("res://tests/test_abm_control.gd")


func _act(kind: Intervention.Kind, d: Dictionary = {}) -> Intervention:
	return T.new()._act(kind, d)


func _model(id: String = "sir", over: Dictionary = {}) -> CompiledModel:
	return T.new()._model(id, over)


func _run(m: CompiledModel, actions: Array[Intervention], t_max: float = 200.0) -> Recorder:
	return T.new()._run(m, actions, t_max)


func _sim(m: CompiledModel, actions: Array[Intervention], seed: int, t_max: float) -> AbmSim:
	return C.new()._sim(C.new()._config(seed, actions), m, t_max)


## Critério 9, EDO: a fração que usa máscara é a₀·e^(−t/τ), e a adesão no fim some do R.
func test_fatigue_in_the_ode() -> void:
	for a0: float in [0.8, 1.0]:
		var actions: Array[Intervention] = [_act(K.MASK, {"start": 5.0, "coverage": a0, "efficacy": 0.5, "fatigue": 15.0})]
		var m := _model("sir", {"mu": 0.01})
		var plan := Timeline.build(m, actions, 60.0)
		var rec := plan.integrate(60.0, 0.1)
		var last := plan.models[-1]
		for day: float in [5.0, 20.0, 50.0]:
			var wearing := 0.0
			for i in last.accumulator_index:
				if last.modifiers.layer_bits[0][last.state_layer[i]] == 1:
					wearing += rec.states[int(day * 10)][i]
			assert_near(wearing, 1000.0 * a0 * exp(-(day - 5.0) / 15.0), 1e-3, "dia %.0f" % day)


## Critério 10: medo sem efeito é igual a não ter; sem atraso, λ = β·S·I/N·(1 − m·P/(P + h)).
func test_fear_in_the_ode() -> void:
	var m := _model()
	var free := OdeRK4.integrate(m, 200.0, 0.1)
	for lag: float in [0.0, 10.0]:
		var idle: Array[Intervention] = [_act(K.FEAR, {"efficacy": 0.0, "lag": lag})]
		assert_near(_run(m, idle).totals[1][500], free.totals[1][500], 1e-9, "sem efeito, atraso %.0f" % lag)
	var now: Array[Intervention] = [_act(K.FEAR, {"efficacy": 0.8, "threshold": 0.01, "lag": 0.0})]
	var plan := Timeline.build(m, now, 200.0)
	var rec := plan.integrate(200.0, 0.1)
	var i: float = rec.totals[1][300]
	var p := i / 1000.0
	assert_near(rec.incidence[300], 0.3 * rec.totals[0][300] * i / 1000.0 * (1.0 - 0.8 * p / (p + 0.01)), 1e-9)
	assert_near(R0Ngm.compute(plan.model_for(30.0, rec.states[300]), rec.states[300]),
		3.0 * rec.totals[0][300] / 1000.0 * (1.0 - 0.8 * p / (p + 0.01)), 1e-9, "Rₜ com medo")
	var peak_now := AbmMetrics.peak(rec.totals[1], rec.t).y
	assert_true(peak_now < 0.6 * 302.0, "pico menor: %.1f" % peak_now)
	# O atraso deixa a epidemia passar do ponto e gera ondas: mais de um máximo local.
	now[0].lag = 14.0
	now[0].efficacy = 0.9
	var late := _run(m, now, 300.0)
	var tops := 0
	for k in range(1, late.t.size() - 1):
		if late.totals[1][k] > late.totals[1][k - 1] and late.totals[1][k] >= late.totals[1][k + 1]:
			tops += 1
	assert_true(tops >= 2, "ondas: %d" % tops)


## Autoisolamento: só a fração a sai de circulação; R = R₀[1 − a·e·δ/(γ + δ)].
func test_self_isolation_reduces_r() -> void:
	var actions: Array[Intervention] = [_act(K.SELF_ISOLATION, {"start": 0.0, "coverage": 0.4, "rate": 0.3, "efficacy": 0.8})]
	assert_near(R0Ngm.r0(Timeline.build(_model(), actions, 10.0).models[0]), 3.0 * (1.0 - 0.4 * 0.8 * 0.3 / 0.4), 1e-9)
	# Dois isolamentos com eficácias diferentes: cada caso fica no primeiro que o alcança.
	actions.append(_act(K.ISOLATION, {"start": 0.0, "rate": 0.2, "efficacy": 0.5}))
	var alone := 0.3 / 0.3 + 0.5 * 0.3 * (0.2 / 0.3) / 0.1
	var both := 0.3 / 0.6 + (0.2 * 0.3 * (0.3 / 0.6) + 0.5 * 0.3 * (0.2 / 0.6)) / 0.1
	assert_near(R0Ngm.r0(Timeline.build(_model(), actions, 10.0).models[0]), 0.6 * alone + 0.4 * both, 1e-9)


## Critério 8: sem transmissão local, cada pessoa é sorteada por algum viajante com probabilidade
## p = 1 − e^(−ρ·duração/N), e os casos são binomiais (quase Poisson, com p pequeno).
func test_imported_cases_are_binomial() -> void:
	var m := _model("sir", {"beta": 0.0, "I0": 0})
	var actions: Array[Intervention] = [_act(K.TRAVELLERS, {"start": 5.0, "duration": 20.0, "rate": 0.6})]
	var p := 1.0 - exp(-12.0 / 1000.0)
	var rec := _run(m, actions, 40.0)
	assert_near(rec.cumulative[400], 1000.0 * p, 1e-6, "EDO")
	assert_near(rec.totals[0][400], 1000.0 * (1.0 - p), 1e-6)
	var counts := PackedFloat64Array()
	for r in 300:
		var sim := _sim(m, actions, 100 + r, 40.0)
		sim.idle_skip = true
		sim.run()
		counts.append(sim.ev_t.size())
	var expected := 1000.0 * p * (1.0 - p)
	var ci := IndicatorsPanel._mean_ci(counts)
	var variance := ((ci.z - ci.x) / 1.96) ** 2 * counts.size()
	assert_near(ci.x, 1000.0 * p, 3.5 * sqrt(expected / 300.0), "média no ABM")
	assert_near(variance, expected, 3.5 * expected * sqrt(2.0 / 299.0), "variância no ABM")
	var seir := Timeline.build(_model("seir"), actions, 40.0).at(10.0)
	assert_near(R0Ngm.r0(seir), R0Ngm.r0(_model("seir")), 1e-9, "importar não muda R₀")


## A20: o viajante que já é imune não vira caso, então a epidemia ainda acaba antes de esgotar
## os suscetíveis. Alvos do oráculo da revisão (942 casos, 17 de fora).
func test_travellers_do_not_exhaust_the_susceptibles() -> void:
	var actions: Array[Intervention] = [_act(K.TRAVELLERS, {"start": 0.0, "rate": 0.5})]
	assert_near(_run(_model(), actions).cumulative[-1], 942.0, 1.0, "EDO")
	# Todos imunes, menos os casos iniciais e 100 pessoas: 1 em 10 chegadas vira caso, no ABM e na referência.
	var m := _model("sirv_leaky", {"beta": 0.0, "I0": 0, "nu": 0.0, "omega_v": 0.0, "p0": 0.9, "epsilon": 1.0})
	actions[0].rate = 5.0
	var expected := 100.0 * (1.0 - exp(-5.0 * 20.0 / 1000.0))
	var total := 0.0
	for r in 100:
		var sim := _sim(m, actions, r, 20.0)
		sim.run()
		total += sim.control.imported
		assert_eq(sim.control.imported, sim.ev_t.size())
	assert_near(total / 100.0, expected, 3.5 * sqrt(expected / 100.0), "ABM")


## A25: na vacina leaky, o viajante também vira caso no lugar de um vacinado, com risco 1 − ε.
## Alvos da EDO: oráculo da revisão. Sem transmissão, a referência e o ABM seguem 1 − e^(−(1 − ε)ρt/N).
func test_travellers_reach_the_leaky_vaccinated() -> void:
	var actions: Array[Intervention] = [_act(K.TRAVELLERS, {"start": 0.0, "rate": 0.5})]
	var over := {"I0": 0, "nu": 0.0, "omega_v": 0.0}
	for v: Array in [[0.0, 0.5, 947.2], [0.9, 0.5, 676.7], [1.0, 0.5, 626.0], [1.0, 0.3, 839.9]]:
		over.merge({"p0": v[0], "epsilon": v[1]}, true)
		assert_near(_run(_model("sirv_leaky", over), actions).cumulative[-1], v[2], 0.5, "p₀ %.1f, ε %.1f" % [v[0], v[1]])
	assert_near(_run(_model("sirv_aon", {"I0": 0, "nu": 0.0, "omega_v": 0.0, "p0": 1.0, "epsilon": 1.0}), actions).cumulative[-1],
		0.0, 1e-9, "tudo-ou-nada: protegido não vira caso")
	over.merge({"beta": 0.0, "gamma": 0.001, "p0": 1.0, "epsilon": 0.7}, true)
	actions[0].rate = 10.0
	var m := _model("sirv_leaky", over)
	var expected := 1000.0 * (1.0 - exp(-0.3 * 10.0 * 20.0 / 1000.0))
	var abm := 0.0
	for r in 60:
		var sim := _sim(m, actions, r, 20.0)
		sim.run()
		abm += sim.control.imported / 60.0
	assert_near(abm, expected, 3.5 * sqrt(expected / 60.0), "ABM")
	var plan := Timeline.build(m, actions, 20.0)
	var ref: Dictionary = MeanFieldReference.new(AbmRules.new(m), 0.1, 20.0, plan).run_batch(3, 200)
	assert_near(ref["curve"][-1] / 200.0, plan.integrate(20.0, 0.1).totals[1][-1], 3.5 * sqrt(expected / 200.0), "referência")


## Aglomeração: entre os participantes, M vezes os contatos normais. Com todos, R = M·R₀.
func test_gathering_in_the_ode() -> void:
	var actions: Array[Intervention] = [_act(K.GATHERING, {"start": 0.0, "coverage": 1.0, "rate": 4.0})]
	assert_near(R0Ngm.r0(Timeline.build(_model(), actions, 10.0).models[0]), 12.0, 1e-9)
	actions[0].coverage = 0.25
	var m := Timeline.build(_model(), actions, 10.0).models[0]
	# λ de cada grupo com x infecciosos participantes: usual β·x/N; participantes, β·M·x/(aN).
	var x := m.initial_state()
	x.fill(0.0)
	x[m.layer_offset(0, 0)] = 600.0
	x[m.layer_offset(0, 1)] = 200.0
	x[m.layer_offset(1, 1)] = 50.0
	x[m.layer_offset(2, 0)] = 150.0
	var d := m.derivatives(x)
	assert_near(d[m.layer_offset(0, 0)], -0.3 * 600.0 * 50.0 / 1000.0, 1e-9, "quem não foi")
	assert_near(d[m.layer_offset(0, 1)], -0.3 * 4.0 * 200.0 * 50.0 / 250.0, 1e-9, "participantes")
	assert_near(m.incidence_rate(x), 9.0 + 48.0, 1e-9)


## Em mistura homogênea, ABM = referência ≈ EDO com cada comportamento e evento.
func test_behaviors_match_the_reference() -> void:
	var cases := {
		"cansaço": [_act(K.MASK, {"start": 0.0, "coverage": 0.8, "efficacy": 0.7, "fatigue": 20.0})],
		"autoisolamento": [_act(K.SELF_ISOLATION, {"start": 5.0, "coverage": 0.6, "rate": 0.4, "efficacy": 0.9})],
		"medo sem atraso": [_act(K.FEAR, {"efficacy": 0.8, "threshold": 0.05})],
		"medo com atraso": [_act(K.FEAR, {"efficacy": 0.9, "threshold": 0.05, "lag": 10.0})],
		"viajantes": [_act(K.TRAVELLERS, {"start": 0.0, "rate": 5.0}), _act(K.BARRIER, {"start": 10.0, "efficacy": 0.8})],
		"aglomeração": [_act(K.GATHERING, {"start": 10.0, "duration": 2.0, "coverage": 0.3, "rate": 5.0})],
	}
	for label: String in cases:
		var actions: Array[Intervention] = []
		actions.assign(cases[label])
		var m := _model("sir", {"I0": 20})
		var plan := Timeline.build(m, actions, 60.0)
		var ode := AbmMetrics.peak(plan.integrate(60.0, 0.1).totals[1], PackedFloat64Array(range(601))).y
		var e := Ensemble.new(AbmRules.new(m), C.new()._config(33, actions), 0.1, 60.0, PackedFloat64Array([20.213]), 160)
		e.timeline = plan
		e.reference_runs = 1000
		e.start()
		e.wait()
		var abm := IndicatorsPanel._mean_ci(e.result["peaks"])
		var ref := IndicatorsPanel._mean_ci(e.result["reference"]["peaks"])
		var se := sqrt((abm.z - abm.x) ** 2 + (ref.z - ref.x) ** 2) / 1.96
		print("    %s: pico no ABM %.1f; referência %.1f (EP %.1f); EDO %.1f" % [label, abm.x, ref.x, se, ode])
		assert_near(abm.x, ref.x, 0.01 * ref.x + 2.5 * se, label)
		assert_near(e.result["reference"]["curve_peak"].y, ode, 0.07 * ode, label + ": curva média da referência e EDO")


## A aglomeração junta os participantes e, no fim, cada um volta para onde estaria.
func test_gathering_in_the_abm() -> void:
	var c := C.new()._config(4, [_act(K.GATHERING, {"start": 2.0, "duration": 1.0, "coverage": 0.3, "rate": 5.0})])
	c.movement = AbmConfig.Movement.CONFINED
	c.set_map(WorldMap.load_file("res://data/mapas/granja.json"))
	var rules := AbmRules.new(_model("sir", {"beta": 0.0}))
	var c_bar := AbmCalibration.measure(rules, c, 0.1, 4)
	var sim := AbmSim.new(rules, c, 0.1, 10.0, 4, c_bar)
	var contacts := 0.0
	var samples := 0
	var homes := sim.movers[0].residences()
	while not sim.done():
		sim.step()
		if sim.t > 2.05 and sim.t < 2.95:
			sim.rebuild_hash()
			var went := sim.control._wearing[0]
			for i in range(0, sim.n, 7):
				if went[i] == 1:
					var near := 0
					for j in sim._hash.query(sim.px[i], sim.py[i], c.radius, sim.px, sim.py):
						near += 1 if j != i and went[j] == 1 else 0
					contacts += near
					samples += 1
		if sim.t > 3.15:
			for i in range(0, sim.n, 11):
				assert_eq(c.map.zone_at(sim.px[i], sim.py[i]), homes[i], "de volta à baia no dia %.1f" % sim.t)
	assert_rel(contacts / samples, 5.0 * c_bar[0], 0.08, "M vezes os contatos normais")


## Trânsito mistura as baias; a barreira o impede.
func test_transit_and_barrier() -> void:
	var moved := PackedInt32Array()
	for efficacy: float in [0.0, 1.0]:
		var c := C.new()._config(4, [_act(K.TRANSIT, {"rate": 0.2}), _act(K.BARRIER, {"start": 0.0, "efficacy": efficacy})])
		c.movement = AbmConfig.Movement.CONFINED
		c.set_map(WorldMap.load_file("res://data/mapas/granja.json"))
		var rules := AbmRules.new(_model())
		var sim := AbmSim.new(rules, c, 0.1, 5.0, 4, AbmCalibration.measure(rules, c, 0.1, 4))
		var before := sim.movers[0].residences().duplicate()
		sim.run()
		var count := 0
		for i in sim.n:
			count += 1 if before[i] != sim.movers[0].residences()[i] else 0
			assert_eq(c.map.zone_at(sim.px[i], sim.py[i]), sim.movers[0].residences()[i], "na sua baia")
		moved.append(count)
	# 1 − e⁻¹ dos animais sorteados ao menos uma vez, quase todos para outra baia.
	assert_rel(moved[0], 1000.0 * (1.0 - exp(-1.0)), 0.08, "mudaram de baia")
	assert_eq(moved[1], 0, "barreira total")


## A21: quem muda de baia troca de lugar com outro, e a ocupação de cada baia não varia.
func test_transit_keeps_the_occupancy() -> void:
	var c := C.new()._config(4, [_act(K.TRANSIT, {"rate": 0.2})])
	c.movement = AbmConfig.Movement.CONFINED
	c.set_map(WorldMap.load_file("res://data/mapas/granja.json"))
	var rules := AbmRules.new(_model())
	var sim := AbmSim.new(rules, c, 0.1, 40.0, 4, AbmCalibration.measure(rules, c, 0.1, 4))
	var count := func() -> Dictionary:
		var out := {}
		for z in sim.movers[0].residences():
			out[z] = out.get(z, 0) + 1
		return out
	var before: Dictionary = count.call()
	sim.run()
	assert_eq(count.call(), before, "ocupação das baias")


## A22: medo, máscara, autoisolamento e aglomeração são de pessoas; isolamento, não.
func test_human_behavior_only_reaches_people() -> void:
	var animals := Population.load_file("res://data/populacoes/fauna_bovinos.json")
	var mixed := Population.load_file("res://data/populacoes/bovinos_humanos.json")
	for kind: Intervention.Kind in [K.MASK, K.FEAR, K.SELF_ISOLATION, K.GATHERING]:
		var actions: Array[Intervention] = [_act(kind, {"start": 0.0, "coverage": 0.9, "species": 0 if kind == K.GATHERING else -1})]
		var m: CompiledModel = T.new()._model("sir", {}, animals)
		assert_near(_run(m, actions, 60.0).cumulative[-1], OdeRK4.integrate(m, 60.0, 0.1).cumulative[-1], 1e-9,
			"sem efeito em animais: " + Intervention.KIND_IDS[kind])
		var c := AbmConfig.new()
		c.actions = actions
		c.profiles.append(AbmProfile.new())
		var control := AbmSim.new(AbmRules.new(m), c, 0.1, 5.0, 1, PackedFloat64Array([5, 5, 5, 5])).control
		for a in control._actions:
			assert_true(not a.targets(0) and not a.targets(1), "ABM: " + Intervention.KIND_IDS[kind])
	var fear: Array[Intervention] = [_act(K.FEAR), _act(K.ISOLATION)]
	var resolved := Intervention.resolve(fear, mixed)
	assert_eq([resolved[0].targets(0), resolved[0].targets(1)], [false, true], "medo: só humanos")
	assert_eq([resolved[1].targets(0), resolved[1].targets(1)], [true, true], "isolamento: todos")


## A23: uma aglomeração por vez. A que começaria durante outra não acontece, na EDO e no ABM.
func test_one_gathering_at_a_time() -> void:
	var party := {"start": 0.0, "duration": 5.0, "coverage": 1.0, "rate": 3.0}
	var late := {"start": 4.0, "duration": 5.0, "coverage": 1.0, "rate": 5.0}
	var next := {"start": 5.0, "duration": 5.0, "coverage": 1.0, "rate": 2.0}
	var actions: Array[Intervention] = [_act(K.GATHERING, late), _act(K.GATHERING, party), _act(K.GATHERING, next)]
	var plan := Timeline.build(_model(), actions, 20.0)
	assert_near(R0Ngm.r0(plan.at(4.5)), 9.0, 1e-9, "só a primeira")
	assert_near(R0Ngm.r0(plan.at(6.0)), 6.0, 1e-9, "a seguinte, depois do fim")
	assert_near(R0Ngm.r0(plan.at(12.0)), 3.0, 1e-9)
	assert_eq(_sim(_model(), actions, 1, 5.0).control._actions.size(), 2, "ABM")


## A24: a comparação mantém os eventos e retira só medidas e comportamentos.
func test_baseline_keeps_the_events() -> void:
	var m := _model("sir", {"beta": 0.0, "I0": 0})
	var run := func(actions: Array[Intervention]) -> Dictionary:
		var e := Ensemble.new(AbmRules.new(m), C.new()._config(3, actions), 0.1, 40.0, PackedFloat64Array([20.213]), 40)
		e.paired = true
		e.start()
		e.wait()
		return e.result["baseline"]
	var both: Dictionary = run.call([_act(K.TRAVELLERS, {"start": 0.0, "rate": 1.0}), _act(K.BARRIER, {"start": 0.0, "efficacy": 1.0})] as Array[Intervention])
	assert_near(IndicatorsPanel._mean_ci(both["cases"]).x, 39.2, 4.0, "com viajantes, sem barreira")
	assert_eq(both["averted"], both["cases"], "a barreira total evita todos")
	assert_eq(both["event_cases"], both["cases"], "sem eventos, nenhum caso")
	var event: Dictionary = run.call([_act(K.TRAVELLERS, {"start": 0.0, "rate": 1.0})] as Array[Intervention])
	assert_true(not event.has("averted"), "sem medidas, nada a evitar")
	assert_eq(event["event_cases"], both["event_cases"])
	var measure: Dictionary = run.call([_act(K.MASK, {"start": 0.0})] as Array[Intervention])
	assert_true(measure.has("averted") and not measure.has("event_cases"))


## No mapa com rotina, o doente que adere fica em casa, e volta a sair quando se recupera.
func test_self_isolation_stays_home() -> void:
	var c := C.new()._config(4, [_act(K.SELF_ISOLATION, {"start": 0.0, "coverage": 1.0, "rate": 1000.0})])
	c.movement = AbmConfig.Movement.ROUTINE
	c.set_map(WorldMap.load_file("res://data/mapas/vila.json"))
	var m := _model("sir", {"I0": 100})
	var rules := AbmRules.new(m)
	var sim := AbmSim.new(rules, c, 0.1, 30.0, 4, AbmCalibration.measure(rules, c, 0.1, 4))
	var homes := sim.movers[0].residences()
	var away := 0
	while not sim.done():
		sim.step()
		for i in sim.n:
			if sim.control.isolated[i] == 1:
				assert_eq(sim.comp[i], 1, "só infecciosos")
				away += 1 if sim.movers[0].zone[i] != homes[i] else 0
	assert_eq(away, 0, "isolados fora de casa")
	assert_true(sim.control.isolated_days > 0.0)
	var ratio := AbmCalibration.stay_home_ratio(rules, c, 0.1, 4, 0)
	assert_true(ratio > 0.05 and ratio < 0.95, "contatos em casa: %.2f" % ratio)
	print("    contatos de quem fica em casa: %.2f dos demais" % ratio)


## A máscara não muda quem é sorteado como fonte: com duas espécies que contribuem igual, metade
## das infecções vem de cada uma.
func test_masks_do_not_bias_the_source() -> void:
	var pop := Population.load_file("res://data/populacoes/bovinos_humanos.json")
	for g in 2:
		for h in 2:
			pop.set_beta(g, h, 0.15)
		pop.species_params[g]["I0"] = 100
		pop.people[g] = 1
	var m := T.new()._model("sir", {}, pop)
	var c := C.new()._config(3, [_act(K.MASK, {"start": 0.0, "coverage": 1.0, "efficacy": 0.4})])
	for p in c.profiles:
		p.movement = AbmConfig.Movement.WELL_MIXED
	var rules := AbmRules.new(m)
	var from := [0, 0]
	for seed in 4:
		var sim := AbmSim.new(rules, c, 0.1, 30.0, seed, AbmCalibration.measure(rules, c, 0.1, 3))
		sim.run()
		for h in sim.ev_source_species:
			from[h] += 1
	var total: int = from[0] + from[1]
	assert_near(float(from[0]) / total, 0.5, 4.0 * 0.5 / sqrt(total) + 0.03, "%d infecções" % total)


## Critério 9, ABM: a adesão média observada segue a₀·e^(−t/τ).
func test_fatigue_in_the_abm() -> void:
	var m := _model("sir", {"beta": 0.0})
	var actions: Array[Intervention] = [_act(K.MASK, {"start": 0.0, "coverage": 0.8, "efficacy": 0.5, "fatigue": 15.0})]
	var wearing := {5: 0.0, 15: 0.0, 30: 0.0}
	for seed in 10:
		var sim := _sim(m, actions, seed, 31.0)
		while not sim.done():
			sim.step()
			for day: int in wearing:
				if absf(sim.t - day) < 0.05:
					for w in sim.control._wearing[0]:
						wearing[day] += w
	for day: int in wearing:
		var p := 0.8 * exp(-day / 15.0)
		assert_near(wearing[day] / 10000.0, p, 4.0 * sqrt(p * (1.0 - p) / 10000.0) + 0.01, "dia %d" % day)


## Com transmissão muito fraca (R₀ = 0,1), os contatos não se esgotam, e quem fica em casa
## transmite a fração r = `stay_home_ratio`: a eficácia que a EDO usa. Somando as gerações, os
## casos caem por r·(1 − R₀)/(1 − r·R₀).
func test_stay_home_ratio_predicts_transmission() -> void:
	var m := _model("sir", {"beta": 0.01, "I0": 50})
	var rules := AbmRules.new(m)
	var cases := []
	var ratio := 0.0
	var c_bar := PackedFloat64Array()
	for on: bool in [false, true]:
		var actions: Array[Intervention] = []
		if on:
			actions.append(_act(K.SELF_ISOLATION, {"start": 0.0, "coverage": 1.0, "rate": 1000.0}))
		var c := C.new()._config(4, actions)
		c.movement = AbmConfig.Movement.ROUTINE
		c.set_map(WorldMap.load_file("res://data/mapas/vila.json"))
		if not on:
			c_bar = AbmCalibration.measure(rules, c, 0.1, 4)
			ratio = AbmCalibration.stay_home_ratio(rules, c, 0.1, 4, 0)
		var e := Ensemble.new(rules, c, 0.1, 20.0, c_bar, 500)
		e.start()
		e.wait()
		cases.append(950.0 - e.result["mean"][0][-1])
	assert_rel(cases[1] / cases[0], ratio * 0.9 / (1.0 - 0.1 * ratio), 0.13, "casos em casa / casos sem isolamento")
