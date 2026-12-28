extends TestCase
## Métricas: tamanho final (teste 3), equilíbrios endêmicos (teste 4),
## R₀ pela matriz de próxima geração (teste 5), Rₜ e casos-limite.


func _def(model_id: String) -> ModelDefinition:
	return ModelLoader.load_model("res://models/%s.json" % model_id)


func _compile(model_id: String, overrides: Dictionary = {}, density: bool = false) -> CompiledModel:
	var def := _def(model_id)
	var params := def.param_defaults()
	params.merge(overrides, true)
	return CompiledModel.new(def, params, density)


func _analytic_r0(m: CompiledModel) -> float:
	return Expr.evaluate(m.definition.analytic["r0"], m.expression_vars())


## Soluções de z = 1 − e^(−R₀z) (forma clássica, S₀ = N).
func test_final_size_known() -> void:
	assert_near(FinalSize.solve(2.0), 0.7968121300, 1e-9, "R₀ = 2")
	assert_near(FinalSize.solve(3.0), 0.9404797907, 1e-9, "R₀ = 3")
	assert_near(FinalSize.solve(1.5), 0.5828116439, 1e-9, "R₀ = 1,5")
	assert_near(FinalSize.solve(0.8), 0.0, 1e-12, "R₀ < 1 → 0")
	var z := FinalSize.solve(2.5, 0.99)
	assert_near(z, 1.0 - 0.99 * exp(-2.5 * z), 1e-12, "raiz da forma com S₀/N")


## Teste 3: o tamanho final da EDO (SIR) satisfaz z = 1 − (S₀/N)e^(−R₀z).
func test_sir_final_size_matches_ode() -> void:
	for r0 in [1.5, 2.0, 3.0, 5.0]:
		var m := _compile("sir", {"beta": 0.1 * r0, "gamma": 0.1})
		var rec := OdeRK4.integrate(m, 1500.0, 0.1)
		var last := rec.t.size() - 1
		var observed: float = rec.totals[2][last] / 1000.0
		var theory := FinalSize.solve(r0, 995.0 / 1000.0)
		assert_near(observed, theory, 1e-4, "tamanho final SIR com R₀=%s" % r0)
		var s := Summary.compute(m, rec)
		assert_near(s["final_size_obs"], observed, 1e-9, "Summary.final_size_obs")
		assert_near(s["final_size_theory"], theory, 1e-12, "Summary.final_size_theory")


## A mesma relação vale para o SEIR sem dinâmica vital.
func test_seir_final_size_matches_ode() -> void:
	var m := _compile("seir")
	var rec := OdeRK4.integrate(m, 2000.0, 0.1)
	var observed: float = rec.totals[3][rec.t.size() - 1] / 1000.0
	assert_near(observed, FinalSize.solve(3.0, 0.995), 1e-4, "tamanho final SEIR")


## Teste 4: equilíbrios endêmicos analíticos (SIS e SIRS) vs integração longa e numérico.
func test_endemic_sis_sirs() -> void:
	var sis := _compile("sis")
	var rec := OdeRK4.integrate(sis, 1000.0, 0.1)
	var s := Summary.compute(sis, rec)
	assert_near(s["endemic"]["I"], 1000.0 * (1.0 - 0.1 / 0.3), 1e-9, "I* SIS analítico")
	assert_near(rec.totals[1][rec.t.size() - 1], s["endemic"]["I"], 1e-6, "SIS converge a I*")

	var sirs := _compile("sirs")
	var rec2 := OdeRK4.integrate(sirs, 20000.0, 0.5)
	var s2 := Summary.compute(sirs, rec2)
	var omega := 1.0 / 180.0
	var s_star := 1000.0 / 3.0
	var i_star := omega * (1000.0 - s_star) / (0.1 + omega)
	assert_near(s2["endemic"]["S"], s_star, 1e-9, "S* SIRS")
	assert_near(s2["endemic"]["I"], i_star, 1e-9, "I* SIRS")
	var last := rec2.t.size() - 1
	assert_near(rec2.totals[0][last], s_star, 1e-3, "SIRS converge a S*")
	assert_near(rec2.totals[1][last], i_star, 1e-3, "SIRS converge a I*")

	var eq := sirs.compartment_totals(Equilibrium.find(sirs)["x"])
	assert_near(eq[0], s_star, 1e-6, "numérico: S* SIRS")
	assert_near(eq[1], i_star, 1e-6, "numérico: I* SIRS")


