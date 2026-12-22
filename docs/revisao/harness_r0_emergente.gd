extends SceneTree
## Tréplica: R₀ emergente em mistura homogênea com muitas réplicas e c̄ exato, contra IndexCases
## (valores esperados de 04-replica.md). Uso: GODOT --headless --path . -s res://docs/revisao/harness_r0_emergente.gd
func _run(path: String, t_max: float, reps: int, expected: float) -> void:
	var def := ModelLoader.load_model(path)
	var rules := AbmRules.new(CompiledModel.new(def, def.param_defaults(), false))
	var c := AbmConfig.new()
	c.movement = AbmConfig.Movement.WELL_MIXED
	c.seed = 777
	var e := Ensemble.new(rules, c, 0.1, t_max, PackedFloat64Array([20.213]), reps)
	e.start()
	e.wait()
	var v: Array = e.result["r0_emergent"]
	var s := 0.0
	var s2 := 0.0
	for x in v:
		s += x
		s2 += x * x
	var m := s / v.size()
	var sd := sqrt((s2 / v.size() - m * m) * v.size() / (v.size() - 1))
	print("%s: R0 emergente %.3f ± %.3f (n=%d réplicas) | esperado %.4f | z = %.2f" % [path, m, sd / sqrt(v.size()), v.size(), expected, (m - expected) / (sd / sqrt(v.size()))])
func _initialize() -> void:
	_run("res://models/sir.json", 100.0, 1500, 2.6487)
	_run("res://models/seir.json", 200.0, 1000, 2.8802)
	quit()
