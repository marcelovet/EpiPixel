extends SceneTree
## Harness da revisão: roda o núcleo EDO/métricas nos cenários do oráculo (oraculo.py).
## Uso: GODOT --headless --path . -s res://docs/revisao/harness_ode.gd


func _initialize() -> void:
	_run()
	quit()


func _m(id: String, over: Dictionary = {}, density := false) -> CompiledModel:
	var def := ModelLoader.load_model("res://models/%s.json" % id)
	var p := def.param_defaults()
	p.merge(over, true)
	return CompiledModel.new(def, p, density)


func _idx(m: CompiledModel, cid: String) -> int:
	return m.definition.compartment_index(cid)


func _report(label: String, id: String, over: Dictionary, t_max: float, extra: Array = [], density := false) -> void:
	var m := _m(id, over, density)
	var rec := OdeRK4.integrate(m, t_max, 0.1)
	var s := Summary.compute(m, rec)
	var last := rec.t.size() - 1
	var line := "%s: R0_ngm=%.6f R0_an=%s Rv=%.6f pico=%.4f t_pico=%.2f final_obs=%.6f final_teo=%s hit=%s pc=%s ext=%s m=%d" % [
		label, s["r0_ngm"], str(s["r0_analytic"]), s["rv"], s["peak_value"], s["peak_t"],
		s["final_size_obs"], str(s["final_size_theory"]), str(s["hit"]), str(s["critical_coverage"]),
		str(s["extinction_prob"]), s["offspring_m"]]
	for cid in extra:
		line += " %s(%.4f)=%.4f" % [cid, rec.t[last], rec.totals[_idx(m, cid)][last]]
	if not (s["endemic"] as Dictionary).is_empty():
		line += " endemic[%s]=%s" % [s["endemic_source"], str(s["endemic"])]
	print(line)


func _run() -> void:
	print("== SIR")
	_report("sir", "sir", {}, 200.0, ["S", "I", "R"])
	_report("sir dens (β=0.3/1000)", "sir", {"beta": 0.0003}, 200.0, ["R"], true)
	_report("sir kI=3", "sir", {"k_I": 3}, 200.0, ["R"])
	print("== SIS")
	var m := _m("sis")
	var rec := OdeRK4.integrate(m, 200.0, 0.1)
	for t in [10.0, 50.0, 200.0]:
		var i := rec.index_at(t)
		print("sis I(%.4f)=%.6f" % [rec.t[i], rec.totals[1][i]])
	_report("sis", "sis", {}, 200.0)
	print("== SIRS")
	_report("sirs", "sirs", {}, 200.0, ["S", "I", "R"])
	_report("sirs t=5000", "sirs", {"t_max": 5000}, 5000.0, ["S", "I", "R"])
	print("== SEIR")
	for k in [[1, 1], [3, 1], [1, 3], [3, 3]]:
		_report("seir kE=%d kI=%d" % k, "seir", {"k_E": k[0], "k_I": k[1]}, 400.0, ["R"])
	for mu in [1.0 / 730.0, 1.0 / 3650.0]:
		_report("seir μ=%.6f k=1" % mu, "seir", {"mu": mu}, 3000.0, ["S", "E", "I"])
		_report("seir μ=%.6f k=3/3" % mu, "seir", {"mu": mu, "k_E": 3, "k_I": 3}, 3000.0, ["S", "E", "I"])
	print("== SIRV")
	for p0 in [0.0, 0.5]:
		for id in ["sirv_aon", "sirv_leaky"]:
			_report("%s p0=%.4f" % [id, p0], id, {"p0": p0}, 200.0, ["R", "V"])
	for id in ["sirv_aon", "sirv_leaky"]:
		_report("%s ν=0 p0=0.5" % id, id, {"p0": 0.5, "nu": 0.0}, 2000.0, ["R", "V"])
		_report("%s ε=1 p0=0.3" % id, id, {"p0": 0.3, "epsilon": 1.0}, 200.0, ["R", "V"])
	_report("sirv_aon ν=0 p0=0 (≡SIR)", "sirv_aon", {"p0": 0.0, "nu": 0.0}, 200.0, ["R"])
	print("== Extinção com período Erlang (R0=3)")
	for k in [1, 2, 3, 10]:
		_report("sir R0=3 kI=%d I0=1" % k, "sir", {"k_I": k, "I0": 1}, 50.0)
