extends SceneTree
## Harness da análise geral: SIRD, SEIRS e SEIAR montados só com dados, na EDO e no ABM (mistura homogênea).
func par(id: String, v: float) -> Dictionary:
	return {"id": id, "name": "PARAM_GAMMA", "symbol": id, "unit": "UNIT_PER_DAY", "min": 0.0, "max": 5.0, "default": v, "step": 0.001, "description": "PARAM_GAMMA_DESC"}
func roda(nome: String, d: Dictionary, r0: float) -> void:
	d["id"] = nome
	d["analytic"] = {}
	var def := ModelLoader.parse(d)
	if def.error != "":
		print(nome, " ERRO leitura: ", def.error); return
	var m := CompiledModel.new(def, def.param_defaults())
	if m.error != "":
		print(nome, " ERRO compila: ", m.error); return
	var rec := OdeRK4.integrate(m, 200.0, 0.1)
	print(nome, " R0 NGM=", R0Ngm.r0(m), " esperado=", r0, " EDO final=", rec.totals.map(func(s): return snappedf(s[-1], 0.1)))
	var rules := AbmRules.new(m)
	if rules.error != "":
		print(nome, " ABM recusa: ", rules.error); return
	var c := AbmConfig.new(); c.profile(0).movement = AbmConfig.Movement.WELL_MIXED
	var cb := AbmCalibration.measure(rules, c, 0.1, 7)
	for s in 3:
		var sim := AbmSim.new(rules, c, 0.1, 200.0, s + 1, cb); sim.run()
		print(nome, " ABM final seed ", s + 1, "=", sim.counts)
func _init() -> void:
	var comum: Array = JSON.parse_string(FileAccess.get_file_as_string("res://models/common.json"))["parameters"]
	var sir: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://models/sir.json"))
	var seir: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://models/seir.json"))
	sir["parameters"] += comum; seir["parameters"] += comum
	var d := sir.duplicate(true); d["parameters"].append(par("alpha", 0.05))
	d["compartments"].append({"id": "D", "name": "COMP_R", "color": "#222034", "shape": "cross", "alive": false})
	d["transitions"].append({"from": "I", "to": "D", "type": "spontaneous", "rate": "alpha"})
	roda("sird", d, 0.3 / 0.15)
	d = seir.duplicate(true); d["parameters"].append(par("omega", 1.0 / 180.0))
	d["transitions"].append({"from": "R", "to": "S", "type": "spontaneous", "rate": "omega"})
	roda("seirs", d, 3.0)
	d = seir.duplicate(true); d["parameters"] += [par("f", 0.4), par("kappa", 0.5)]
	d["compartments"].append({"id": "A", "name": "COMP_I", "color": "#ffffff", "shape": "hexagon", "infected": true, "infectivity": "kappa"})
	d["transitions"][1]["rate"] = "(1.0-f)*sigma"
	d["transitions"][1]["label"] = "(1-f)σ"
	d["transitions"].append({"from": "E", "to": "A", "type": "spontaneous", "rate": "f*sigma", "label": "fσ"})
	d["transitions"].append({"from": "A", "to": "R", "type": "spontaneous", "rate": "gamma"})
	roda("seiar", d, 3.0 * (0.6 + 0.4 * 0.5))
	quit()
