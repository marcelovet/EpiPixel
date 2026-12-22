extends TestCase
## Simulação de agentes: conservação, relógios, reprodutibilidade e eventos.


static func rules_for(model_id: String, overrides: Dictionary = {}, density: bool = false) -> AbmRules:
	var def := ModelLoader.load_model("res://models/%s.json" % model_id)
	var params := def.param_defaults()
	params.merge(overrides, true)
	return AbmRules.new(CompiledModel.new(def, params, density))


## c̄ esperado em mistura homogênea com núcleo degrau num retângulo W×H
## (probabilidade de dois pontos uniformes estarem a distância ≤ r).
static func expected_contacts(n: int, c: AbmConfig) -> float:
	var w := c.world_w
	var h := c.world_h
	var r := c.radius
	var p := (PI * r * r * w * h - 4.0 / 3.0 * r * r * r * (w + h) + 0.5 * r * r * r * r) / (w * h * w * h)
	return (n - 1) * p


func _sim(rules: AbmRules, seed: int, t_max: float = 50.0, mixed: bool = false) -> AbmSim:
	var c := AbmConfig.new()
	if mixed:
		c.movement = AbmConfig.Movement.WELL_MIXED
	return AbmSim.new(rules, c, 0.1, t_max, seed, PackedFloat64Array([expected_contacts(rules.n_agents, c)]))


func test_conservation() -> void:
	for spec in [["sir", 0.0], ["sirs", 0.02], ["seir", 0.02], ["sirv_aon", 0.02]]:
		var rules := rules_for(spec[0], {"N": 300, "mu": spec[1], "nu": 0.01})
		var sim := _sim(rules, 5)
		sim.run()
		var ok := true
		for i in sim.recorder.t.size():
			var total := 0.0
			for series in sim.recorder.totals:
				total += series[i]
			ok = ok and total == 300.0
		assert_true(ok, "N constante em %s (μ = %s)" % spec)
		assert_near(sim.recorder.t[sim.recorder.t.size() - 1], 50.0, 1e-9, "horizonte completo " + spec[0])


func test_recovery_without_transmission() -> void:
	var rules := rules_for("sir", {"N": 300, "I0": 200, "beta": 0.0})
	var sim := _sim(rules, 11, 20.0)
	sim.run()
	var idx := sim.recorder.index_at(10.0)
	# I(10) ~ Binomial(200, e^−1): média 73,6, desvio 6,8.
	assert_near(sim.recorder.totals[1][idx], 200.0 * exp(-1.0), 21.0, "decaimento exponencial de I")
	assert_eq(sim.ev_t.size(), 0, "sem infecções com β = 0")


func test_same_seed_same_series() -> void:
	var rules := rules_for("seir", {"N": 400, "k_E": 2, "mu": 0.01})
	var a := _sim(rules, 99)
	var b := _sim(rules, 99)
	a.run()
	b.run()
	assert_eq(a.recorder.totals, b.recorder.totals, "séries idênticas")
	assert_eq(a.recorder.incidence, b.recorder.incidence, "incidência idêntica")
	assert_eq(a.ev_infector, b.ev_infector, "árvore de transmissão idêntica")
	assert_eq(a.px, b.px, "posições finais idênticas")
	var c := _sim(rules, 100)
	c.run()
	assert_true(c.recorder.totals != a.recorder.totals, "seed diferente → série diferente")