## Com Erlang(k) e μ = 0, o equilíbrio do SIRS só depende da média do período infeccioso.
func test_numeric_endemic_with_erlang() -> void:
	var m := _compile("sirs", {"k_I": 3})
	var rec := OdeRK4.integrate(m, 300.0, 0.1)
	var s := Summary.compute(m, rec)
	assert_eq(s["endemic_source"], "numeric", "fonte do equilíbrio")
	var omega := 1.0 / 180.0
	assert_near(s["endemic"]["I"], omega * (1000.0 - 1000.0 / 3.0) / (0.1 + omega), 1e-6, "I* Erlang")


## Teste 5: R₀ por NGM igual ao analítico em todos os modelos clássicos.
func test_r0_ngm_matches_analytic() -> void:
	var cases := [
		{}, {"mu": 0.02}, {"beta": 0.9, "gamma": 0.25}, {"beta": 0.05, "mu": 0.001},
		{"sigma": 0.5, "mu": 0.01}, {"omega": 0.05, "mu": 0.005}, {"nu": 0.05, "epsilon": 0.6},
	]
	for path in ModelLoader.list_models():
		var id := path.get_file().get_basename()
		for density in [false, true]:
			for c: Dictionary in cases:
				var overrides := c.duplicate()
				if density:
					overrides["beta"] = overrides.get("beta", 0.3) / 1000.0
				var m := _compile(id, overrides, density)
				assert_rel(R0Ngm.r0(m), _analytic_r0(m), 1e-9,
					"R₀ NGM vs analítico: %s %s densidade=%s" % [id, c, density])


## Erlang: com μ = 0 o R₀ não muda; com μ > 0 o tempo infeccioso esperado é
## (1 − q^k)/μ, q = kγ/(kγ + μ).
func test_r0_ngm_with_erlang() -> void:
	var seir := _compile("seir", {"k_E": 2, "k_I": 3})
	assert_rel(R0Ngm.r0(seir), 3.0, 1e-9, "SEIR Erlang, μ = 0")
	var k := 3.0
	var gamma := 0.1
	var mu := 0.02
	var sir := _compile("sir", {"k_I": 3, "mu": mu})
	var q := k * gamma / (k * gamma + mu)
	assert_rel(R0Ngm.r0(sir), 0.3 * (1.0 - pow(q, k)) / mu, 1e-9, "SIR Erlang, μ > 0")


func test_rt_sir_equals_r0_s_over_n() -> void:
	var m := _compile("sir")
	var rec := OdeRK4.integrate(m, 100.0, 0.1)
	Summary.fill_rt(m, rec)
	assert_eq(rec.rt.size(), rec.t.size(), "uma Rₜ por ponto")
	for i in range(0, rec.t.size(), 97):
		assert_near(rec.rt[i], 3.0 * rec.totals[0][i] / 1000.0, 1e-9, "Rₜ = R₀·S/N em t=%s" % rec.t[i])


func test_rv_with_initial_coverage() -> void:
	var leaky := _compile("sirv_leaky", {"p0": 0.5, "epsilon": 0.8, "nu": 0.0})
	var s := Summary.compute(leaky, OdeRK4.integrate(leaky, 10.0, 0.1))
	# Rv = R₀·[S₀ + (1−ε)V₀]/N, com V₀ = p₀(N − I₀) e S₀ = (1 − p₀)(N − I₀).
	var expected := 3.0 * (0.5 * 995.0 + 0.2 * 0.5 * 995.0) / 1000.0
	assert_near(s["rv"], expected, 1e-9, "R_v leaky")
	assert_near(s["critical_coverage"], (1.0 - 1.0 / 3.0) / 0.8, 1e-12, "cobertura crítica")
	assert_near(s["hit"], 2.0 / 3.0, 1e-12, "limiar de imunidade de rebanho")
	assert_near(s["extinction_prob"], pow(1.0 / expected, 5.0), 1e-12, "extinção precoce (1/R_v)^I₀")


func test_peak() -> void:
	var m := _compile("sir")
	var rec := OdeRK4.integrate(m, 200.0, 0.1)
	var s := Summary.compute(m, rec)
	var best := 0
	for i in rec.t.size():
		if rec.totals[1][i] > rec.totals[1][best]:
			best = i
	assert_near(s["peak_value"], rec.totals[1][best], 1e-12, "valor do pico")
	assert_near(s["peak_t"], rec.t[best], 1e-12, "tempo do pico")
	# Pico do SIR: I_max = N − N/R₀·(1 + ln R₀) + I₀ − ... (forma exata com S₀):
	# I_max = S₀ + I₀ − (N/R₀)(1 + ln(R₀·S₀/N)).
	var exact := 1000.0 - (1000.0 / 3.0) * (1.0 + log(3.0 * 995.0 / 1000.0))
	assert_near(s["peak_value"], exact, 0.05, "pico analítico do SIR")


