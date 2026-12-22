extends TestCase
## Referência estocástica sem espaço e validação do ABM contra ela (revisão A4): um ABM
## correto não reproduz a EDO exatamente, e sim este modelo.


func _rules(id: String, overrides: Dictionary = {}, pop: Population = null) -> AbmRules:
	var def := ModelLoader.load_model("res://models/%s.json" % id)
	var p := def.param_defaults()
	p.merge(overrides, true)
	return AbmRules.new(CompiledModel.new(def, p, false, pop))


func _mixed(seed: int) -> AbmConfig:
	var c := AbmConfig.new()
	c.movement = AbmConfig.Movement.WELL_MIXED
	c.seed = seed
	return c


## `contact_error` multiplica c̄: simula um erro de calibração.
func _ensemble(rules: AbmRules, seed: int, replicas: int, reference_runs: int, contact_error: float = 1.0,
		t_max: float = T_MAX) -> Dictionary:
	var c := _mixed(seed)
	var c_bar := AbmCalibration.measure(rules, c, 0.1, seed)
	for i in c_bar.size():
		c_bar[i] *= contact_error
	var e := Ensemble.new(rules, c, 0.1, t_max, c_bar, replicas)
	e.reference_runs = reference_runs
	e.start()
	e.wait()
	return e.result


## Média (x) e erro-padrão (y).
func _stats(values: PackedFloat64Array) -> Vector2:
	var ci := IndicatorsPanel._mean_ci(values)
	return Vector2(ci.x, (ci.z - ci.x) / 1.96)


## Contra o Gillespie independente da revisão, N = 1000, I₀ = 5: curva média 280,9
## (01-derivacao.md §7.3); média dos picos lidos na grade de 0,1 dia, 309,8 ± 0,2
## (06-treplica.md §2.4). O máximo contínuo, de 01, fica 1,0 acima do pico na grade.
func test_reference_matches_independent_gillespie() -> void:
	var ref: Dictionary = _ensemble(_rules("sir"), 11, 0, 2000)["reference"]
	var peaks := _stats(ref["peaks"])
	print("    referência: curva média %.1f (Gillespie 280,9); picos %.1f ± %.1f (Gillespie 309,8)" % [
		ref["curve_peak"].y, peaks.x, peaks.y])
	assert_rel(ref["curve_peak"].y, 280.9, 0.01, "pico da curva média")
	assert_near(peaks.x, 309.8, 3.0 * sqrt(peaks.y * peaks.y + 0.2 * 0.2), "média dos picos")


## Margem além do acaso: erro amostral de c̄ (DP 0,4% em mistura homogênea, que move o pico
## em proporção parecida).
const CALIBRATION_MARGIN := 0.005
## Horizonte: além dos picos (≤ ~50 dias em média), sem a cauda da epidemia.
const T_MAX := 100.0


## Diferença tolerada entre as médias dos picos: margem da calibração + 2 EP.
func _tolerance(abm: Vector2, ref: Vector2) -> float:
	return CALIBRATION_MARGIN * ref.x + 2.0 * sqrt(abm.y * abm.y + ref.y * ref.y)


func test_abm_matches_stochastic_reference() -> void:
	var pop := Population.parse({"id": "p", "species": [
		{"id": "a", "params": {"N": 400, "I0": 10}}, {"id": "b", "params": {"N": 600, "I0": 5, "gamma": 0.12}}],
		"waifw": [[0.3, 0.1], [0.12, 0.2]]})
	for case in [["sir", {}, null], ["seir", {"k_I": 3, "mu": 0.002}, null], ["sir", {}, pop]]:
		var rules := _rules(case[0], case[1], case[2])
		var result := _ensemble(rules, 77, 300, 1000)
		var abm := _stats(result["peaks"])
		var ref := _stats(result["reference"]["peaks"])
		var label := "%s, %d espécie(s)" % [case[0], rules.species]
		print("    %s: picos do ABM %.1f ± %.1f; referência %.1f ± %.1f" % [label, abm.x, abm.y, ref.x, ref.y])
		assert_near(abm.x, ref.x, _tolerance(abm, ref), label)


## A janela de ±10% em torno da EDO (teste 6) aceita um erro de calibração de 5%; esta não.
func test_reference_detects_calibration_error() -> void:
	for error in [0.95, 1.05]:
		var result := _ensemble(_rules("sir"), 77, 150, 1000, error)
		var abm := _stats(result["peaks"])
		var ref := _stats(result["reference"]["peaks"])
		print("    c̄ × %.2f: picos do ABM %.1f; referência %.1f (tolerância %.1f)" % [error, abm.x, ref.x, _tolerance(abm, ref)])
		assert_true(absf(abm.x - ref.x) > _tolerance(abm, ref), "erro de calibração de 5%% detectado (c̄ × %s)" % error)


## Revisão A10: multiplicar as taxas por f e dividir o horizonte por f só muda a escala do
## tempo. Com Δt fixo, um viés de discretização do ABM cresceria com f.
func test_abm_has_no_time_step_bias_at_high_rates() -> void:
	for case in [["sir", 3.0], ["sir", 5.0], ["seir", 3.0]]:
		var f: float = case[1]
		var rules := _rules(case[0], {"beta": 0.3 * f, "gamma": 0.1 * f, "sigma": 0.2 * f, "mu": 0.002 * f, "k_I": 3})
		var result := _ensemble(rules, 91, 500, 2000, 1.0, T_MAX / f)
		var abm := _stats(result["peaks"])
		var ref := _stats(result["reference"]["peaks"])
		print("    %s, taxas × %d: ABM %.1f ± %.1f; referência %.1f ± %.1f (%+.2f%%)" % [case[0], int(f), abm.x, abm.y,
			ref.x, ref.y, 100.0 * (abm.x / ref.x - 1.0)])
		assert_near(abm.x, ref.x, _tolerance(abm, ref), "%s com taxas × %d" % [case[0], int(f)])


## A mesma reescala na referência, que é exata: o resultado não pode mudar.
func test_reference_does_not_depend_on_rates() -> void:
	var peaks: Array[Vector2] = []
	for f in [1.0, 5.0]:
		var rules := _rules("sir", {"beta": 0.3 * f, "gamma": 0.1 * f, "k_I": 3})
		peaks.append(_stats(_ensemble(rules, 12, 0, 3000, 1.0, T_MAX / f)["reference"]["peaks"]))
	print("    referência com taxas × 1: %.1f ± %.1f; × 5: %.1f ± %.1f" % [peaks[0].x, peaks[0].y, peaks[1].x, peaks[1].y])
	# Com taxas × 5, a grade de 0,1 dia perde um pouco mais do máximo entre dois pontos.
	assert_near(peaks[1].x, peaks[0].x, 0.003 * peaks[0].x + 3.0 * sqrt(peaks[0].y ** 2 + peaks[1].y ** 2), "picos iguais")


func test_reference_is_reproducible_and_optional() -> void:
	var a := _ensemble(_rules("sir"), 3, 2, 40)
	var b := _ensemble(_rules("sir"), 3, 2, 40)
	assert_eq(a["reference"]["peaks"], b["reference"]["peaks"], "mesma seed, mesma referência")
	assert_true(not _ensemble(_rules("sir"), 3, 2, 0).has("reference"), "desligada por padrão")
