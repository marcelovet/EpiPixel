extends SceneTree
## Harness da revisão da 1ª entrega da Fase 4: Vila rural, acaso contra espaço, e cadeias.
## CASO=edo|abm|cadeias|sis|guia; no abm: VAR=padrao|fauna0|ponte0|bovino1, MISTURA=0|1, SEED, REPS.
## Espécies: 0 pessoas, 1 bovinos, 2 cães, 3 fauna.


func _scene(variant: String) -> Node:  # corrotina: usar com await
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	scene._abm_panel.config.replicas = 0
	for i in scene.population_count():
		if scene.population_id(i) == "vila_rural":
			scene.select_population(i)
	match variant:
		"fauna0":
			scene.set_waifw(3, 3, 0.0)
		"ponte0":
			scene.set_waifw(1, 3, 0.0)
			scene.set_waifw(2, 3, 0.0)
		"bovino1":
			scene.set_species_param(3, "I0", 0)
			scene.set_species_param(1, "I0", 1)
	scene.recompute()
	return scene


func _initialize() -> void:
	var variant := OS.get_environment("VAR")
	match OS.get_environment("CASO"):
		"edo":
			for v: String in ["padrao", "fauna0", "ponte0", "bovino1"]:
				var scene: Node = await _scene(v)
				var last := []
				for g in 4:
					var s: float = scene.recorder.totals[g * 3][-1]
					last.append(snappedf(scene.population.species_params[g]["N"] - s, 0.1))
				print(v, " casos na EDO (com os iniciais): ", last)
				print("  beta_eq: ", Array(scene.model.population.waifw).map(func(x: float) -> float: return snappedf(x, 0.000001)))
				print("  c_bar: ", Array(scene.abm.c_bar).map(func(x: float) -> float: return snappedf(x, 0.001)))
				print("  R0: ", scene.indicator_text("IND_R0_NGM"), " | ", scene.indicator_text("IND_R0_SPECIES"))
				root.remove_child(scene)
				scene.free()
		"abm":
			var scene: Node = await _scene(variant)
			var config: AbmConfig = scene._abm_panel.config.copy()
			var c_bar: PackedFloat64Array = scene.abm.c_bar
			var rules := AbmRules.new(scene.model)
			if OS.get_environment("MISTURA") == "1":
				config = AbmConfig.new()
				for g in 4:
					var p := AbmProfile.new()
					p.movement = AbmConfig.Movement.WELL_MIXED
					config.profiles.append(p)
				c_bar = AbmCalibration.measure(rules, config, 0.1, 1)
			for r in int(OS.get_environment("REPS")):
				var sim := AbmSim.new(rules, config, 0.1, 200.0, int(OS.get_environment("SEED")) + r, c_bar)
				sim.idle_skip = true
				sim.run()
				var cases := [0, 0, 0, 0]
				for id in sim.index_ids:
					cases[sim.species[id]] += 1
				var intro := {}
				var n_intro := 0
				var human_from := [0, 0, 0, 0]
				for e in sim.ev_t.size():
					cases[sim.ev_species[e]] += 1
					if sim.ev_species[e] == 0:
						human_from[maxi(0, sim.ev_source_species[e])] += 1
					if sim.ev_species[e] == 1 and sim.ev_source_species[e] == 3:
						n_intro += 1
						intro[sim.ev_infector[e]] = true
				print("R ", cases[0], " ", cases[1], " ", cases[2], " ", cases[3], " ", n_intro, " ", intro.size(), " ", human_from[0], " ", human_from[1], " ", human_from[2], " ", human_from[3])
		"guia":
			for pop: String in ["", "vila_rural"]:
				var scene: Node = await _scene("padrao")
				if pop == "":
					scene.select_population(0)
					scene.recompute()
				var sim: AbmSim = scene.abm.sim
				sim.run()
				if pop == "":
					print("roteiro 40: cadeias ", Array(sim.index_ids).map(func(id: int) -> int: return CaseHistory.of(sim, id).descendants.size()), "; total ", sim.ev_t.size())
				else:
					var from := [0, 0, 0, 0]
					for e in sim.ev_t.size():
						if sim.ev_species[e] == 0:
							from[sim.ev_source_species[e]] += 1
					print("roteiro 41: casos humanos por fonte [pessoas, bovinos, cães, fauna] = ", from)
				root.remove_child(scene)
				scene.free()
		"cadeias", "sis":
			var sis := OS.get_environment("CASO") == "sis"
			var def := ModelLoader.load_model("res://models/%s.json" % ("sis" if sis else "sir"))
			var rules := AbmRules.new(CompiledModel.new(def, def.param_defaults(), false))
			var c := AbmConfig.new()
			var c_bar := AbmCalibration.measure(rules, c, 0.1, 1)
			for r in int(OS.get_environment("REPS")):
				var sim := AbmSim.new(rules, c, 0.1, 100.0 if sis else 200.0, int(OS.get_environment("SEED")) + r, c_bar)
				sim.run()
				if sis:
					var worse := 0
					var infectors := {}
					for id in sim.ev_infector:
						infectors[id] = true
					var example := ""
					for id: int in infectors:
						var h := CaseHistory.of(sim, id)
						if h.infected.size() > h.descendants.size():
							worse += 1
							example = "nº %d infectou %d; cadeia de %d" % [id, h.infected.size(), h.descendants.size()]
					var people := 0
					for id in sim.index_ids:
						people += CaseHistory.of(sim, id).descendants.size()
					print("SIS: soma das cadeias dos casos iniciais, pela ficha: %d; infecções na rodada: %d" % [people, sim.ev_t.size()])
					print("SIS: %d eventos; %d de %d transmissores com mais infecções diretas que casos na cadeia; ex.: %s" % [sim.ev_t.size(), worse, infectors.size(), example])
				else:
					var sizes := []
					for id in sim.index_ids:
						sizes.append(CaseHistory.of(sim, id).descendants.size())
					sizes.sort()
					print("C ", " ".join(sizes.map(func(x: int) -> String: return str(x))), " total ", sim.ev_t.size())
	quit()
