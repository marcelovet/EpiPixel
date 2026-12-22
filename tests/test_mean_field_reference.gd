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
func _ensemble(rules: AbmRules, seed: int, replicas: int, reference_runs: int, contact_error: float = 1.0) -> Dictionary:
	var c := _mixed(seed)
	var c_bar := AbmCalibration.measure(rules, c, 0.1, seed)
	for i in c_bar.size():
		c_bar[i] *= contact_error
	var e := Ensemble.new(rules, c, 0.1, T_MAX, c_bar, replicas)
	e.reference_runs = reference_runs
	e.start()
	e.wait()
	return e.result


## Média (x) e erro-padrão (y).
func _stats(values: PackedFloat64Array) -> Vector2:
	var ci := IndicatorsPanel._mean_ci(values)
	return Vector2(ci.x, (ci.z - ci.x) / 1.96)


func test_binomial_sampler_moments() -> void:
	var rng := Rng.new(5)
	for c in [[1, 0.3], [40, 0.02], [40, 0.97], [900, 0.01], [900, 0.4]]:
		var n: int = c[0]
		var p: float = c[1]
		var draws := 40000
		var total := 0.0
		var squares := 0.0
		for i in draws:
			var v := MeanFieldReference.binomial(rng, n, p)
			if v < 0 or v > n:
				assert_true(false, "Bin(%d, %s) deu %d" % [n, p, v])
			total += v
			squares += v * v
		var mean := total / draws
		var variance := squares / draws - mean * mean
		var expected := n * p * (1.0 - p)
		assert_near(mean, n * p, 5.0 * sqrt(expected / draws), "média Bin(%d, %s)" % [n, p])
		assert_rel(variance, expected, 0.05, "variância Bin(%d, %s)" % [n, p])
	assert_eq(MeanFieldReference.binomial(rng, 10, 0.0), 0)
	assert_eq(MeanFieldReference.binomial(rng, 10, 1.0), 10)


## Contra o Gillespie do oráculo da revisão (docs/revisao/01-derivacao.md §7.3, N = 1000,
## I₀ = 5, 4000 réplicas): curva média 280,9; média de todos os picos 311,3.
func test_reference_matches_independent_gillespie() -> void:
	var ref: Dictionary = _ensemble(_rules("sir"), 11, 0, 2000)["reference"]
	var peaks := _stats(ref["peaks"])
	print("    referência: curva média %.1f (Gillespie 280,9); picos %.1f ± %.1f (Gillespie 311,3)" % [
		ref["curve_peak"].y, peaks.x, peaks.y])
	assert_rel(ref["curve_peak"].y, 280.9, 0.015, "pico da curva média")
	assert_near(peaks.x, 311.3, 3.0 * sqrt(peaks.y * peaks.y + 0.4 * 0.4), "média dos picos")


## Viés conhecido do ABM no pico (EQUACOES.md §6.5, item 5): −1,4% com Δt = 0,1.
const KNOWN_BIAS := 0.015
## Horizonte: além dos picos (≤ ~50 dias em média), sem a cauda da epidemia.
const T_MAX := 100.0


## Diferença tolerada entre as médias dos picos: viés conhecido + 2 EP.
func _tolerance(abm: Vector2, ref: Vector2) -> float:
	return KNOWN_BIAS * ref.x + 2.0 * sqrt(abm.y * abm.y + ref.y * ref.y)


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


func test_reference_is_reproducible_and_optional() -> void:
	var a := _ensemble(_rules("sir"), 3, 2, 40)
	var b := _ensemble(_rules("sir"), 3, 2, 40)
	assert_eq(a["reference"]["peaks"], b["reference"]["peaks"], "mesma seed, mesma referência")
	assert_true(not _ensemble(_rules("sir"), 3, 2, 0).has("reference"), "desligada por padrão")
