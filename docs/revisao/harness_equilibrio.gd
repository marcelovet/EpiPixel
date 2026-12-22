extends SceneTree
## Harness da revisão: o equilíbrio numérico exibido é de fato um equilíbrio?
## Uso: GODOT --headless --path . -s res://docs/revisao/harness_equilibrio.gd

func _initialize() -> void:
	for mu in [1.0 / 730.0, 1.0 / 1825.0, 1.0 / 3650.0, 1.0 / 7300.0]:
		for t_max in [200.0, 1000.0, 3000.0]:
			var def := ModelLoader.load_model("res://models/seir.json")
			var p := def.param_defaults()
			p.merge({"mu": mu, "k_E": 3, "k_I": 3}, true)
			var m := CompiledModel.new(def, p, false)
			var rec := OdeRK4.integrate(m, t_max, 0.1)
			var s := Summary.compute(m, rec)
			var eq: Dictionary = s["endemic"]
			var x := Equilibrium.find(m, rec.states[rec.t.size() - 1])
			var d := m.derivatives(x)
			var res := 0.0
			for i in m.accumulator_index:
				res = maxf(res, absf(d[i]))
			var r0: float = s["r0_ngm"]
			print("μ=1/%d t_max=%d: exibido=%s | S*=N/R0=%.4f | resíduo máx |dx/dt| no ponto=%s" % [
				int(round(1.0 / mu)), int(t_max), str(eq), 1000.0 / r0, str(res)])
	quit()
