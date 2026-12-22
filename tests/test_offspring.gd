extends TestCase
## Sorteio Gama e teoria dos casos secundários com heterogeneidade (EQUACOES.md §8).


func _moments(rng: Rng, shape: float, n: int) -> Vector2:
	var s := 0.0
	var s2 := 0.0
	for i in n:
		var v := rng.gamma(shape)
		s += v
		s2 += v * v
	var mean := s / n
	return Vector2(mean, s2 / n - mean * mean)


func test_gamma_sample_moments() -> void:
	var rng := Rng.new(11)
	for shape in [0.3, 1.0, 4.0]:
		var n := 40000
		var mv := _moments(rng, shape, n)
		# Gama(k, 1): média k, variância k.
		assert_near(mv.x, shape, 4.0 * sqrt(shape / n), "média, k = %s" % shape)
		assert_rel(mv.y, shape, 0.08, "variância, k = %s" % shape)


func test_gamma_is_reproducible() -> void:
	var a := Rng.new(5)
	var b := Rng.new(5)
	for i in 50:
		assert_eq(a.gamma(0.7), b.gamma(0.7))


func test_variance_formula() -> void:
	assert_near(Offspring.variance(2.0, 0.0, 1), 6.0, 1e-12, "geométrica (sem heterogeneidade, exponencial)")
	assert_near(Offspring.variance(2.0, 0.5, 0), 10.0, 1e-12, "limite de Lloyd-Smith: R₀ + R₀²/k")
	assert_near(Offspring.variance(2.0, 0.0, 0), 2.0, 1e-12, "Poisson (duração fixa, sem heterogeneidade)")
	assert_near(Offspring.variance(3.0, 2.0, 4), 3.0 + 9.0 * (1.25 * 1.5 - 1.0), 1e-12)


func test_extinction_without_heterogeneity() -> void:
	assert_near(Offspring.extinction(2.0, 0.0, 1), 0.5, 1e-9, "exponencial: 1/R₀")
	# Duração fixa: q = exp(−R₀(1 − q)) → 0,2032 para R₀ = 2.
	assert_near(Offspring.extinction(2.0, 0.0, 0), 0.20319, 1e-4)
	assert_near(Offspring.extinction(0.8, 0.0, 1), 1.0, 1e-12, "R₀ ≤ 1: extinção certa")
	assert_near(Offspring.extinction(0.8, 0.3, 1), 1.0, 1e-12)


func test_extinction_matches_lloyd_smith_limit() -> void:
	for k in [0.1, 0.5, 2.0]:
		var q := 0.0
		for i in 20000:
			q = pow(1.0 + 2.0 * (1.0 - q) / k, -k)
		assert_near(Offspring.extinction(2.0, k, 0), q, 1e-4, "k = %s" % k)


func test_extinction_general_case_by_monte_carlo_of_generating_function() -> void:
	# q é ponto fixo de G(q) = E_Y[(1 + R₀·Y·(1 − q)/m)^(−m)]: confere G(q) = q por amostragem.
	var r0 := 2.5
	var k := 0.4
	var m := 3
	var q := Offspring.extinction(r0, k, m)
	var rng := Rng.new(3)
	var g := 0.0
	var n := 200000
	for i in n:
		var y := rng.gamma(k) / k
		g += pow(1.0 + r0 * y * (1.0 - q) / m, -m)
	assert_near(g / n, q, 0.004)
	assert_true(q > Offspring.extinction(r0, 0.0, m), "superespalhadores aumentam a extinção precoce")


func test_summary_extinction_uses_erlang_infectious_period() -> void:
	var def := ModelLoader.load_model("res://models/sir.json")
	var p := def.param_defaults()
	p.merge({"beta": 0.2, "gamma": 0.1, "I0": 2, "k_I": 3}, true)
	var m := CompiledModel.new(def, p, false)
	var s := Summary.compute(m, OdeRK4.integrate(m, 10.0, 0.1))
	assert_eq(s["offspring_m"], 3, "estágios do compartimento infeccioso")
	assert_near(s["extinction_prob"], pow(Offspring.extinction(2.0 * 0.998, 0.0, 3), 2), 1e-9, "q^I₀ com m = 3 e R_v = R₀·S₀/N")
	assert_true(s["extinction_prob"] < 0.25, "Erlang: menos extinção que (1/R₀)^I₀")
	p["k_I"] = 1
	m = CompiledModel.new(def, p, false)
	s = Summary.compute(m, OdeRK4.integrate(m, 10.0, 0.1))
	assert_near(s["extinction_prob"], pow(1.0 / (2.0 * 0.998), 2), 1e-9, "exponencial: (1/R_v)^I₀")
