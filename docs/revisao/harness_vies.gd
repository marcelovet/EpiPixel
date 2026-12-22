extends SceneTree
## Harness da réplica: o viés do ABM no pico vem do passo de tempo?
## Multiplicar todas as taxas por f e dividir o horizonte por f não muda o modelo em tempo
## contínuo (só a escala do tempo): a distribuição dos picos é a mesma. Com Δt fixo, um
## viés de discretização cresce com f. A referência binomial ajusta o subpasso às taxas.
## Uso: REPS=300 GODOT --headless --path . -s res://docs/revisao/harness_vies.gd

func _initialize() -> void:
	var reps := int(OS.get_environment("REPS")) if OS.get_environment("REPS") != "" else 300
	for f in [0.5, 1.0, 3.0]:
		_run("seir", {"beta": 0.3 * f, "sigma": 0.2 * f, "gamma": 0.1 * f, "mu": 0.002 * f, "k_I": 3}, 100.0 / f, f, reps)
	for f in [1.0, 3.0]:
		_run("sir", {"beta": 0.3 * f, "gamma": 0.1 * f}, 100.0 / f, f, reps)
	quit()


func _stats(v: PackedFloat64Array) -> Vector2:
	var s := 0.0
	for x in v:
		s += x
	var m := s / v.size()
	var q := 0.0
	for x in v:
		q += (x - m) * (x - m)
	return Vector2(m, sqrt(q / (v.size() - 1) / v.size()))


func _run(id: String, over: Dictionary, t_max: float, f: float, reps: int) -> void:
	var def := ModelLoader.load_model("res://models/%s.json" % id)
	var p := def.param_defaults()
	p.merge(over, true)
	var rules := AbmRules.new(CompiledModel.new(def, p, false))
	var c := AbmConfig.new()
	c.movement = AbmConfig.Movement.WELL_MIXED
	c.seed = 4242
	var c_bar := AbmCalibration.measure(rules, c, 0.1, c.seed)
	var e := Ensemble.new(rules, c, 0.1, t_max, c_bar, reps)
	e.reference_runs = 1000
	e.start()
	e.wait()
	var abm := _stats(e.result["peaks"])
	var ref := _stats(e.result["reference"]["peaks"])
	var d := abm.x / ref.x - 1.0
	var se := sqrt(pow(abm.y / ref.x, 2) + pow(abm.x * ref.y / (ref.x * ref.x), 2))
	print("%s taxas×%.1f (t_max %.1f): ABM %.1f ± %.1f | referência %.1f ± %.1f | diferença %+.2f%% ± %.2f%%" % [
		id, f, t_max, abm.x, abm.y, ref.x, ref.y, 100.0 * d, 100.0 * se])
