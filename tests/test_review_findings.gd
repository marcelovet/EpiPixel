extends TestCase
## Regressões da revisão independente (docs/revisao/00-parecer.md): extinção com
## imunidade inicial (A1), equilíbrio endêmico numérico (A2) e valor esperado do R₀
## emergente dos casos iniciais (A7).


func _model(id: String, overrides: Dictionary, pop: Population = null) -> CompiledModel:
	var def := ModelLoader.load_model("res://models/%s.json" % id)
	var p := def.param_defaults()
	p.merge(overrides, true)
	return CompiledModel.new(def, p, false, pop)


func _summary(m: CompiledModel, t_max: float) -> Dictionary:
	return Summary.compute(m, OdeRK4.integrate(m, t_max, 0.1))


## A1: a extinção parte da população em t = 0, com os vacinados: q = 1/R_v.
func test_extinction_accounts_for_initial_vaccination() -> void:
	for id in ["sirv_leaky", "sirv_aon"]:
		var s := _summary(_model(id, {"p0": 0.5, "nu": 0.0}), 10.0)
		assert_near(s["rv"], 1.64175, 1e-9, id + ": R_v")
		assert_near(s["extinction_prob"], pow(1.0 / 1.64175, 5), 1e-9, id + ": (1/R_v)^I₀")
	var blocked := _summary(_model("sirv_leaky", {"p0": 0.9, "nu": 0.0}), 10.0)
	assert_near(blocked["extinction_prob"], 1.0, 0.0, "R_v < 1: extinção certa, embora R₀ > 1")


## A2: S* = N/R₀ também com Erlang, sem depender de t_max.
func test_endemic_equilibrium_with_long_lifespan() -> void:
	for id in ["sir", "seir"]:
		for years in [2, 5, 10, 20]:
			for t_max in [200.0, 3000.0]:
				var m := _model(id, {"mu": 1.0 / (365.0 * years), "k_E": 3, "k_I": 3})
				var s := _summary(m, t_max)
				var label := "%s, %d anos, t_max %d" % [id, years, int(t_max)]
				assert_eq(s["endemic_source"], "numeric", label)
				assert_near(s["endemic"].get("S", -1.0), 1000.0 / float(s["r0_ngm"]), 1e-6, label + ": S*")
				assert_true(s["endemic"].get("I", 0.0) > 0.5, label + ": I* > 0")


func test_endemic_equilibrium_of_example_populations() -> void:
	for path in Population.list_files():
		for id in ["sir", "seir", "sis", "sirs"]:
			for mu in [0.001, 0.0005, 0.0001]:
				var m := _model(id, {"mu": mu}, Population.load_file(path))
				var eq := Equilibrium.find(m)
				var label := "%s %s μ=%s" % [path.get_file(), id, mu]
				assert_eq(eq["status"], Equilibrium.Status.FOUND, label)
				if eq["status"] != Equilibrium.Status.FOUND:
					continue
				var x: PackedFloat64Array = eq["x"]
				var d := m.derivatives(x)
				var worst := 0.0
				for i in m.accumulator_index:
					worst = maxf(worst, absf(d[i]))
				assert_true(worst < 1e-8, "%s: resíduo %s" % [label, worst])
				assert_true(m.infection_pressure(x)[0] > 1e-6, label + ": com infecção")


func test_endemic_equilibrium_near_threshold_and_absent() -> void:
	var near := _model("sir", {"beta": 0.1021, "gamma": 0.1, "mu": 0.001, "k_I": 2})
	var s := _summary(near, 50.0)
	assert_true(s["r0_ngm"] > 1.0 and s["r0_ngm"] < 1.05, "R₀ pouco acima de 1")
	assert_near(s["endemic"].get("S", -1.0), 1000.0 / float(s["r0_ngm"]), 1e-5, "S* perto do limiar")
	var none := Equilibrium.find(_model("sir", {}))
	assert_eq(none["status"], Equilibrium.Status.NONE, "sem reposição de suscetíveis não há equilíbrio endêmico")


## A7: casos secundários esperados dos casos iniciais, sem espaço: ∫β·s(t)·e^(−γt) dt.
func test_expected_secondary_cases_of_index_cases() -> void:
	assert_near(_summary(_model("sir", {}), 200.0)["index_cases_expected"], 2.649, 0.002, "SIR padrão")
	assert_near(_summary(_model("seir", {}), 200.0)["index_cases_expected"], 2.880, 0.002, "SEIR padrão")
	# Valores do oráculo da réplica (docs/revisao/04-replica.md): Erlang, mortes, espécies.
	assert_near(_summary(_model("sir", {"k_I": 3}), 200.0)["index_cases_expected"], 2.7861, 5e-4, "SIR k_I = 3")
	assert_near(_summary(_model("seir", {"k_E": 3, "k_I": 3, "mu": 1.0 / 730.0}), 200.0)["index_cases_expected"], 2.9152,
		5e-4, "SEIR k = 3/3 com mortes")
	var dogs := Population.load_file("res://data/populacoes/caes_humanos.json")
	assert_near(_summary(_model("sir", {"mu": 0.001}, dogs), 200.0)["index_cases_expected"], 2.3417, 5e-4, "duas espécies")
	# Quase sem infectados, S ≈ N durante todo o período infeccioso: volta ao R₀.
	var rare := _model("sir", {"N": 100000, "I0": 1, "beta": 0.12, "k_I": 4})
	assert_near(_summary(rare, 300.0)["index_cases_expected"], 1.2, 0.002, "população grande, um caso")


func test_expected_secondary_cases_match_well_mixed_abm() -> void:
	var m := _model("sir", {})
	var expected: float = _summary(m, 80.0)["index_cases_expected"]
	var rules := AbmRules.new(m)
	var c := AbmConfig.new()
	c.movement = AbmConfig.Movement.WELL_MIXED
	c.seed = 31
	var e := Ensemble.new(rules, c, 0.1, 80.0, AbmCalibration.measure(rules, c, 0.1, c.seed), 200)
	e.start()
	e.wait()
	var ci := IndicatorsPanel._mean_ci(e.result["r0_emergent"])
	var se := (ci.z - ci.x) / 1.96
	print("    R₀ emergente sem espaço: ABM %.2f (EP %.2f); esperado pela EDO %.2f" % [ci.x, se, expected])
	assert_near(ci.x, expected, 3.0 * se, "R₀ emergente em mistura homogênea")
