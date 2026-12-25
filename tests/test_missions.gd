extends TestCase
## Missões: arquivos, metas, avaliação e a dificuldade prometida (não agir falha; há um plano
## que cumpre a meta).


## Avaliação de uma missão com essas ações, além dos eventos dela.
func _evaluation(m: Mission, plan: Array, replicas: int = Mission.REPLICAS) -> MissionEvaluation:
	var s := m.scenario
	var abm := AbmController.new()
	var dt := float(s.values["dt"])
	var model := abm.prepare(CompiledModel.new(s.definition, s.model_values(), s.density, s.population), s.config, dt)
	var config := s.config.copy()
	config.actions = s.effective_actions()
	for d: Dictionary in plan:
		config.actions.append(Intervention.from_dict(d))
	var out := MissionEvaluation.new(m, AbmRules.new(model), config, dt, float(s.values["t_max"]), abm.c_bar, replicas)
	abm.free()
	return out


func _sim(m: Mission, plan: Array[Intervention], seed: int = 3) -> AbmSim:
	var e := _evaluation(m, [], 1)
	e._config.actions.append_array(plan)
	return AbmSim.new(e._rules, e._config, e._dt, e._t_max, seed, e._c_bar)


func _mission(id: String) -> Mission:
	for m in Mission.load_all():
		if m.id == id:
			return m
	return null


func test_files_are_valid_and_in_order() -> void:
	var ids := []
	for m in Mission.load_all():
		assert_eq(m.error, "", m.id)
		ids.append(m.id)
		# As medidas do plano de referência cabem no que o jogador pode escolher.
		for d in m.reference:
			var fits := false
			for k in m.tools.size():
				var choices: Dictionary = m.tools[k].get("choices", {})
				var picks := {}
				for field: String in choices:
					picks[field] = d.get(field, "")
				var a := m.action(k, picks) if choices.keys().all(func(f: String) -> bool: return choices[f].has(d.get(f, ""))) else null
				if a != null:
					a.trigger = int(d.get("trigger", 0))
					fits = fits or a.to_dict() == _with_start(d, a.start)
			assert_true(fits, "%s: o plano de referência usa algo que o jogador não tem: %s" % [m.id, d])
	assert_eq(ids, ["doses", "reservoir", "school", "farm", "fatigue"])
	assert_true(Mission.parse({}).error != "", "arquivo vazio")
	var bad: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/missoes/doses.json"))
	bad["tools"][0]["kind"] = "closure_"
	assert_true(Mission.parse(bad).error != "", "medida desconhecida")


func _with_start(d: Dictionary, start: float) -> Dictionary:
	var a := Intervention.from_dict(d)
	a.start = start
	return a.to_dict()


## Critério 8: não agir falha, o plano de referência cumpre a meta com folga, e o arquivo diz a
## verdade sobre não agir.
func test_doing_nothing_fails_and_the_reference_plan_works() -> void:
	for m in Mission.load_all():
		var idle := _evaluation(m, [])
		idle.start()
		idle.wait()
		print("    %s: sem agir %d de 100" % [m.id, idle.result["successes"]])
		assert_eq(idle.result["successes"], m.idle_successes, "%s: sucesso de não agir" % m.id)
		assert_true(m.idle_successes <= 10, m.id)
		var plan := _evaluation(m, m.reference)
		plan.start()
		plan.wait()
		print("      plano: %d de 100, custo %.0f (alvo %.0f)" % [plan.result["successes"], plan.result["cost"], m.cost_target])
		assert_true(plan.result["rate"] >= 0.9, "%s: plano de referência" % m.id)
		assert_eq(plan.result["stars"], 3, "%s: estrelas" % m.id)


## Critério 9: a mesma nota sempre, em paralelo ou em sequência.
func test_same_plan_same_grade() -> void:
	var m := _mission("farm")
	var a := _evaluation(m, m.reference, 12)
	a.start()
	a.wait()
	var b := _evaluation(m, m.reference, 12)
	b.run_blocking()
	assert_true(a.result["values"].size() == 12)
	assert_eq(a.result, b.result, "resultado")
	var c := _evaluation(m, m.reference, 12)
	c.start()
	c.cancel()
	c.wait()
	assert_true(c.result.is_empty() or c.result == a.result, "cancelada")


func test_budgets_hold_in_missions() -> void:
	for m in Mission.load_all():
		var plan: Array[Intervention] = []
		for k in m.tools.size():
			for use in int(m.tools[k]["uses"]):
				var picks := {}
				var choices: Dictionary = m.tools[k]["choices"]
				for field: String in choices:
					picks[field] = choices[field][-1]
				plan.append(m.action(k, picks))
				plan[-1].start = 10.0 * use
		var sim := _sim(m, plan)
		sim.run()
		for name: String in m.scenario.config.budget:
			assert_true(Mission.spent(sim, name) <= float(m.scenario.config.budget[name]), "%s: %s" % [m.id, name])
			assert_true(Mission.spent(sim, name) > 0.0, "%s: gastou %s" % [m.id, name])
		assert_true(Mission.spent(sim, m.cost) > 0.0, "%s: custo %s" % [m.id, m.cost])


## A decisão tomada no dia t vira uma regra que, na mesma rodada, cai no dia t.
func test_a_decision_becomes_a_rule_for_the_replicas() -> void:
	var m := _mission("fatigue")
	var live := _sim(m, [])
	while live.t < 21.0 - 1e-9:
		live.step()
	var a := m.action(0)
	Mission.decide(a, live)
	live.add_action(a)
	live.run()
	assert_near(a.start, 21.0, 1e-9, "dia da decisão")
	assert_true(a.trigger > 6 and a.wait >= 0.0 and a.wait < 5.0, "gatilho %d + %.1f" % [a.trigger, a.wait])
	var ruled := _sim(m, [a])
	ruled.run()
	var fixed := a.copy()
	fixed.trigger = 0
	var dated := _sim(m, [fixed])
	dated.run()
	assert_true(ruled.ev_t == dated.ev_t and live.ev_t == dated.ev_t, "regra, dia fixo e em curso: a mesma rodada")


func test_goals_and_stars() -> void:
	var farm := _mission("farm")
	assert_true(farm.success(250.0) and not farm.success(249.0), "ao menos")
	var doses := _mission("doses")
	assert_true(doses.success(100.0) and not doses.success(101.0), "no máximo")
	assert_eq([doses.stars(0.79, 0.0), doses.stars(0.8, 999.0), doses.stars(0.8, 220.0), doses.stars(0.89, 220.0),
		doses.stars(0.9, 220.0), doses.stars(1.0, 221.0)], [0, 1, 2, 2, 3, 1])
	# Saudáveis: nem infectados, nem abatidos.
	var sim := _sim(farm, [farm.action(0, {"rate": 1.0})])
	sim.run()
	var infected := {}
	for i in sim.index_ids + sim.ev_infectee:
		infected[i] = true
	var never := farm.value(sim)
	assert_true(never + infected.size() <= sim.n and never + infected.size() + sim.control.culled >= sim.n, "conta fecha")
	# Intervalo de Wilson: 80 de 100 → 71,1% a 86,7% (valor de tabela).
	var ci := MissionEvaluation.wilson(80, 100)
	assert_near(ci.x, 0.711, 0.001, "mínimo")
	assert_near(ci.y, 0.867, 0.001, "máximo")
	assert_near(MissionEvaluation.wilson(100, 100).y, 1.0, 1e-9, "não passa de 100%")
