extends TestCase
## Medidas de controle no ABM (Fase 3c, critérios 1, 2 e 5 a 7).

const K := Intervention.Kind
const T := preload("res://tests/test_timeline.gd")


func _act(kind: Intervention.Kind, d: Dictionary = {}) -> Intervention:
	return T.new()._act(kind, d)


func _config(seed: int, actions: Array[Intervention] = []) -> AbmConfig:
	var c := AbmConfig.new()
	c.movement = AbmConfig.Movement.WELL_MIXED
	c.seed = seed
	c.actions = actions
	return c


func _model(id: String = "sir", over: Dictionary = {}) -> CompiledModel:
	return T.new()._model(id, over)


func _sim(c: AbmConfig, m: CompiledModel, t_max: float = 100.0) -> AbmSim:
	return AbmSim.new(AbmRules.new(m), c, 0.1, t_max, c.seed, PackedFloat64Array([20.213 * m.total_n() / 1000.0]))


## Critério 1: até a primeira medida, a rodada é a mesma; depois, só então, diverge.
func test_runs_are_paired_until_the_first_action() -> void:
	var a := _sim(_config(4), _model())
	var b := _sim(_config(4, [_act(K.MASK, {"start": 25.0})]), _model())
	a.run()
	b.run()
	for s in 3:
		assert_eq(a.recorder.totals[s].slice(0, 251), b.recorder.totals[s].slice(0, 251), "iguais até o dia 25")
	assert_true(a.recorder.totals[1] != b.recorder.totals[1], "diferentes depois")


## Critério 2: em mistura homogênea, ABM = referência com a mesma linha do tempo.
func test_measures_match_the_reference() -> void:
	var cases := {
		"máscara (todos aderem)": [_act(K.MASK, {"start": 15.0, "coverage": 1.0, "efficacy": 0.25})],
		"máscara (metade adere)": [_act(K.MASK, {"start": 0.0, "coverage": 0.5, "efficacy": 0.5})],
		"isolamento": [_act(K.ISOLATION, {"start": 12.0, "rate": 0.1, "efficacy": 0.8})],
		"vacinação": [_act(K.VACCINATION, {"start": 5.0, "rate": 25.0, "stock": 400})],
	}
	for label: String in cases:
		var actions: Array[Intervention] = []
		actions.assign(cases[label])
		var m := _model("sirv_leaky", {"nu": 0.0, "I0": 20})
		var e := Ensemble.new(AbmRules.new(m), _config(21, actions), 0.1, 60.0, PackedFloat64Array([20.213]), 160)
		e.timeline = Timeline.build(m, actions, 60.0)
		e.reference_runs = 2000
		e.start()
		e.wait()
		var abm := IndicatorsPanel._mean_ci(e.result["peaks"])
		var ref := IndicatorsPanel._mean_ci(e.result["reference"]["peaks"])
		var se := sqrt((abm.z - abm.x) ** 2 + (ref.z - ref.x) ** 2) / 1.96
		print("    %s: pico no ABM %.1f; referência %.1f (EP %.1f)" % [label, abm.x, ref.x, se])
		assert_near(abm.x, ref.x, 0.005 * ref.x + 2.5 * se, label)


## Critério 5: isolamento perfeito e quase imediato interrompe a transmissão.
func test_perfect_isolation_stops_transmission() -> void:
	var sim := _sim(_config(6, [_act(K.ISOLATION, {"start": 10.0, "rate": 200.0, "efficacy": 1.0})]), _model())
	sim.run()
	var after := 0
	for t in sim.ev_t:
		after += 1 if t > 10.3 else 0
	assert_true(sim.ev_t.size() > 20, "houve epidemia antes")
	assert_eq(after, 0, "nenhuma infecção depois da detecção")
	assert_true(sim.control.isolated_days > 0.0)


## Critério 6: doses = queda do estoque; nunca além dele.
func test_doses_never_exceed_the_stock() -> void:
	var m := _model("sirv_aon", {"nu": 0.0, "I0": 0, "epsilon": 0.8})
	var sim := _sim(_config(7, [_act(K.VACCINATION, {"start": 3.0, "rate": 47.0, "stock": 333})]), m, 40.0)
	sim.run()
	assert_eq(sim.control.doses, 333)
	var protected: float = sim.recorder.totals[m.definition.compartment_index("V")][400]
	assert_near(protected, 0.8 * 333.0, 4.0 * sqrt(333.0 * 0.16), "protegidos ≈ ε por dose")


