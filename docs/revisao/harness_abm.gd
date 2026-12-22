extends SceneTree
## Harness da revisão: ABM em mistura homogênea × referência estocástica (Gillespie do oráculo)
## e extinção precoce no SIRV. Uso: GODOT --headless --path . -s res://docs/revisao/harness_abm.gd

func _initialize() -> void:
	var reps := int(OS.get_environment("REPS")) if OS.get_environment("REPS") != "" else 400
	_sir(reps)
	_sirv_extinction(reps)
	quit()


func _model(id: String, over: Dictionary) -> CompiledModel:
	var def := ModelLoader.load_model("res://models/%s.json" % id)
	var p := def.param_defaults()
	p.merge(over, true)
	return CompiledModel.new(def, p, false)


func _cfg(seed: int) -> AbmConfig:
	var c := AbmConfig.new()
	c.movement = AbmConfig.Movement.WELL_MIXED
	c.seed = seed
	return c


func _mean(v: Array) -> float:
	var s := 0.0
	for x in v:
		s += x
	return s / maxf(1.0, v.size())


func _sd(v: Array) -> float:
	var m := _mean(v)
	var s := 0.0
	for x in v:
		s += (x - m) * (x - m)
	return sqrt(s / maxf(1.0, v.size() - 1))


func _sir(reps: int) -> void:
	for i0 in [1, 5]:
		var model := _model("sir", {"I0": i0})
		var rules := AbmRules.new(model)
		var c := _cfg(4242 + i0)
		var c_bar := AbmCalibration.measure(rules, c, 0.1, c.seed)
		var e := Ensemble.new(rules, c, 0.1, 200.0, c_bar, reps)
		e.start()
		e.wait()
		var r_idx := model.definition.compartment_index("R")
		var peaks_major: Array = []
		var times_major: Array = []
		var sizes_major: Array = []
		var minor := 0
		for k in reps:
			var run: Dictionary = e._runs[k]
			var tot: Array = run["totals"]
			var size: float = tot[r_idx][tot[r_idx].size() - 1] + tot[1][tot[1].size() - 1] - i0
			if size < 50.0:
				minor += 1
				continue
			sizes_major.append(size)
			peaks_major.append(e.result["peaks"][k])
			times_major.append(e.result["peak_times"][k])
		var curve := AbmMetrics.peak(e.result["inf_mean"], e.result["t"])
		print("SIR I0=%d c̄=%.3f reps=%d: extinção(tam<50)=%.4f early_extinct=%.4f | pico curva média=%.2f em %.1f | média picos (grandes)=%.2f (DP %.2f) em t=%.2f | novas infecções (grandes)=%.2f (DP %.2f)" % [
			i0, c_bar[0], reps, float(minor) / reps, float(e.result["early_extinct"]) / reps, curve.y, curve.x,
			_mean(peaks_major), _sd(peaks_major), _mean(times_major), _mean(sizes_major), _sd(sizes_major)])


func _sirv_extinction(reps: int) -> void:
	for id in ["sirv_leaky", "sirv_aon"]:
		var model := _model(id, {"p0": 0.5, "I0": 5, "nu": 0.0})
		var rec := OdeRK4.integrate(model, 200.0, 0.1)
		var s := Summary.compute(model, rec)
		var rules := AbmRules.new(model)
		var c := _cfg(777)
		var c_bar := AbmCalibration.measure(rules, c, 0.1, c.seed)
		var e := Ensemble.new(rules, c, 0.1, 400.0, c_bar, reps)
		e.stop_fraction = Ensemble.EARLY_FRACTION
		e.start()
		e.wait()
		var obs := float(e.result["early_extinct"]) / reps
		var rv: float = s["rv"]
		print("%s p0=0.5 ν=0 I0=5: Rv=%.4f | extinção observada no ABM=%.4f (EP %.4f) | exibida pelo jogo=%.6f | (1/Rv)^5=%.4f" % [
			id, rv, obs, sqrt(obs * (1.0 - obs) / reps), s["extinction_prob"], pow(1.0 / rv, 5)])