func test_infection_events_are_local() -> void:
	var rules := rules_for("sir", {"N": 400, "I0": 10, "beta": 0.6})
	var sim := _sim(rules, 3, 30.0)
	var checked := 0
	var ok := true
	while not sim.done():
		var before := sim.ev_t.size()
		var start := sim.t
		sim.substep()
		for e in range(before, sim.ev_t.size()):
			var target := sim.agent_id.find(sim.ev_infectee[e])
			var source := sim.agent_id.find(sim.ev_infector[e])
			ok = ok and target >= 0 and source >= 0 and target != source
			if source >= 0 and target >= 0:
				# Meia infecção no início do subpasso (antes do movimento) e meia no fim.
				var early := sim.ev_t[e] == start
				var xs := sim.prev_x if early else sim.px
				var ys := sim.prev_y if early else sim.py
				var d := Vector2(xs[source] - xs[target], ys[source] - ys[target]).length()
				ok = ok and d <= sim.config.radius + 1e-4
			checked += 1
	assert_true(checked > 20, "houve infecções (%d)" % checked)
	assert_true(ok, "infectante existe, é outro agente e está a distância ≤ r")
	assert_eq(sim.recorder.cumulative[sim.recorder.cumulative.size() - 1], float(checked), "incidência acumulada = eventos")


func test_deaths_recycle_agents() -> void:
	var rules := rules_for("sirs", {"N": 200, "mu": 0.05})
	var sim := _sim(rules, 8, 60.0)
	sim.run()
	assert_true(sim.next_id > 200, "mortes geraram novos indivíduos")
	var ids := {}
	for id in sim.agent_id:
		ids[id] = true
	assert_eq(ids.size(), 200, "ids únicos")


func test_free_mode_rates() -> void:
	var rules := rules_for("sir", {"N": 300})
	var c := AbmConfig.new()
	c.calibrated = false
	c.p_contact = 0.1
	var sim := AbmSim.new(rules, c, 0.1, 10.0, 1, PackedFloat64Array([20.0]))
	assert_near(sim.per_contact_rate(0, 0), -log(0.9), 1e-12, "β_c = −ln(1 − p)")
	assert_near(sim.implied_beta(), -log(0.9) * 20.0, 1e-9, "β implícito = β_c·c̄/C")
	c.calibrated = true
	sim = AbmSim.new(rules, c, 0.1, 10.0, 1, PackedFloat64Array([20.0]))
	assert_near(sim.per_contact_rate(0, 0), 0.3 / 20.0, 1e-12, "β_c = β·C/c̄")
	sim = AbmSim.new(rules, c, 0.1, 10.0, 1, PackedFloat64Array([0.0]))
	assert_eq(sim.per_contact_rate(0, 0), 0.0, "c̄ = 0 → sem contatos")
	c.calibrated = false
	c.p_contact = 0.0
	sim = AbmSim.new(rules_for("sir", {"N": 300, "beta": 0.0}), c, 0.1, 10.0, 1, PackedFloat64Array([20.0]))
	sim.run()
	assert_eq(sim.implied_beta(), 0.0, "p = 0 → β implícito 0")


func test_index_cases_and_stop_rule() -> void:
	var rules := rules_for("sir", {"N": 300, "I0": 4})
	var sim := _sim(rules, 2, 200.0, true)
	assert_eq(sim.index_ids.size(), 4, "casos iniciais registrados")
	sim.stop_cumulative = 15
	sim.run()
	assert_true(sim.ev_t.size() >= 15 or not rules.has_infection(sim.counts), "parou no limiar ou na extinção")
	assert_true(sim.t < 200.0, "parou antes do horizonte")


## O mapa interpola entre `prev` e a posição atual: precisam ser arrays distintos.
func test_previous_positions_are_kept_for_interpolation() -> void:
	for movement: AbmConfig.Movement in [AbmConfig.Movement.RANDOM_WALK, AbmConfig.Movement.LEVY]:
		var rules := rules_for("sir", {"N": 50})
		var c := AbmConfig.new()
		c.movement = movement
		c.speed = 5.0
		var sim := AbmSim.new(rules, c, 0.1, 10.0, 4, PackedFloat64Array([expected_contacts(50, c)]))
		var before := sim.px.duplicate()
		sim.step()
		assert_eq(sim.prev_x, before, "prev_x = posição antes do passo (movimento %d)" % movement)
		assert_true(sim.px != before, "os agentes andaram")
