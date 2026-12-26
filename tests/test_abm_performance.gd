extends TestCase
## Meta de desempenho (§10): 2000 agentes a 60 fps. Na velocidade 1× o ABM dá
## 50 passos/s (< 1 passo por quadro), então um passo precisa caber com folga
## no orçamento de um quadro (16,7 ms) junto com o desenho.

const SimTests := preload("res://tests/test_abm_sim.gd")
const BUDGET_MS := 10.0


func test_step_time_2000_agents() -> void:
	var rules := SimTests.rules_for("sir", {"N": 2000, "I0": 667, "beta": 0.1})
	var c := AbmConfig.new()
	var sim := AbmSim.new(rules, c, 0.1, 100.0, 1, PackedFloat64Array([SimTests.expected_contacts(2000, c)]))
	for i in 10:
		sim.step()
	var steps := 100
	var start := Time.get_ticks_usec()
	for i in steps:
		sim.step()
	var ms := (Time.get_ticks_usec() - start) / 1000.0 / steps
	print("    2000 agentes, ~1/3 infecciosos: %.2f ms por passo" % ms)
	assert_true(ms < BUDGET_MS, "passo em %.2f ms (orçamento %.0f ms)" % [ms, BUDGET_MS])


## Duas espécies, voos de Lévy e superespalhadores: o mesmo orçamento.
func test_step_time_2000_agents_two_species() -> void:
	var pop := Population.parse({"id": "p", "species": [
		{"id": "a", "params": {"N": 800, "I0": 270}}, {"id": "b", "params": {"N": 1200, "I0": 400}}],
		"waifw": [[0.1, 0.05], [0.05, 0.1]]})
	var def := ModelLoader.load_model("res://models/sir.json")
	var rules := AbmRules.new(CompiledModel.new(def, def.param_defaults(), false, pop))
	var c := AbmConfig.new()
	c.ensure_profiles(2)
	c.profile(0).movement = AbmConfig.Movement.LEVY
	c.profile(1).dispersion_k = 0.5
	var p := SimTests.expected_contacts(2, c)
	var sim := AbmSim.new(rules, c, 0.1, 100.0, 1, PackedFloat64Array([799 * p, 1200 * p, 800 * p, 1199 * p]))
	for i in 10:
		sim.step()
	var steps := 100
	var start := Time.get_ticks_usec()
	for i in steps:
		sim.step()
	var ms := (Time.get_ticks_usec() - start) / 1000.0 / steps
	print("    2000 agentes em 2 espécies, Lévy e k: %.2f ms por passo" % ms)
	assert_true(ms < BUDGET_MS, "passo em %.2f ms (orçamento %.0f ms)" % [ms, BUDGET_MS])


## O movimento precisa escalar com as réplicas em paralelo: acessos por agente a
## objetos e chamadas de função disputam recursos do interpretador entre threads e
## travam também a rodada visível. Compara o custo por passo em 1 e em várias threads
## (menor de 3 medidas, para tolerar outros programas na máquina).
func test_movement_scales_with_threads() -> void:
	# Com mais threads, a disputa do interpretador cresce mesmo sem o defeito que este teste procura
	# (10 a 14× com 18), sem piorar o tempo total das réplicas: ver docs/PC_FRACO.md. Com 7, uma chamada
	# de função por agente dá 3,8 a 6,4×; sem ela, até 2,1×.
	var threads := clampi(OS.get_processor_count() - 4, 2, 7)
	for movement: AbmConfig.Movement in [AbmConfig.Movement.RANDOM_WALK, AbmConfig.Movement.LEVY,
			AbmConfig.Movement.ROUTINE]:
		var best := INF
		for round in 3:
			best = minf(best, _movement_ms(movement, threads) / _movement_ms(movement, 1))
		print("    movimento %d: %.1f× mais lento com %d threads" % [movement, best, threads])
		assert_true(best < 3.0, "movimento %d fica %.1f× mais lento com %d threads" % [movement, best, threads])


## Custo médio (ms) de mover 2000 agentes um passo, com `threads` simulações em paralelo.
func _movement_ms(movement: AbmConfig.Movement, threads: int) -> float:
	var rules := SimTests.rules_for("sir", {"N": 2000, "I0": 1})
	var c := AbmConfig.new()
	c.movement = movement
	if movement == AbmConfig.Movement.ROUTINE:
		c.set_map(WorldMap.load_file("res://data/mapas/vila.json"))
	var contacts := PackedFloat64Array([SimTests.expected_contacts(2000, c)])
	var steps := 100
	var sims: Array[AbmSim] = []
	for i in threads:
		sims.append(AbmSim.new(rules, c, 0.1, 100.0, i, contacts))
	var times := PackedFloat64Array()
	times.resize(threads)
	var mutex := Mutex.new()
	var task := WorkerThreadPool.add_group_task(func(i: int) -> void:
		var sim := sims[i]
		var start := Time.get_ticks_usec()
		for k in steps:
			sim.move_agents(0.1)
		var ms := (Time.get_ticks_usec() - start) / 1000.0 / steps
		mutex.lock()
		times[i] = ms
		mutex.unlock(), threads, threads)
	WorkerThreadPool.wait_for_group_task_completion(task)
	var total := 0.0
	for v in times:
		total += v
	return total / threads


## Rotina na vila com 2000 pessoas (critério 15): o mesmo orçamento.
func test_step_time_2000_agents_with_routine() -> void:
	var rules := SimTests.rules_for("sir", {"N": 2000, "I0": 667, "beta": 0.1})
	var c := AbmConfig.new()
	c.set_map(WorldMap.load_file("res://data/mapas/vila.json"))
	c.movement = AbmConfig.Movement.ROUTINE
	var sim := AbmSim.new(rules, c, 0.1, 100.0, 1, PackedFloat64Array([10.0]))
	var steps := 100
	var start := Time.get_ticks_usec()
	for i in steps:
		sim.step()
	var ms := (Time.get_ticks_usec() - start) / 1000.0 / steps
	print("    2000 pessoas com rotina: %.2f ms por passo" % ms)
	assert_true(ms < BUDGET_MS, "passo em %.2f ms (orçamento %.0f ms)" % [ms, BUDGET_MS])


## Critério 15 com os três comportamentos animais e 2000 agentes.
func test_step_time_2000_animals() -> void:
	var def := ModelLoader.load_model("res://models/sir.json")
	for case in [["fauna_bovinos", [800, 1200]], ["caes_vila", [600, 1400]]]:
		var pop := Population.load_file("res://data/populacoes/%s.json" % case[0])
		var c := AbmConfig.new()
		c.set_map(WorldMap.load_file("res://data/mapas/%s.json" % {"fauna_bovinos": "campo", "caes_vila": "vila"}[case[0]]))
		c.profiles.clear()
		for g in 2:
			pop.species_params[g]["N"] = case[1][g]
			pop.species_params[g]["I0"] = 300
			c.profiles.append(AbmProfile.from_dict(pop.species_abm[g], AbmProfile.new()))
		var rules := AbmRules.new(CompiledModel.new(def, def.param_defaults(), false, pop))
		var sim := AbmSim.new(rules, c, 0.1, 100.0, 1, PackedFloat64Array([5.0, 5.0, 5.0, 5.0]))
		var start := Time.get_ticks_usec()
		for i in 100:
			sim.step()
		var ms := (Time.get_ticks_usec() - start) / 1000.0 / 100.0
		print("    %s, 2000 agentes: %.2f ms por passo" % [case[0], ms])
		assert_true(ms < BUDGET_MS, "passo em %.2f ms (orçamento %.0f ms)" % [ms, BUDGET_MS])