## Critério 7: lugar fechado não tem infecções, e quem iria fica em casa.
func test_closed_places_have_no_infections() -> void:
	var c := _config(8, [_act(K.CLOSURE, {"start": 5.0, "duration": 30.0, "place": WorldMap.Kind.WORK})])
	c.set_map(WorldMap.load_file("res://data/mapas/vila.json"))
	c.movement = AbmConfig.Movement.ROUTINE
	var rules := AbmRules.new(_model("sir", {"I0": 60}))
	var sim := AbmSim.new(rules, c, 0.1, 50.0, 8, AbmCalibration.measure(rules, c, 0.1, 8))
	sim.run()
	var during := 0
	var outside := 0
	for e in sim.ev_t.size():
		if c.map.kind[c.map.zone_at(sim.ev_x[e], sim.ev_y[e])] == WorldMap.Kind.WORK:
			if sim.ev_t[e] > 5.11 and sim.ev_t[e] < 34.99:
				during += 1
			else:
				outside += 1
	assert_eq(during, 0, "nenhuma infecção no trabalho fechado")
	assert_true(outside > 10, "havia antes ou depois (%d)" % outside)
	# 75% trabalham 9 h por dia (menos os desvios), por 30 dias.
	assert_rel(sim.control.home_days, 1000.0 * 0.75 * 9.0 / 24.0 * 30.0, 0.08, "pessoas-dia em casa")


## Fechado desde o início, os contatos medidos caem.
func test_contacts_with_closed_places() -> void:
	var c := _config(8)
	c.set_map(WorldMap.load_file("res://data/mapas/vila.json"))
	c.movement = AbmConfig.Movement.ROUTINE
	var rules := AbmRules.new(_model())
	var open := AbmCalibration.measure(rules, c, 0.1, 8)[0]
	c.closed_kinds = [WorldMap.Kind.WORK, WorldMap.Kind.SCHOOL]
	assert_true(AbmCalibration.measure(rules, c, 0.1, 8)[0] < 0.7 * open, "menos contatos")


func test_culling_empties_the_pen() -> void:
	var c := _config(9, [_act(K.CULLING, {"start": 10.0, "rate": 0.5})])
	c.set_map(WorldMap.load_file("res://data/mapas/granja.json"))
	c.movement = AbmConfig.Movement.CONFINED
	var rules := AbmRules.new(_model())
	var sim := AbmSim.new(rules, c, 0.1, 100.0, 9, AbmCalibration.measure(rules, c, 0.1, 9))
	sim.run()
	assert_true(sim.control.culled > 10, "abatidos: %d" % sim.control.culled)
	var alive := 0.0
	for s in 3:
		alive += sim.recorder.totals[s][1000]
	assert_near(alive, sim.n - sim.control.culled, 1e-9, "vivos + abatidos = N")
	var homes := sim.movers[0].residences()
	var emptied := {}
	for i in sim.n:
		if sim.comp[i] >= rules.slots:
			emptied[homes[i]] = true
	var partial := 0
	for i in sim.n:
		partial += 1 if emptied.has(homes[i]) and sim.comp[i] < rules.slots else 0
	assert_eq(partial, 0, "cada baia é abatida por inteiro")


## A16: o abate nunca atinge uma espécie que não pode ser abatida (pessoas).
func test_culling_never_reaches_people() -> void:
	var pop := Population.load_file("res://data/populacoes/bovinos_humanos.json")
	pop.set_beta(1, 0, 0.3)
	var m := T.new()._model("sir", {}, pop)
	for target: int in [-1, 1]:
		var c := _config(5, [_act(K.CULLING, {"start": 10.0, "rate": 0.5, "species": target})])
		var rules := AbmRules.new(m)
		var sim := AbmSim.new(rules, c, 0.1, 80.0, 5, AbmCalibration.measure(rules, c, 0.1, 5))
		sim.run()
		var people := 0.0
		for ci in 3:
			people += sim.recorder.totals[m.slot(1, ci)][800]
		assert_near(people, 500.0, 0.0, "nenhuma pessoa abatida (alvo %d)" % target)
		assert_eq(sim.control.culled > 0, target == -1, "bovinos abatidos")
