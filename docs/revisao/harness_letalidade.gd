extends SceneTree
## Harness da revisão do SIRD. Uso:
## CASO=indicadores|especies|espaco|r0|zip [N=réplicas] [SEED=deslocamento] [PARTE=configuração] godot --headless --path . -s docs/revisao/harness_letalidade.gd

const LETHAL := {"beta": 0.6, "gamma": 0.05, "alpha": 0.15, "I0": 20}


func _model(over := {}, density := false, pop: Population = null, id := "sird") -> CompiledModel:
	var def := ModelLoader.load_model("res://models/%s.json" % id)
	var p := def.param_defaults()
	p.merge(over, true)
	return CompiledModel.new(def, p, density, pop)


func _stat(x: Array) -> String:
	var m := 0.0
	for v in x:
		m += float(v) / x.size()
	var s := 0.0
	for v in x:
		s += (v - m) ** 2
	return "%.2f ± %.2f" % [m, sqrt(s / (x.size() - 1.0) / x.size())]


func _initialize() -> void:
	var reps := int(OS.get_environment("N")) if OS.has_environment("N") else 60
	var base := int(OS.get_environment("SEED"))
	var part := OS.get_environment("PARTE")
	match OS.get_environment("CASO"):
		"indicadores":
			for over: Dictionary in [{}, {"mu": 1.0 / 3650}, {"mu": 0.01}, {"k_I": 3}, {"alpha": 0.0}, {"alpha": 0.0, "k_I": 3}, LETHAL]:
				var m := _model(over)
				var rec := OdeRK4.integrate(m, 3000.0, 0.1)
				var s := Summary.compute(m, rec)
				print(over, " R0 %.4f let %s mortes %s ext %s final %s endemia %s [%s] HIT %.3f; fim %s" % [s["r0_ngm"], s["fatality"], s["deaths"],
					s["extinction_prob"], s["final_size_theory"], s["endemic"], s["endemic_source"], s["hit"], rec.totals.map(func(t): return snappedf(t[-1], 0.01))])
			for a: float in [0.02, 0.05, 0.1, 0.15, 0.3]:
				var m := _model({"alpha": a})
				print("roteiro 48 alpha %.2f: mortes %.2f" % [a, OdeRK4.integrate(m, 200.0, 0.1).totals[3][-1]])
		"especies":
			for density: bool in [false, true]:
				if part != "" and part.begins_with("densidade") != density:
					continue
				var pop := Population.load_file("res://data/populacoes/caes_humanos.json")
				pop.species_params[0].merge({"gamma": 0.005, "alpha": 0.195}, true)
				if density:
					for g in 2:
						for h in 2:
							pop.set_beta(g, h, pop.beta(g, h) / [400.0, 600.0][h])
				var m := _model({}, density, pop)
				var rec := OdeRK4.integrate(m, 200.0, 0.1)
				print("densidade ", density, " R0 ", R0Ngm.r0(m), " EDO final ", rec.totals.map(func(t): return snappedf(t[-1], 0.1)))
				var sus := [[], []]
				for map: int in 2:
					sus = [[], []]
					for r in reps:
						var c := AbmConfig.new()
						for g in 2:
							var p := AbmProfile.new()
							if map == 0:
								p.movement = AbmConfig.Movement.WELL_MIXED
							elif g == 0:
								p.movement = AbmConfig.Movement.LEVY
								p.speed = 8.0
								p.levy_alpha = 1.6
							else:
								p.movement = AbmConfig.Movement.RANDOM_WALK
								p.speed = 4.0
							c.profiles.append(p)
						c.seed = 500 + base + r
						var rules := AbmRules.new(m)
						var sim := AbmSim.new(rules, c, 0.1, 200.0, c.seed, AbmCalibration.measure(rules, c, 0.1, 1))
						sim.run()
						for g in 2:
							sus[g].append(sim.counts[g * 4])
					print("  ", ["mistura homogênea", "movimento dos JSON"][map], ": suscetíveis cães ", _stat(sus[0]), "; humanos ", _stat(sus[1]), "" if part == "" else " bruto cães=%s humanos=%s" % sus)
		"espaco":
			for kind: String in ["mistura", "passeio", "passeio lento", "vila"]:
				if part != "" and part != kind:
					continue
				for thin: bool in [true, false]:
					var sus := []
					var dead := []
					var peaks := []
					for r in reps:
						var c := AbmConfig.new()
						match kind:
							"mistura":
								c.movement = AbmConfig.Movement.WELL_MIXED
							"passeio lento":
								c.speed = 1.0
							"vila":
								c.set_map(WorldMap.load_file("res://data/mapas/vila.json"))
								c.movement = AbmConfig.Movement.ROUTINE
						c.seed = 700 + base + r
						var m := _model(LETHAL)
						var rules := AbmRules.new(m)
						var cb := AbmCalibration.measure(rules, c, 0.1, 1)
						var sim := AbmSim.new(rules, c, 0.1, 150.0, c.seed, cb)
						if not thin:
							rules.model.density = true # só desliga a correção pelos vivos: o resto já foi compilado
						sim.run()
						sus.append(sim.counts[0])
						dead.append(sim.counts[3])
						var top := 0.0
						for v in sim.recorder.totals[1]:
							top = maxf(top, v)
						peaks.append(top)
					print("%s, correção %s: S %s; mortos %s; pico %s" % [kind, thin, _stat(sus), _stat(dead), _stat(peaks)], "" if base == 0 and part == "" else " bruto S=%s D=%s" % [sus, dead])
		"r0":
			for over: Dictionary in [{}, LETHAL]:
				var m := _model(over)
				var rec := OdeRK4.integrate(m, 200.0, 0.1)
				var r0 := []
				for r in reps:
					var c := AbmConfig.new()
					c.movement = AbmConfig.Movement.WELL_MIXED
					c.seed = 900 + base + r
					var rules := AbmRules.new(m)
					var sim := AbmSim.new(rules, c, 0.1, 200.0, c.seed, AbmCalibration.measure(rules, c, 0.1, 1))
					sim.run()
					r0.append(AbmMetrics.emergent_r0(sim))
				print(over, " R0 emergente ", _stat(r0), " esperado ", IndexCases.expected(m, rec), " bruto=", r0)
		"zip":
			var path := OS.get_environment("ARQ")
			var t := Time.get_ticks_msec()
			var s := ExperimentFile.read(path)
			print(path.get_file(), ": ", s.error if s != null and "error" in s else str(s), " em ", Time.get_ticks_msec() - t, " ms; pico ", OS.get_static_memory_peak_usage() / 1000000, " MB")
	quit()
