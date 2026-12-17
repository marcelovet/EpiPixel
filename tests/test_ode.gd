extends TestCase
## Modelo compilado e integração RK4 (testes 1 e 2 da especificação).


func _compile(model_id: String, overrides: Dictionary = {}, density: bool = false) -> CompiledModel:
	var def := ModelLoader.load_model("res://models/%s.json" % model_id)
	var params := def.param_defaults()
	params.merge(overrides, true)
	return CompiledModel.new(def, params, density)


func _max_population_error(rec: Recorder, n: float) -> float:
	var worst := 0.0
	for i in rec.t.size():
		var total := 0.0
		for series in rec.totals:
			total += series[i]
		worst = maxf(worst, absf(total - n))
	return worst


## Teste 1: conservação de N (sem dinâmica vital e com nascimentos = mortes).
func test_conservation_all_models() -> void:
	for path in ModelLoader.list_models():
		var id := path.get_file().get_basename()
		for mu in [0.0, 0.02]:
			var m := _compile(id, {"mu": mu, "p0": 0.3, "k_I": 3})
			assert_eq(m.error, "", "compilação " + id)
			var rec := OdeRK4.integrate(m, 200.0, 0.1)
			assert_true(_max_population_error(rec, 1000.0) < 1e-6 * 1000.0,
				"N conservado em %s (μ=%s): erro %s" % [id, mu, _max_population_error(rec, 1000.0)])


## Teste 2: SIS tem solução logística exata
## I(t) = I* / [1 + (I*/I₀ − 1)·e^(−(β−γ)t)], I* = N(1 − γ/β).
func test_sis_logistic() -> void:
	var beta := 0.3
	var gamma := 0.1
	var n := 1000.0
	var i0 := 5.0
	var m := _compile("sis", {"beta": beta, "gamma": gamma, "N": n, "I0": i0})
	var rec := OdeRK4.integrate(m, 200.0, 0.1)
	var i_star := n * (1.0 - gamma / beta)
	var worst := 0.0
	var idx := m.definition.compartment_index("I")
	for k in rec.t.size():
		var exact := i_star / (1.0 + (i_star / i0 - 1.0) * exp(-(beta - gamma) * rec.t[k]))
		worst = maxf(worst, absf(rec.totals[idx][k] - exact) / exact)
	assert_true(worst < 1e-6, "erro relativo máximo RK4 vs logística: %s" % worst)


func test_initial_clamped() -> void:
	var m := _compile("sir", {"N": 1000.0, "I0": 5000.0})
	var x := m.compartment_totals(m.initial_state())
	assert_near(x[1], 1000.0, 1e-9, "I(0) limitado a N")
	assert_near(x[0], 0.0, 1e-9, "S(0) não negativo")
	var v := _compile("sirv_aon", {"N": 1000.0, "I0": 5.0, "p0": 1.0, "epsilon": 0.9})
	var xv := v.compartment_totals(v.initial_state())
	assert_near(xv[3], 0.9 * 995.0, 1e-9, "V(0) = ε·p₀·(N − I₀)")
	assert_near(xv[0], 995.0 - 0.9 * 995.0, 1e-9, "S(0) = resto")


func test_large_dt_nonnegative() -> void:
	# γ·Δt = 5 está fora da região de estabilidade do RK4 e geraria negativos.
	var m := _compile("sir", {"gamma": 5.0, "dt": 1.0})
	var rec := OdeRK4.integrate(m, 50.0, 1.0)
	var min_value := INF
	for series in rec.totals:
		for v in series:
			min_value = minf(min_value, v)
	assert_true(min_value >= 0.0, "estados não negativos (mín %s)" % min_value)
	assert_true(rec.clipped, "recorte sinalizado")


## Sem transmissão, a fração que permanece em I segue a sobrevivência Erlang(k, kγ):
## P(T > t) = Σ_{n=0}^{k−1} e^(−kγt) (kγt)^n / n!
func test_erlang_conserves_and_mean() -> void:
	var k := 3
	var gamma := 0.1
	var m := _compile("sir", {"beta": 0.0, "gamma": gamma, "k_I": k, "I0": 100.0})
	var rec := OdeRK4.integrate(m, 60.0, 0.05)
	var idx := m.definition.compartment_index("I")
	for target_t in [5.0, 10.0, 20.0, 40.0]:
		var row := rec.index_at(target_t)
		var a := k * gamma * rec.t[row]
		var surv := 0.0
		var term := 1.0
		for j in k:
			if j > 0:
				term *= a / j
			surv += term
		surv *= exp(-a)
		assert_near(rec.totals[idx][row] / 100.0, surv, 1e-6, "sobrevivência Erlang em t=%s" % target_t)
	assert_true(_max_population_error(rec, 1000.0) < 1e-6, "N conservado com Erlang")


## A incidência acumulada (Σ fluxos de contato) é igual ao total que deixou S no SIR sem demografia.
func test_cumulative_incidence_matches_depletion() -> void:
	var m := _compile("sir")
	var rec := OdeRK4.integrate(m, 300.0, 0.1)
	var last := rec.t.size() - 1
	var s_idx := m.definition.compartment_index("S")
	assert_near(rec.cumulative[last], rec.totals[s_idx][0] - rec.totals[s_idx][last], 1e-6,
		"incidência acumulada = S(0) − S(t)")


func test_density_mode_scales_force_of_infection() -> void:
	# Densidade com β' = β/N deve reproduzir a frequência enquanto N é constante.
	var freq := OdeRK4.integrate(_compile("sir"), 100.0, 0.1)
	var dens := OdeRK4.integrate(_compile("sir", {"beta": 0.3 / 1000.0}, true), 100.0, 0.1)
	var last := freq.t.size() - 1
	assert_near(dens.totals[1][last], freq.totals[1][last], 1e-6, "I(100) igual nos dois modos")


func test_transition_fluxes_sir() -> void:
	var m := _compile("sir")
	var x := m.initial_state()
	var f := m.transition_fluxes(x)
	# S→I: β·S·I/N = 0,3·995·5/1000; I→R: γ·I = 0,5
	assert_near(f[0], 0.3 * 995.0 * 5.0 / 1000.0, 1e-12, "fluxo de infecção")
	assert_near(f[1], 0.5, 1e-12, "fluxo de recuperação")
	assert_near(m.incidence_rate(x), f[0], 1e-12, "incidência = fluxo de contato")
