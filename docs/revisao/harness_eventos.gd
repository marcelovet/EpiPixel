extends SceneTree
## Harness da revisão da resposta sobre comportamento e eventos.
## CASO=leaky|especies|roteiro38|roteiro39|granja godot --headless --path . -s docs/revisao/harness_eventos.gd

const K := Intervention.Kind


func _act(kind: Intervention.Kind, d := {}) -> Intervention:
	var a := Intervention.new(kind)
	for key: String in d:
		a.set(key, d[key])
	return a


func _model(id: String, over := {}, pop: Population = null) -> CompiledModel:
	var def := ModelLoader.load_model("res://models/%s.json" % id)
	var p := def.param_defaults()
	p.merge(over, true)
	return CompiledModel.new(def, p, false, pop)


func _stat(x: PackedFloat64Array) -> String:
	var m := 0.0
	for v in x:
		m += v / x.size()
	var s := 0.0
	for v in x:
		s += (v - m) ** 2
	return "%.1f ± %.1f" % [m, sqrt(s / (x.size() - 1.0) / x.size())]


func _abm(m: CompiledModel, acts: Array[Intervention], days: float, reps: int) -> Array:
	var cases := PackedFloat64Array()
	var by_species := [PackedFloat64Array(), PackedFloat64Array()]
	for r in reps:
		var c := AbmConfig.new()
		c.movement = AbmConfig.Movement.WELL_MIXED
		if m.species > 1:
			for g in m.species:
				var p := AbmProfile.new()
				p.movement = AbmConfig.Movement.WELL_MIXED
				c.profiles.append(p)
		c.seed = 900 + r
		c.actions = acts
		var rules := AbmRules.new(m)
		var cb := AbmCalibration.measure(rules, c, 0.1, 1)
		var sim := AbmSim.new(rules, c, 0.1, days, c.seed, cb)
		sim.run()
		cases.append(sim.ev_t.size())
		for g in 2:
			by_species[g].append(Array(sim.ev_species).count(g))
	return [cases, by_species]


func _initialize() -> void:
	match OS.get_environment("CASO"):
		"leaky":
			var acts: Array[Intervention] = [_act(K.TRAVELLERS, {"start": 0.0, "rate": 0.5})]
			for v: Array in [[0.0, 0.5], [0.9, 0.5], [1.0, 0.5], [1.0, 0.3]]:
				var m := _model("sirv_leaky", {"I0": 0, "nu": 0.0, "omega_v": 0.0, "p0": v[0], "epsilon": v[1]})
				var rec := Timeline.build(m, acts, 200.0).integrate(200.0, 0.1)
				print("leaky p0 %.1f eps %.1f: R_eff(0) = %.2f; EDO %.1f casos; ABM %s" % [v[0], v[1],
					3.0 * (1.0 - v[0] * v[1]), rec.cumulative[-1], _stat(_abm(m, acts, 200.0, 20)[0])])
		"especies":
			var pop := Population.load_file("res://data/populacoes/caes_humanos.json")
			for g in 2:
				for h in 2:
					pop.set_beta(g, h, 0.0)
				pop.species_params[g]["I0"] = 0
			var m := _model("sir", {}, pop)
			for target: int in [-1, 0, 1]:
				var acts: Array[Intervention] = [_act(K.TRAVELLERS, {"start": 0.0, "rate": 5.0, "species": target})]
				var rec := Timeline.build(m, acts, 40.0).integrate(40.0, 0.1)
				var out := _abm(m, acts, 40.0, 60)
				print("viajantes 5/dia, alvo %d: EDO S = [%.1f, %.1f]; casos no ABM [%s, %s]" % [target, rec.totals[0][-1], rec.totals[3][-1] if rec.totals.size() > 3 else NAN, _stat(out[1][0]), _stat(out[1][1])])
		"roteiro38", "roteiro39", "granja":
			await _scene(OS.get_environment("CASO"))
	quit()


func _show(scene: Node, label: String) -> void:
	scene._abm_panel.config.replicas = 100
	scene.recompute()
	scene.abm.finish_ensemble_now()
	scene._refresh_abm_views()
	print("== ", label, " | ações com efeito: ", scene._abm_panel.config.actions.size())
	for key: String in ["IND_PEAK", "IND_ACT_CASES", "IND_ACT_PEAK", "IND_EVENT_CASES", "IND_EVENT_PEAK", "IND_ACT_COSTS", "IND_ABM_PEAKS"]:
		if scene._indicators._values.has(key) if "_values" in scene._indicators else true:
			print("  ", key, ": ", scene.indicator_text(key))
	print("  pico EDO: %.0f no dia %.0f" % [scene.summary["peak_value"], scene.summary["peak_t"]])


func _scene(which: String) -> void:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	if which == "roteiro38":
		scene.values["I0"] = 0
		scene._actions_panel.load_scenario("barreira")
		_show(scene, "viajantes e barreira")
		scene._actions_panel.actions = scene._actions_panel.actions.filter(func(a: Intervention) -> bool: return a.kind != K.BARRIER)
		_show(scene, "só viajantes")
	else:
		for i in scene.map_count():
			if scene.map_id(i) == "pens":
				scene.select_map(i)
		if which == "roteiro39":
			scene._actions_panel.load_scenario("transito")
			_show(scene, "trânsito")
			var b: Intervention = scene._actions_panel.add_action(K.BARRIER)
			b.start = 0.0
			b.duration = 1000.0
			_show(scene, "trânsito e barreira")
		else:
			for kind: Intervention.Kind in [K.MASK, K.FEAR, K.CULLING, K.GATHERING]:
				scene._actions_panel.add_action(kind)
			scene.recompute()
			print("granja, uma espécie: ações disponíveis = ", scene._abm_panel.config.actions.map(func(a: Intervention) -> String: return Intervention.KIND_IDS[a.kind]))
	root.remove_child(scene)
	scene.free()
