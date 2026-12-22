extends TestCase
## Validação estatística do ABM contra a EDO (testes 6 e 7 da especificação) e
## casos do Review Focus (Erlang com dinâmica vital; transmissão por densidade).

const SimTests := preload("res://tests/test_abm_sim.gd")


func _mixed_config(seed: int) -> AbmConfig:
	var c := AbmConfig.new()
	c.movement = AbmConfig.Movement.WELL_MIXED
	c.seed = seed
	return c


## Compara o pico (altura e tempo) do ABM com o da EDO. `of_mean_curve`: pico da curva
## média (teste 6); senão, média dos picos de cada réplica, que não sofre o achatamento
## causado pela dispersão do momento da epidemia entre réplicas (ver EQUACOES.md).
func _check_against_ode(model_id: String, overrides: Dictionary, density: bool, replicas: int,
		t_max: float, tol: float, label: String, of_mean_curve: bool = false) -> void:
	var def := ModelLoader.load_model("res://models/%s.json" % model_id)
	var params := def.param_defaults()
	params.merge(overrides, true)
	var model := CompiledModel.new(def, params, density)
	var ode := OdeRK4.integrate(model, t_max, 0.1)
	var ode_peak := AbmMetrics.peak(Summary.infectious_series(model, ode), ode.t)
	var rules := AbmRules.new(model)
	var c := _mixed_config(2026)
	var c_bar := AbmCalibration.measure(rules, c, 0.1, c.seed)
	var e := Ensemble.new(rules, c, 0.1, t_max, c_bar, replicas)
	e.start()
	e.wait()
	var abm_peak := AbmMetrics.peak(e.result["inf_mean"], e.result["t"])
	var how := "pico da curva média"
	if not of_mean_curve:
		abm_peak = Vector2(_mean(e.result["peak_times"]), _mean(e.result["peaks"]))
		how = "média dos picos"
	print("    %s: pico EDO %.1f em t=%.1f; ABM (%s, %d réplicas) %.1f em t=%.1f" % [label, ode_peak.y, ode_peak.x,
		how, replicas, abm_peak.y, abm_peak.x])
	assert_rel(abm_peak.y, ode_peak.y, tol, label + ": altura do pico")
	assert_rel(abm_peak.x, ode_peak.x, tol, label + ": tempo do pico")


## Teste 6: modo calibrado, mistura homogênea, a curva média reproduz o pico da EDO com
## erro relativo < 10%. A especificação fala em 100 réplicas; usamos 400 porque o valor
## esperado de um modelo exato já fica 7% abaixo da EDO e, com 100, até ele reprova em
## 3,5% das seeds (EQUACOES.md §6.6).
func test_6_abm_converges_to_ode() -> void:
	_check_against_ode("sir", {}, false, 400, 80.0, 0.10, "SIR padrão", true)


## Review Focus 1: Erlang no período latente com mortes competindo.
func test_seir_erlang_with_vital_dynamics() -> void:
	_check_against_ode("seir", {"k_E": 3, "mu": 0.005}, false, 40, 200.0, 0.10, "SEIR k_E=3, μ>0")


## Review Focus 5: transmissão dependente de densidade (b = β·N/c̄).
func test_density_dependent_transmission() -> void:
	_check_against_ode("sir", {"beta": 0.3 / 1000.0}, true, 150, 80.0, 0.10, "SIR densidade")


## Teste 7: extinção precoce ≈ (1/R₀)^I₀ (SIR, período exponencial, I₀ pequeno).
func test_7_early_extinction_probability() -> void:
	for i0 in [1, 2]:
		var rules := SimTests.rules_for("sir", {"beta": 0.2, "gamma": 0.1, "I0": i0})
		var c := _mixed_config(700 + i0)
		var c_bar := AbmCalibration.measure(rules, c, 0.1, c.seed)
		var n := 300
		var e := Ensemble.new(rules, c, 0.1, 400.0, c_bar, n)
		e.stop_fraction = Ensemble.EARLY_FRACTION
		e.start()
		e.wait()
		var p_hat := float(e.result["early_extinct"]) / n
		var p := pow(0.5, i0)
		var se := sqrt(p * (1.0 - p) / n)
		print("    I₀=%d: extinção precoce observada %.3f; teórica %.3f (EP %.3f)" % [i0, p_hat, p, se])
		assert_near(p_hat, p, 3.0 * se, "extinção precoce com I₀ = %d" % i0)


func _mean(values: PackedFloat64Array) -> float:
	var total := 0.0
	for v in values:
		total += v
	return total / values.size()
