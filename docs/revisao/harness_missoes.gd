extends SceneTree
## Harness da revisão da 3ª entrega da Fase 4: missões.
## CASO=planos: MISSAO, REPS e SAL -> sucesso e custo de planos alternativos, em epidemias
##   diferentes das da nota (SAL vazio = as da nota).
## CASO=tela: joga o plano de referência na tela da missão MISSAO (dia 0) e imprime o resultado.
## CASO=estado: impressão digital de rodadas sem ações novas, para comparar versões do motor.

const PLANS := {
	"doses": [
		["nada", []],
		["200 a 40, dia 0", [{"kind": "vaccination", "trigger": 6, "delay": 7, "stock": 200, "rate": 40}]],
		["200 a 40, dia 0, escola", [{"kind": "vaccination", "trigger": 6, "delay": 7, "stock": 200, "rate": 40, "site": "school"}]],
		["200 a 40, dia 0, trabalho", [{"kind": "vaccination", "trigger": 6, "delay": 7, "stock": 200, "rate": 40, "site": "work"}]],
		["200 a 20, dia 0", [{"kind": "vaccination", "trigger": 6, "delay": 7, "stock": 200, "rate": 20}]],
		["200 a 40, 30 casos", [{"kind": "vaccination", "trigger": 30, "delay": 7, "stock": 200, "rate": 40}]],
		["300 a 40, 30 casos", [{"kind": "vaccination", "trigger": 30, "delay": 7, "stock": 300, "rate": 40}]],
		["300 a 40, dia 0", [{"kind": "vaccination", "trigger": 6, "delay": 7, "stock": 300, "rate": 40}]],
		["300 a 10, dia 0", [{"kind": "vaccination", "trigger": 6, "delay": 7, "stock": 300, "rate": 10}]],
	],
	"reservoir": [
		["nada", []],
		["barreira 30 + vacina", [{"kind": "barrier", "start": 0, "efficacy": 0.9, "duration": 30}, {"kind": "vaccination", "start": 0, "species": 0, "delay": 7, "stock": 180, "rate": 20}]],
		["barreira 60 + vacina", [{"kind": "barrier", "start": 0, "efficacy": 0.9, "duration": 60}, {"kind": "vaccination", "start": 0, "species": 0, "delay": 7, "stock": 180, "rate": 20}]],
		["barreira 120 + vacina", [{"kind": "barrier", "start": 0, "efficacy": 0.9, "duration": 120}, {"kind": "vaccination", "start": 0, "species": 0, "delay": 7, "stock": 180, "rate": 20}]],
		["só vacina", [{"kind": "vaccination", "start": 0, "species": 0, "delay": 7, "stock": 180, "rate": 20}]],
		["só barreira 120", [{"kind": "barrier", "start": 0, "efficacy": 0.9, "duration": 120}]],
		["as duas no 1o caso", [{"kind": "barrier", "trigger": 1, "efficacy": 0.9, "duration": 30}, {"kind": "vaccination", "trigger": 1, "species": 0, "delay": 7, "stock": 180, "rate": 20}]],
	],
	"school": [
		["nada", []],
		["escola 42, dia 0", [{"kind": "closure", "place": "school", "trigger": 6, "delay": 2, "duration": 42}]],
		["escola 42, 30 casos", [{"kind": "closure", "place": "school", "trigger": 30, "delay": 2, "duration": 42}]],
		["escola 42, 60 casos", [{"kind": "closure", "place": "school", "trigger": 60, "delay": 2, "duration": 42}]],
		["escola 42, 120 casos", [{"kind": "closure", "place": "school", "trigger": 120, "delay": 2, "duration": 42}]],
		["escola 42, 200 casos", [{"kind": "closure", "place": "school", "trigger": 200, "delay": 2, "duration": 42}]],
		["trabalho 42, 60 casos", [{"kind": "closure", "place": "work", "trigger": 60, "delay": 2, "duration": 42}]],
	],
	"farm": [
		["nada", []],
		["barreira 60 + abate 0,3, dia 0", [{"kind": "barrier", "trigger": 20, "delay": 1, "efficacy": 0.9, "duration": 60}, {"kind": "culling", "trigger": 20, "delay": 2, "rate": 0.3}]],
		["os dois, 40 casos", [{"kind": "barrier", "trigger": 40, "delay": 1, "efficacy": 0.9, "duration": 60}, {"kind": "culling", "trigger": 40, "delay": 2, "rate": 0.3}]],
		["os dois, 100 casos", [{"kind": "barrier", "trigger": 100, "delay": 1, "efficacy": 0.9, "duration": 60}, {"kind": "culling", "trigger": 100, "delay": 2, "rate": 0.3}]],
		["só abate 0,3, dia 0", [{"kind": "culling", "trigger": 20, "delay": 2, "rate": 0.3}]],
		["só abate 1,0, dia 0", [{"kind": "culling", "trigger": 20, "delay": 2, "rate": 1.0}]],
		["só barreira 120, dia 0", [{"kind": "barrier", "trigger": 20, "delay": 1, "efficacy": 0.9, "duration": 120}]],
	],
	"fatigue": [
		["nada", []],
		["uma de 60, dia 0", [{"kind": "mask", "trigger": 6, "coverage": 0.9, "efficacy": 0.5, "fatigue": 25, "duration": 60}]],
		["uma de 60, 60 casos", [{"kind": "mask", "trigger": 60, "coverage": 0.9, "efficacy": 0.5, "fatigue": 25, "duration": 60}]],
		["uma de 60, 120 casos", [{"kind": "mask", "trigger": 120, "coverage": 0.9, "efficacy": 0.5, "fatigue": 25, "duration": 60}]],
		["30 aos 60 e 60 aos 200", [{"kind": "mask", "trigger": 60, "coverage": 0.9, "efficacy": 0.5, "fatigue": 25, "duration": 30}, {"kind": "mask", "trigger": 200, "coverage": 0.9, "efficacy": 0.5, "fatigue": 25, "duration": 60}]],
		["duas de 60, 6 e 60", [{"kind": "mask", "trigger": 6, "coverage": 0.9, "efficacy": 0.5, "fatigue": 25, "duration": 60}, {"kind": "mask", "trigger": 60, "coverage": 0.9, "efficacy": 0.5, "fatigue": 25, "duration": 60}]],
	],
}


