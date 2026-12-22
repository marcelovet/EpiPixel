extends TestCase
## ABM com várias espécies, perfis de comportamento e superespalhadores.

const MultiOde := preload("res://tests/test_multispecies_ode.gd")
const SimTests := preload("res://tests/test_abm_sim.gd")


static func rules_for(model_id: String, pop: Population, extra: Dictionary = {}, density: bool = false) -> AbmRules:
	return AbmRules.new(MultiOde.compile(model_id, pop, density, extra))


## c̄_gh esperado em mistura homogênea (núcleo degrau): (N_h − δ_gh)·P(d ≤ r).
static func expected_matrix(rules: AbmRules, c: AbmConfig) -> PackedFloat64Array:
	var p := SimTests.expected_contacts(2, c)
	var out := PackedFloat64Array()
	for g in rules.species:
		for h in rules.species:
			out.append((rules.species_agents[h] - (1 if g == h else 0)) * p)
	return out


static func mixed_config(profiles: int = 2) -> AbmConfig:
	var c := AbmConfig.new()
	c.ensure_profiles(profiles)
	for g in profiles:
		c.profile(g).movement = AbmConfig.Movement.WELL_MIXED
	return c


func test_initial_counts_per_species() -> void:
	var rules := rules_for("sir", Population.load_file("res://data/populacoes/caes_humanos.json"))
	assert_eq(rules.error, "")
	assert_eq(rules.species, 2)
	assert_eq(rules.slots, 6)
	var counts := rules.initial_counts()
	assert_eq(counts[0] + counts[1] + counts[2], 400, "cães")
	assert_eq(counts[3] + counts[4] + counts[5], 600, "humanos")
	assert_eq(counts[1], 2, "I₀ dos cães")
	assert_eq(counts[4], 0, "I₀ dos humanos")
	assert_eq(rules.species_agents, PackedInt32Array([400, 600]))


func test_each_species_keeps_its_size_with_deaths_and_erlang() -> void:
	var pop := MultiOde.population([[0.4, 0.1], [0.2, 0.3]],
		[{"N": 150, "I0": 3, "mu": 0.03}, {"N": 250, "I0": 1, "mu": 0.01, "k_E": 3}])
	var rules := rules_for("seir", pop)
	var c := AbmConfig.new()
	var sim := AbmSim.new(rules, c, 0.1, 80.0, 3, expected_matrix(rules, c))
	sim.run()
	var ok := true
	for i in sim.recorder.t.size():
		var n0 := 0.0
		var n1 := 0.0
		for s in 4:
			n0 += sim.recorder.totals[s][i]
			n1 += sim.recorder.totals[4 + s][i]
		ok = ok and n0 == 150.0 and n1 == 250.0
	assert_true(ok, "N_g constante em todos os registros")
	assert_true(sim.next_id > 400, "houve mortes recicladas")
	for i in sim.n:
		assert_eq(sim.comp[i] / 4, sim.species[i], "agente %d no bloco da sua espécie" % i)


func test_same_seed_same_run_with_species_levy_and_superspreaders() -> void:
	var pop := MultiOde.population([[0.4, 0.1], [0.2, 0.3]], [{"N": 200, "I0": 3}, {"N": 300, "I0": 2}])
	var rules := rules_for("sir", pop)
	var runs := []
	for rep in 2:
		var c := AbmConfig.new()
		c.ensure_profiles(2)
		c.profile(0).movement = AbmConfig.Movement.LEVY
		c.profile(0).dispersion_k = 0.3
		var sim := AbmSim.new(rules, c, 0.1, 30.0, 9, expected_matrix(rules, c))
		sim.run()
		runs.append(sim)
	assert_eq(runs[0].recorder.totals, runs[1].recorder.totals)
	assert_eq(runs[0].ev_infector, runs[1].ev_infector)
	assert_eq(runs[0].nu, runs[1].nu)
	assert_true(runs[0].ev_t.size() > 10, "houve transmissão")


func test_calibration_matrix_matches_rectangle_formula() -> void:
	var pop := MultiOde.population([[0.3, 0.1], [0.05, 0.2]], [{"N": 300, "I0": 0}, {"N": 700, "I0": 0}])
	var rules := rules_for("sir", pop)
	var c := mixed_config()
	c.warmup_steps = 60
	var measured := AbmCalibration.measure(rules, c, 0.1, 4)
	var expected := expected_matrix(rules, c)
	assert_eq(measured.size(), 4)
	for i in 4:
		assert_rel(measured[i], expected[i], 0.04, "c̄[%d]" % i)