func test_r0_gamma_zero_is_inf() -> void:
	var m := _compile("sir", {"gamma": 0.0})
	assert_true(is_inf(R0Ngm.r0(m)), "R₀ infinito com γ = 0")
	var s := Summary.compute(m, OdeRK4.integrate(m, 20.0, 0.1))
	assert_near(s["hit"], 1.0, 0.0, "limiar = 1")
	assert_near(s["extinction_prob"], 0.0, 0.0, "extinção = 0")


func test_subcritical_metrics() -> void:
	var m := _compile("sir", {"beta": 0.05})
	var s := Summary.compute(m, OdeRK4.integrate(m, 400.0, 0.1))
	assert_near(s["r0_ngm"], 0.5, 1e-12, "R₀ = 0,5")
	assert_near(s["hit"], 0.0, 0.0, "limiar 0")
	assert_near(s["extinction_prob"], 1.0, 0.0, "extinção certa")
	assert_true(s["final_size_theory"] < 0.02, "tamanho final pequeno")
	assert_true(s["endemic"].is_empty(), "sem equilíbrio endêmico")


func test_analytic_hidden_when_erlang() -> void:
	var m := _compile("sir", {"k_I": 2, "mu": 0.01})
	var s := Summary.compute(m, OdeRK4.integrate(m, 20.0, 0.1))
	assert_true(is_nan(s["r0_analytic"]), "fórmula clássica não se aplica com k > 1")


func test_rng_reproducible() -> void:
	var a := Rng.new(42)
	var b := Rng.new(42)
	var c := Rng.new(43)
	var same := true
	var differs := false
	for i in 100:
		var x := a.randf()
		same = same and is_equal_approx(x, b.randf())
		differs = differs or not is_equal_approx(x, c.randf())
	assert_true(same, "mesma seed → mesma sequência")
	assert_true(differs, "seeds diferentes → sequências diferentes")
	assert_eq(a.seed, 42, "seed exposta")


## Rₜ pequeno (fim da epidemia) não pode tornar a iteração lenta nem imprecisa.
func test_rt_fast_and_accurate_when_small() -> void:
	var m := _compile("seir", {"k_I": 5})
	# O limite é relativo à integração, para não depender da máquina nem da carga dela: hoje
	# são 0,3; antes da NGM reduzida, eram cerca de 7.
	var start := Time.get_ticks_usec()
	var rec := OdeRK4.integrate(m, 400.0, 0.1)
	var integrated := Time.get_ticks_usec()
	Summary.fill_rt(m, rec)
	var ratio := float(Time.get_ticks_usec() - integrated) / (integrated - start)
	assert_true(ratio < 1.0, "fill_rt levou %.2f do tempo da integração" % ratio)
	var last := rec.t.size() - 1
	assert_near(rec.rt[last], 3.0 * rec.totals[0][last] / 1000.0, 1e-12, "Rₜ = R₀·S/N no fim")


## Matriz periódica (dois hospedeiros que só se infectam mutuamente): ρ = √(ab).
func test_spectral_radius_periodic() -> void:
	var k: Array[PackedFloat64Array] = [PackedFloat64Array([0.0, 4.0]), PackedFloat64Array([1.0, 0.0])]
	assert_near(Linalg.spectral_radius_nonneg(k), 2.0, 1e-12, "ρ de matriz periódica 2×2")
	var k3: Array[PackedFloat64Array] = [
		PackedFloat64Array([0.0, 2.0, 0.0]), PackedFloat64Array([0.0, 0.0, 2.0]), PackedFloat64Array([2.0, 0.0, 0.0])]
	assert_near(Linalg.spectral_radius_nonneg(k3), 2.0, 1e-9, "ρ de matriz cíclica 3×3")


## "endemic": {} no JSON pede o equilíbrio numérico mesmo com k = 1 (modelo sem fórmula).
func test_numeric_endemic_without_formula() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://models/sirs.json"))
	data["analytic"]["endemic"] = {}
	var def := ModelLoader.parse(data)
	var m := CompiledModel.new(def, def.param_defaults(), false)
	var s := Summary.compute(m, OdeRK4.integrate(m, 300.0, 0.1))
	assert_eq(s["endemic_source"], "numeric", "fonte numérica")
	var omega := 1.0 / 180.0
	assert_near(s["endemic"].get("I", -1.0), omega * (1000.0 - 1000.0 / 3.0) / (0.1 + omega), 1e-6, "I* numérico")