func _initialize() -> void:
	if OS.get_environment("CASO") == "estado":
		_state()
	elif OS.get_environment("CASO") == "tela":
		await _screen()
	else:
		_plans()
	quit()


func _plans() -> void:
	# Por nome, para que o caso "estado" também rode em versões sem missões.
	var mission_script: GDScript = load("res://core/mission.gd")
	var evaluation_script: GDScript = load("res://core/mission_evaluation.gd")
	for m: Variant in mission_script.load_all():
		var name: String = m.id
		if name != OS.get_environment("MISSAO"):
			continue
		m.id = name + OS.get_environment("SAL")
		var s: Scenario = m.scenario
		var abm := AbmController.new()
		var dt := float(s.values["dt"])
		var model := abm.prepare(CompiledModel.new(s.definition, s.model_values(), s.density, s.population), s.config, dt)
		for plan: Array in PLANS[name]:
			var config := s.config.copy()
			config.actions = s.effective_actions()
			for d: Dictionary in plan[1]:
				config.actions.append(Intervention.from_dict(d))
			var e: Variant = evaluation_script.new(m, AbmRules.new(model), config, dt, float(s.values["t_max"]), abm.c_bar,
				int(OS.get_environment("REPS")))
			e.start()
			e.wait()
			var values: PackedFloat64Array = e.result["values"]
			values.sort()
			print("%s | %s | %.1f%% de %d | custo %.0f | mediana %.0f" % [name, plan[0], 100.0 * e.result["rate"], values.size(),
				e.result["cost"], values[values.size() / 2]])
		abm.free()


func _state() -> void:
	var cases := [["", "", {}], ["village", "", {}], ["pens", "", {}], ["farm", "fazenda", {}], ["rural_village", "vila_rural", {}],
		["wildland", "fauna_bovinos", {}]]
	for c: Array in cases:
		for actions: Array in [[], [{"kind": "mask", "start": 5, "coverage": 0.7, "fatigue": 10}, {"kind": "barrier", "start": 6},
				{"kind": "vaccination", "start": 4, "rate": 10}, {"kind": "isolation", "start": 8}, {"kind": "travellers", "start": 0, "rate": 0.5}]]:
			var d := {"model": "sirv_aon", "values": {"N": 400, "I0": 10, "p0": 0.0, "nu": 0.0}, "map": c[0]}
			if c[1] != "":
				d["population"] = c[1]
			var s := Scenario.from_dict(d)
			var config := s.config.copy()
			for a: Dictionary in actions:
				config.actions.append(Intervention.from_dict(a))
			var rules := AbmRules.new(CompiledModel.new(s.definition, s.model_values(), s.density, s.population))
			var c_bar := PackedFloat64Array()
			c_bar.resize(rules.species * rules.species)
			c_bar.fill(3.0)
			var sim := AbmSim.new(rules, config, 0.1, 40.0, 5, c_bar)
			sim.run()
			var bytes := var_to_bytes([sim.px, sim.py, sim.comp, sim.ev_t, sim.ev_infectee, sim.ev_infector, sim.recorder.totals])
			var h := HashingContext.new()
			h.start(HashingContext.HASH_SHA256)
			h.update(bytes)
			print("E %s %d %d %s %s" % [c[0], actions.size(), sim.ev_t.size(), s.error, h.finish().hex_encode().left(16)])


func _screen() -> void:
	TranslationServer.set_locale("pt_BR")
	Progress.path = "user://progresso_revisao.json"
	var game: Node = (load("res://scenes/game.tscn") as PackedScene).instantiate()
	root.add_child(game)
	await process_frame
	for k in game.missions.size():
		var m: Variant = game.missions[k]
		if m.id != OS.get_environment("MISSAO"):
			continue
		game.open_mission(k)
		for d: Dictionary in m.reference:
			for tool in m.tools.size():
				if m.tools[tool]["kind"] == d["kind"] and int(d.get("trigger", 0)) <= 20:
					var picks := {}
					for field: String in m.tools[tool]["choices"]:
						if d.has(field):
							picks[field] = d[field]
					game.mission_play.decide(tool, picks)
		game.mission_play.finish_now()
		print("TELA ", m.id, " estrelas ", game.mission_play.result["stars"], "\n", game.mission_play.result_text())
		var sim: AbmSim = game.mission_play.abm.sim
		print("rodada: casos por espécie ", range(sim.rules.species).map(func(g: int) -> int: return sim.ev_species.count(g)))
		var rec: Variant = game.mission_play._ode.recorder
		print("EDO, totais finais por espécie e compartimento: ", rec.totals.map(func(v: PackedFloat64Array) -> float: return snappedf(v[-1], 0.1)))
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://progresso_revisao.json"))
	game.queue_free()