func test_free_mode_keeps_waifw_shape() -> void:
	var pop := MultiOde.population([[0.4, 0.1], [0.0, 0.2]], [{"N": 100, "I0": 1}, {"N": 100, "I0": 0}])
	var rules := rules_for("sir", pop)
	var c := AbmConfig.new()
	c.calibrated = false
	c.p_contact = 0.2
	var cbar := PackedFloat64Array([10.0, 5.0, 4.0, 8.0])
	var sim := AbmSim.new(rules, c, 0.1, 10.0, 1, cbar)
	var beta_c := -log(0.8)
	assert_near(sim.per_contact_rate(0, 0, 0), beta_c, 1e-12, "par mais transmissível: β_c")
	assert_near(sim.per_contact_rate(0, 0, 1), beta_c * 0.25, 1e-12, "β_gh/β_max")
	assert_near(sim.per_contact_rate(3, 0, 0), 0.0, 1e-12, "β = 0: sem transmissão")
	assert_near(sim.implied_beta(0, 1), beta_c * 0.25 * 5.0, 1e-12, "β implícito = b·c̄_gh/C_h")
	c.calibrated = true
	sim = AbmSim.new(rules, c, 0.1, 10.0, 1, cbar)
	assert_near(sim.per_contact_rate(3, 0, 1), 0.2 / 8.0, 1e-12, "calibrado: β_gh·C_h/c̄_gh")
	assert_near(sim.implied_beta(1, 1), 0.2, 1e-12)


func test_density_uses_source_species_size() -> void:
	var pop := MultiOde.population([[0.001, 0.002], [0.0005, 0.0003]], [{"N": 100, "I0": 1}, {"N": 400, "I0": 0}])
	var rules := rules_for("sir", pop, {}, true)
	var sim := AbmSim.new(rules, AbmConfig.new(), 0.1, 10.0, 1, PackedFloat64Array([5.0, 20.0, 5.0, 20.0]))
	assert_near(sim.per_contact_rate(0, 0, 1), 0.002 * 400.0 / 20.0, 1e-12, "C_h = N_h")


func test_dead_end_host_never_transmits() -> void:
	var rules := rules_for("sir", Population.load_file("res://data/populacoes/caes_humanos.json"))
	var c := mixed_config()
	var sim := AbmSim.new(rules, c, 0.1, 60.0, 2, expected_matrix(rules, c))
	sim.run()
	var humans := 0
	for e in sim.ev_t.size():
		assert_eq(sim.ev_source_species[e], 0, "fonte sempre cão")
		if sim.ev_species[e] == 1:
			humans += 1
	assert_true(humans > 0, "transbordamento para humanos")


func test_levy_flights_spread_farther_than_random_walk() -> void:
	var rules := SimTests.rules_for("sir", {"N": 400, "I0": 0})
	var msd := {}
	for movement in [AbmConfig.Movement.RANDOM_WALK, AbmConfig.Movement.LEVY]:
		var c := AbmConfig.new()
		c.world_w = 400.0
		c.world_h = 400.0
		c.movement = movement
		c.levy_alpha = 1.5
		var sim := AbmSim.new(rules, c, 0.1, 30.0, 6, PackedFloat64Array([1.0]))
		var x0 := sim.px.duplicate()
		var y0 := sim.py.duplicate()
		for s in 200:
			sim.move_agents(0.1)
		var total := 0.0
		for i in sim.n:
			total += Vector2(sim.px[i] - x0[i], sim.py[i] - y0[i]).length_squared()
		msd[movement] = total / sim.n
	assert_true(msd[AbmConfig.Movement.LEVY] > 3.0 * msd[AbmConfig.Movement.RANDOM_WALK],
		"deslocamento quadrático médio: Lévy %.1f × passeio %.1f" % [msd[AbmConfig.Movement.LEVY], msd[AbmConfig.Movement.RANDOM_WALK]])


func test_infectiousness_only_varies_with_dispersion() -> void:
	var pop := MultiOde.population([[0.0, 0.0], [0.0, 0.0]], [{"N": 3000, "I0": 0}, {"N": 500, "I0": 0}])
	var rules := rules_for("sir", pop)
	var c := AbmConfig.new()
	c.ensure_profiles(2)
	c.profile(0).dispersion_k = 0.5
	var sim := AbmSim.new(rules, c, 0.1, 1.0, 8, PackedFloat64Array([1.0, 1.0, 1.0, 1.0]))
	var total := 0.0
	var total2 := 0.0
	for i in sim.n:
		if sim.species[i] == 1:
			assert_eq(sim.nu[i], 1.0, "sem heterogeneidade na espécie 1")
		else:
			total += sim.nu[i]
			total2 += sim.nu[i] * sim.nu[i]
	var mean := total / 3000.0
	assert_near(mean, 1.0, 4.0 * sqrt(2.0 / 3000.0), "ν com média 1")
	assert_rel(total2 / 3000.0 - mean * mean, 2.0, 0.15, "Var(ν) = 1/k")
