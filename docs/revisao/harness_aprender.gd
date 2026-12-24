extends SceneTree
## Harness da revisão da 2ª entrega da Fase 4: Comparador e tutoriais.
## CASO=par: FATOR, VALOR, REPS, SEED e POP (vazio ou vila_rural) -> EDO e uma linha "R" por réplica
##   (casos, pico e dia do pico em A; os mesmos em B).
## CASO=tela: o tutorial SIRV na tela do jogo, com p0 = 0, 0,5 e 0,8: o que o mapa mostra (SEED opcional).
## CASO=mapa: cada cenário dos tutoriais no ABM, seed do jogo e REPS outras seeds.


func _initialize() -> void:
	if OS.get_environment("CASO") == "mapa":
		_maps()
	elif OS.get_environment("CASO") == "tela":
		await _screen()
	else:
		await _pair()
	quit()


func _pair() -> void:
	var d := {"model": "sir"}
	if OS.get_environment("POP") != "":
		d["population"] = OS.get_environment("POP")
	var s := Scenario.from_dict(d)
	s.config.replicas = int(OS.get_environment("REPS"))
	if OS.get_environment("SEED") != "":
		s.config.seed = int(OS.get_environment("SEED"))
	var c := Comparator.new()
	root.add_child(c)
	await process_frame
	c.set_base(s)
	c.select_factor(OS.get_environment("FATOR"))
	c.set_value("" if c.factor.id == "map" else float(OS.get_environment("VALOR")))
	c.apply_now()
	for controller in c.controllers:
		controller.finish_ensemble_now()
	c._refresh()
	print("EDO A ", c.ode_outcome(0), " B ", c.ode_outcome(1))
	print("TELA ", c._cells.map(func(l: Label) -> String: return l.text))
	var a := c.controllers[0].ensemble_result
	var b := c.controllers[1].ensemble_result
	for i in a["cases"].size():
		print("R ", a["cases"][i], " ", a["peaks"][i], " ", a["peak_times"][i], " ", b["cases"][i], " ", b["peaks"][i], " ", b["peak_times"][i])
	root.remove_child(c)
	c.free()


func _maps() -> void:
	var cases := [["sir", {}, 60.0], ["sir", {"gamma": 0.2}, 60.0], ["sis", {}, 100.0], ["sirs", {"omega": 0.01}, 200.0],
		["sirs", {"omega": 0.05}, 150.0], ["seir", {}, 100.0], ["seir", {"sigma": 0.1}, 150.0],
		["sirv_aon", {"nu": 0.0, "p0": 0.5}, 100.0], ["sirv_aon", {"nu": 0.0, "p0": 0.8}, 60.0]]
	for k in cases.size():
		var s := Scenario.new(cases[k][0])
		s.values.merge(cases[k][1], true)
		var model := CompiledModel.new(s.definition, s.model_values(), false)
		var rules := AbmRules.new(model)
		var c_bar := AbmCalibration.measure(rules, s.config, 0.1, s.config.seed)
		var gone := 0
		var text := ""
		var reps := int(OS.get_environment("REPS"))
		for r in reps + 1:
			var seed_value: int = s.config.seed if r == 0 else 5000 + r
			var sim := AbmSim.new(rules, s.config, 0.1, cases[k][2], seed_value, c_bar)
			sim.idle_skip = true
			sim.run()
			var series := AbmMetrics.infectious_series(rules, sim.recorder)
			var p := AbmMetrics.peak(series, sim.recorder.t)
			if r == 0:
				text = "pico %d no dia %.1f, I final %d, casos %d" % [p.y, p.x, series[-1], sim.ev_t.size()]
			elif series[-1] == 0.0:
				gone += 1
		print(cases[k], " seed do jogo: ", text, "; sem infecciosos no fim: ", gone, "/", reps)


func _screen() -> void:
	Progress.path = "user://progresso_revisao.json"
	var game: Game = load("res://scenes/game.tscn").instantiate()
	root.add_child(game)
	await process_frame
	for index in game.tutorials.size():
		if game.tutorials[index].id == "sirv":
			game.open_tutorial(index)
	await process_frame
	for p0: float in [0.0, 0.5, 0.8]:
		if OS.get_environment("SEED") != "":
			game.guided._abm_panel.config.seed = int(OS.get_environment("SEED"))
		game.guided.values["p0"] = p0
		game.guided.recompute()
		await process_frame
		var sim: AbmSim = game.guided.abm.sim
		var line := ""
		for day in [10, 20, 40, 60, 100]:
			while sim.t < day - 0.05 and not sim.done():
				sim.substep()
			line += " dia %d: %d casos, %d infecciosos;" % [day, sim.ev_t.size(), AbmMetrics.infectious_series(sim.rules, sim.recorder)[-1]]
		print("p0 = ", p0, " seed ", game.guided.scenario().config.seed, line)
	root.remove_child(game)
	game.free()
