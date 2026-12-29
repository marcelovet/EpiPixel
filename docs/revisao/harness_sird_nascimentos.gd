extends SceneTree
## SIRD com nascimentos e mortes naturais: agentes em mistura homogênea contra a EDO.
## [N=réplicas] [SEED=deslocamento] godot --headless --path . -s docs/revisao/harness_sird_nascimentos.gd

func _initialize() -> void:
	var def := ModelLoader.load_model("res://models/sird.json")
	var p := def.param_defaults()
	p.merge({"mu": 0.01, "I0": 50}, true)
	var m := CompiledModel.new(def, p)
	var ode := OdeRK4.integrate(m, 200.0, 0.1)
	var rules := AbmRules.new(m)
	var c := AbmConfig.new()
	c.movement = AbmConfig.Movement.WELL_MIXED
	var contacts := AbmCalibration.measure(rules, c, 0.1, 1)
	print("EDO ", ode.totals.map(func(t: PackedFloat64Array) -> float: return snappedf(t[-1], 0.01)), " casos ", snappedf(ode.cumulative[-1], 0.1))
	for r in int(OS.get_environment("N")):
		var sim := AbmSim.new(rules, c, 0.1, 200.0, 4000 + int(OS.get_environment("SEED")) + r, contacts)
		sim.run()
		print("R ", sim.counts[0], " ", sim.counts[1], " ", sim.counts[2], " ", sim.counts[3], " ", sim.ev_t.size())
	quit()
