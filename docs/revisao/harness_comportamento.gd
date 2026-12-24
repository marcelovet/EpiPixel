extends SceneTree
## Harness da revisão da 2ª entrega da Fase 3c.
## CASO=transito|medo|alvos|barreira godot --headless --path . -s docs/revisao/harness_comportamento.gd

const K := Intervention.Kind


func _model(over := {}, pop: Population = null) -> CompiledModel:
	var def := ModelLoader.load_model("res://models/sir.json")
	var p := def.param_defaults()
	p.merge(over, true)
	return CompiledModel.new(def, p, false, pop)


func _act(kind: Intervention.Kind, d := {}) -> Intervention:
	var a := Intervention.new(kind)
	for key: String in d:
		a.set(key, d[key])
	return a


func _scenario(id: String) -> Array[Intervention]:
	var out: Array[Intervention] = []
	for a: Dictionary in JSON.parse_string(FileAccess.get_file_as_string("res://data/cenarios/%s.json" % id))["actions"]:
		out.append(Intervention.from_dict(a))
	return out


func _stat(x: PackedFloat64Array) -> Vector2:
	var m := 0.0
	for v in x:
		m += v / x.size()
	var s := 0.0
	for v in x:
		s += (v - m) ** 2
	return Vector2(m, sqrt(s / (x.size() - 1.0) / x.size()))


## Contatos médios e variância/média² entre indivíduos, medidos no próprio sim.
func _contacts(sim: AbmSim, blocks: int) -> Vector2:
	var mean := 0.0
	var occupancy := {}
	for b in blocks:
		for s in 10:
			sim.step()
		sim.rebuild_hash()
		var sums := PackedFloat64Array()
		sums.resize(sim.n)
		sim.add_contacts(sums)
		for v in sums:
			mean += v / sim.n / blocks
	for z in sim.movers[0].residences():
		occupancy[z] = occupancy.get(z, 0) + 1
	var mates := 0.0
	for z: int in occupancy:
		mates += occupancy[z] * (occupancy[z] - 1.0) / sim.n
	return Vector2(mean, mates)


func _init() -> void:
	match OS.get_environment("CASO"):
		"transito":
			for rate: float in [0.0, 0.05]:
				var c := AbmConfig.new()
				c.set_map(WorldMap.load_file("res://data/mapas/granja.json"))
				c.movement = AbmConfig.Movement.CONFINED
				if rate > 0.0:
					c.actions = [_act(K.TRANSIT, {"start": 0.0, "rate": rate})] as Array[Intervention]
				var x := PackedFloat64Array()
				var y := PackedFloat64Array()
				for seed in 6:
					var sim := AbmSim.new(AbmRules.new(_model({"beta": 0.0})), c, 0.1, 400.0, 50 + seed, PackedFloat64Array([5.99]))
					for s in 1000:
						sim.step()
					var r := _contacts(sim, 40)
					x.append(r.x)
					y.append(r.y)
				print("trânsito %.2f: contatos médios %.3f ± %.3f; companheiros de baia %.2f ± %.2f" % [rate, _stat(x).x, _stat(x).y, _stat(y).x, _stat(y).y])
		"medo":
			var lag := OS.get_environment("ATRASO").to_float()
			var acts: Array[Intervention] = [_act(K.FEAR, {"efficacy": 0.9 if lag > 0.0 else 0.8, "threshold": 0.05, "lag": lag})]
			var m := _model({"I0": 20})
			var plan := Timeline.build(m, acts, 60.0)
			var c := AbmConfig.new()
			c.movement = AbmConfig.Movement.WELL_MIXED
			c.seed = int(OS.get_environment("SEED"))
			c.actions = acts
			var e := Ensemble.new(AbmRules.new(m), c, 0.1, 60.0, PackedFloat64Array([20.213]), int(OS.get_environment("REPS")))
			e.timeline = plan
			e.reference_runs = 4000
			e.start()
			e.wait()
			print("medo atraso %.0f seed %d: ABM %s; referência %s" % [lag, c.seed, _stat(e.result["peaks"]), _stat(e.result["reference"]["peaks"])])
		"alvos":
			var pop := Population.load_file("res://data/populacoes/fauna_bovinos.json")
			for id: String in ["", "ondas", "cansaco"]:
				var m := _model({}, pop)
				var acts0: Array[Intervention] = []
				if id != "":
					acts0 = _scenario(id)
				var rec := Timeline.build(m, acts0, 200.0).integrate(200.0, 0.1)
				print("fauna e bovinos, exemplo '%s': casos na EDO %.0f" % [id, rec.cumulative[-1]])
			# Contatos recíprocos: medo só nas pessoas, em bovinos e humanos.
			pop = Population.load_file("res://data/populacoes/bovinos_humanos.json")
			var mm := _model({}, pop)
			var acts: Array[Intervention] = [_act(K.FEAR, {"species": 1, "efficacy": 0.8, "threshold": 0.001})]
			var tl := Timeline.build(mm, acts, 60.0)
			var rec := tl.integrate(60.0, 0.1)
			tl.model_for(40.0, rec.states[400])
			print("medo só nas pessoas, dia 40: fator dos contatos de [bovinos, humanos] = ", tl.at(40.0).contact_scale)
			# Duas aglomerações ao mesmo tempo.
			var two: Array[Intervention] = [_act(K.GATHERING, {"start": 0.0, "coverage": 1.0, "rate": 3.0}), _act(K.GATHERING, {"start": 0.0, "coverage": 1.0, "rate": 3.0})]
			print("duas aglomerações de todos com M = 3: R na EDO %.2f (uma: 9)" % R0Ngm.r0(Timeline.build(_model(), two, 10.0).models[0]))
		"barreira":
			for v: Array in [[0.0, 0.0], [0.5, 0.0], [0.5, 0.9]]:
				var acts: Array[Intervention] = []
				if v[0] > 0.0:
					acts.append(_act(K.TRAVELLERS, {"start": 0.0, "rate": v[0]}))
				if v[1] > 0.0:
					acts.append(_act(K.BARRIER, {"start": 0.0, "efficacy": v[1]}))
				for i0: int in [0, 5]:
					var rec := Timeline.build(_model({"I0": i0}), acts, 160.0).integrate(160.0, 0.1)
					var pk := AbmMetrics.peak(rec.totals[1], rec.t)
					print("I0 = %d, viajantes %.1f, barreira %.1f: casos %.0f, pico %.0f no dia %.0f" % [i0, v[0], v[1], rec.cumulative[-1], pk.y, pk.x])
	quit()
