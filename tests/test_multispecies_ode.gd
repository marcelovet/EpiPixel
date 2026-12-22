extends TestCase
## EDO com várias espécies (docs/EQUACOES.md §7).


static func population(waifw: Array, species: Array) -> Population:
	var list := []
	for i in species.size():
		list.append({"id": "s%d" % i, "name": "S%d" % i, "params": species[i]})
	return Population.parse({"id": "t", "species": list, "waifw": waifw})


static func compile(model_id: String, pop: Population, density: bool = false, extra: Dictionary = {}) -> CompiledModel:
	var def := ModelLoader.load_model("res://models/%s.json" % model_id)
	var p := def.param_defaults()
	p.merge(extra, true)
	return CompiledModel.new(def, p, density, pop)


func _closed_form_r0(k11: float, k12: float, k21: float, k22: float) -> float:
	var half := 0.5 * (k11 - k22)
	return 0.5 * (k11 + k22) + sqrt(half * half + k12 * k21)


func test_single_species_population_matches_plain_model() -> void:
	var def := ModelLoader.load_model("res://models/seir.json")
	var p := def.param_defaults()
	p["mu"] = 0.01
	p["k_E"] = 3
	var plain := CompiledModel.new(def, p, false)
	var pop := population([[p["beta"]]], [{"N": p["N"], "I0": p["I0"]}])
	var one := CompiledModel.new(def, p, false, pop)
	assert_eq(one.error, "")
	assert_eq(one.size, plain.size, "mesmo vetor de estado")
	var x := plain.initial_state()
	assert_eq(one.initial_state(), x)
	x[2] += 7.0
	assert_eq(one.derivatives(x), plain.derivatives(x), "mesmas derivadas")
	assert_near(R0Ngm.r0(one), R0Ngm.r0(plain), 1e-12)


func test_r0_two_species_frequency_closed_form() -> void:
	var pop := population([[0.3, 0.1], [0.05, 0.2]], [{"N": 300, "I0": 0, "gamma": 0.2}, {"N": 700, "I0": 0}])
	var m := compile("sir", pop, false, {"gamma": 0.1})
	assert_eq(m.error, "")
	assert_eq(m.species, 2)
	# K_gh = β_gh · N_g / N_h / γ_h
	var k11 := 0.3 / 0.2
	var k12 := 0.1 * 300.0 / 700.0 / 0.1
	var k21 := 0.05 * 700.0 / 300.0 / 0.2
	var k22 := 0.2 / 0.1
	assert_near(R0Ngm.r0(m), _closed_form_r0(k11, k12, k21, k22), 1e-9)
	assert_near(R0Ngm.r0_within(m, 0), k11, 1e-9, "R₀ só entre a espécie 0")
	assert_near(R0Ngm.r0_within(m, 1), k22, 1e-9)


func test_r0_two_species_density_closed_form() -> void:
	var pop := population([[0.001, 0.0002], [0.0004, 0.0003]], [{"N": 300, "I0": 0, "gamma": 0.2}, {"N": 700, "I0": 0}])
	var m := compile("sir", pop, true, {"gamma": 0.1})
	# K_gh = β_gh · N_g / γ_h
	var k11 := 0.001 * 300.0 / 0.2
	var k12 := 0.0002 * 300.0 / 0.1
	var k21 := 0.0004 * 700.0 / 0.2
	var k22 := 0.0003 * 700.0 / 0.1
	assert_near(R0Ngm.r0(m), _closed_form_r0(k11, k12, k21, k22), 1e-9)


func test_each_species_keeps_its_population_with_vital_dynamics() -> void:
	var pop := population([[0.4, 0.1], [0.2, 0.3]],
		[{"N": 300, "I0": 3, "mu": 0.02}, {"N": 700, "I0": 1, "mu": 0.005, "k_E": 3}])
	var m := compile("seir", pop)
	assert_eq(m.error, "")
	var rec := OdeRK4.integrate(m, 200.0, 0.1)
	var last := rec.states[rec.states.size() - 1]
	assert_near(m.species_alive(last)[0], 300.0, 1e-6)
	assert_near(m.species_alive(last)[1], 700.0, 1e-6)
	assert_eq(rec.totals.size(), 2 * 4, "uma série por espécie e compartimento")
	assert_eq(m.slot(1, 2), 6)


func test_dead_end_host() -> void:
	var pop := Population.load_file("res://data/populacoes/caes_humanos.json")
	var m := compile("sir", pop)
	assert_near(R0Ngm.r0_within(m, 1), 0.0, 1e-12, "humanos não transmitem")
	assert_near(R0Ngm.r0(m), R0Ngm.r0_within(m, 0), 1e-9, "R₀ = R₀ dos cães")
	assert_near(R0Ngm.r0(m), 0.45 / 0.2, 1e-9)
	var rec := OdeRK4.integrate(m, 150.0, 0.1)
	var humans_r := rec.totals[m.slot(1, 2)]
	assert_true(humans_r[humans_r.size() - 1] > 1.0, "transbordamento para humanos")


func test_zero_waifw_has_finite_r0() -> void:
	var pop := population([[0.0, 0.0], [0.0, 0.0]], [{"N": 300, "I0": 2}, {"N": 700, "I0": 1}])
	var m := compile("sir", pop)
	assert_near(R0Ngm.r0(m), 0.0, 1e-12)
	var s := Summary.compute(m, OdeRK4.integrate(m, 20.0, 0.1))
	assert_near(float(s["r0_ngm"]), 0.0, 1e-12)


func test_two_species_endemic_equilibrium() -> void:
	var pop := population([[0.3, 0.05], [0.1, 0.25]], [{"N": 400, "I0": 5}, {"N": 600, "I0": 0, "gamma": 0.15}])
	var m := compile("sis", pop)
	var x: PackedFloat64Array = Equilibrium.find(m)["x"]
	var d := m.derivatives(x)
	for i in m.accumulator_index:
		assert_near(d[i], 0.0, 1e-6, "derivada %d" % i)
	assert_near(m.species_alive(x)[0], 400.0, 1e-6)
	assert_near(m.species_alive(x)[1], 600.0, 1e-6)
	assert_true(m.compartment_totals(x)[m.slot(1, 1)] > 1.0, "endêmico nas duas espécies")


func test_summary_hides_single_species_formulas() -> void:
	var pop := population([[0.3, 0.1], [0.05, 0.2]], [{"N": 300, "I0": 2}, {"N": 700, "I0": 0}])
	var m := compile("sir", pop)
	var s := Summary.compute(m, OdeRK4.integrate(m, 100.0, 0.1))
	for key in ["r0_analytic", "final_size_theory", "hit", "critical_coverage", "extinction_prob"]:
		assert_true(is_nan(float(s[key])), key + " não se aplica a várias espécies")
	assert_eq((s["r0_species"] as PackedFloat64Array).size(), 2)
	assert_near(float(s["infected_initial"]), 2.0, 1e-12)
	assert_true(float(s["final_size_obs"]) > 0.0)
