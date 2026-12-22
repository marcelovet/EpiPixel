extends SceneTree
## ABM em mistura homogênea × referência exata (Gillespie), SIR padrão, c̄ exato: altura e
## tempo do pico e pico da curva média em lotes de 100 (05-parecer-desenvolvimento.md, §2).
## Uso: GODOT --headless --path . -s res://docs/revisao/harness_comparacao.gd   (~6 min)
func _st(v: PackedFloat64Array) -> String:
	var ci := IndicatorsPanel._mean_ci(v)
	return "%.2f ± %.2f" % [ci.x, (ci.z - ci.x) / 1.96]
func _sd(v: PackedFloat64Array) -> float:
	var ci := IndicatorsPanel._mean_ci(v)
	return (ci.z - ci.x) / 1.96 * sqrt(v.size())
func _batches(curves: Array, label: String) -> void:
	var peaks := PackedFloat64Array()
	var top := PackedFloat64Array()
	var when := PackedFloat64Array()
	for b in curves.size() / 100:
		var sum := PackedFloat64Array()
		sum.resize(601)
		for i in 100:
			var c: PackedFloat64Array = curves[b * 100 + i]
			var best := 0
			for k in 601:
				var v: float = c[mini(k, c.size() - 1)]
				sum[k] += v
				if v > c[mini(best, c.size() - 1)]: best = k
			top.append(c[mini(best, c.size() - 1)])
			when.append(best * 0.1)
		var m := 0.0
		for v in sum: m = maxf(m, v / 100.0)
		peaks.append(m)
	peaks.sort()
	print("%s: picos %s | tempo do pico %s (DP %.2f) | curva média por lote %s (DP %.1f, mín %.1f)" % [label, _st(top), _st(when), _sd(when), _st(peaks), _sd(peaks), peaks[0]])
func _initialize() -> void:
	var def := ModelLoader.load_model("res://models/sir.json")
	var rules := AbmRules.new(CompiledModel.new(def, def.param_defaults(), false))
	var ref := []
	var g := MeanFieldReference.new(rules, 0.1, 60.0)
	for i in 6000: ref.append(g.run_batch(50000 + i, 1)["curve"])
	_batches(ref, "exato (6000)")
	var c := AbmConfig.new()
	c.movement = AbmConfig.Movement.WELL_MIXED
	c.seed = 2026
	var e := Ensemble.new(rules, c, 0.1, 60.0, PackedFloat64Array([20.213]), 1800)
	e.start()
	e.wait()
	var abm := []
	for r in e._runs: abm.append(r["infectious"])
	_batches(abm, "ABM (1800, c̄ exato)")
	quit()
