extends TestCase
## Validação estatística da Fase 3a: ABM × EDO por espécie, casos secundários com
## heterogeneidade (superespalhadores) e extinção precoce (EQUACOES.md §7–§8).

const MultiOde := preload("res://tests/test_multispecies_ode.gd")
const SpeciesTests := preload("res://tests/test_abm_species.gd")
const SimTests := preload("res://tests/test_abm_sim.gd")


## Aceite 5: duas espécies em mistura homogênea; o pico da curva média de I de cada
## espécie fica a menos de 10% do da EDO (altura e tempo).
func test_two_species_converge_to_ode_per_species() -> void:
	var pop := MultiOde.population([[0.3, 0.1], [0.12, 0.2]],
		[{"N": 400, "I0": 10}, {"N": 600, "I0": 5, "gamma": 0.12}])
	var model := MultiOde.compile("sir", pop)
	var ode := OdeRK4.integrate(model, 200.0, 0.1)
	var rules := AbmRules.new(model)
	var c := SpeciesTests.mixed_config()
	c.seed = 31
	var e := Ensemble.new(rules, c, 0.1, 200.0, AbmCalibration.measure(rules, c, 0.1, c.seed), 100)
	e.start()
	e.wait()
	for g in 2:
		var s := model.slot(g, 1)
		var ode_peak := AbmMetrics.peak(ode.totals[s], ode.t)
		var abm_peak := AbmMetrics.peak(e.result["mean"][s], e.result["t"])
		print("    espécie %d: pico EDO %.1f em t=%.1f; ABM (curva média, 100 réplicas) %.1f em t=%.1f" % [g,
			ode_peak.y, ode_peak.x, abm_peak.y, abm_peak.x])
		assert_rel(abm_peak.y, ode_peak.y, 0.10, "espécie %d: altura do pico" % g)
		assert_rel(abm_peak.x, ode_peak.x, 0.10, "espécie %d: tempo do pico" % g)


## Aceite 6a: casos secundários dos casos-índice com dispersão k. Os índices formam
## uma espécie à parte que infecta uma espécie grande que não transmite, de modo que
## Z conta só a 1ª geração quase sem esgotamento de suscetíveis (~2%).
func test_secondary_cases_follow_negative_binomial_mixture() -> void:
	var k := 0.5
	var r0 := 2.0
	var gamma := 0.25
	var index_n := 50
	var big_n := 4950
	# R₀ (frequência) = β_BA · N_B / N_A / γ.
	var beta := r0 * gamma * index_n / big_n
	var pop := MultiOde.population([[0.0, 0.0], [beta, 0.0]],
		[{"N": index_n, "I0": index_n}, {"N": big_n, "I0": 0}])
	var rules := AbmRules.new(MultiOde.compile("sir", pop, false, {"gamma": gamma}))
	var c := SpeciesTests.mixed_config()
	c.profile(0).dispersion_k = k
	var cbar := AbmCalibration.measure(rules, c, 0.2, 5)
	var replicas := 40
	var counts: Array[PackedInt32Array] = []
	counts.resize(replicas)
	var task := WorkerThreadPool.add_group_task(func(r: int) -> void:
		var sim := AbmSim.new(rules, c, 0.2, 40.0, Ensemble.replica_seed(77, r), cbar)
		sim.run()
		var z := PackedInt32Array()
		z.resize(index_n)
		for src in sim.ev_infector:
			if src >= 0 and src < index_n:
				z[src] += 1
		counts[r] = z, replicas)
	WorkerThreadPool.wait_for_group_task_completion(task)
	var n := 0
	var total := 0.0
	var total2 := 0.0
	for z in counts:
		for v in z:
			n += 1
			total += v
			total2 += v * v
	var mean := total / n
	var variance := total2 / n - mean * mean
	var expected_var := Offspring.variance(r0, k, 1)
	print("    casos secundários (k = %.1f, %d índices): média %.2f (teoria %.2f), variância %.1f (teoria %.1f)" % [
		k, n, mean, r0, variance, expected_var])
	assert_near(mean, r0, 3.0 * sqrt(expected_var / n) + 0.03 * r0, "média = R₀ (com ~2% de esgotamento)")
	assert_rel(variance, expected_var, 0.25, "variância = R₀ + R₀²[(1 + 1/m)(1 + 1/k) − 1]")


## Aceite 6b: extinção precoce com superespalhadores = q^I₀, q da teoria geral.
func test_early_extinction_with_superspreaders() -> void:
	var k := 0.5
	var rules := SimTests.rules_for("sir", {"beta": 0.2, "gamma": 0.1, "I0": 1})
	var c := AbmConfig.new()
	c.movement = AbmConfig.Movement.WELL_MIXED
	c.dispersion_k = k
	c.seed = 909
	var n := 300
	var e := Ensemble.new(rules, c, 0.1, 400.0, AbmCalibration.measure(rules, c, 0.1, c.seed), n)
	e.stop_fraction = Ensemble.EARLY_FRACTION
	e.start()
	e.wait()
	var p_hat := float(e.result["early_extinct"]) / n
	var q := Offspring.extinction(2.0, k, 1)
	var se := sqrt(q * (1.0 - q) / n)
	print("    k = %.1f: extinção precoce observada %.3f; teórica %.3f (sem heterogeneidade 0.500; EP %.3f)" % [
		k, p_hat, q, se])
	assert_near(p_hat, q, 3.0 * se, "extinção precoce com superespalhadores")
	assert_true(q > 0.5 + 3.0 * se, "a teoria prevê mais extinção que 1/R₀")
