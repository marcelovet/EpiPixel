extends TestCase
## História de um indivíduo a partir dos eventos de infecção.


## Rodada com os eventos escolhidos: [t, infectado, infectante, x].
func _sim(events: Array, index: Array) -> AbmSim:
	var def := ModelLoader.load_model("res://models/sis.json")
	var p := def.param_defaults()
	p["N"] = 20
	p["I0"] = 1
	var c_bar := PackedFloat64Array([5.0])
	var sim := AbmSim.new(AbmRules.new(CompiledModel.new(def, p, false)), AbmConfig.new(), 0.1, 10.0, 1, c_bar)
	sim.index_ids = PackedInt32Array(index)
	for e in events:
		sim.ev_t.append(e[0])
		sim.ev_infectee.append(e[1])
		sim.ev_infector.append(e[2])
		sim.ev_x.append(e[3])
		sim.ev_y.append(1.0)
		sim.ev_species.append(0)
		sim.ev_source_species.append(0 if e[2] >= 0 else -1)
	return sim


## 0 → 1 → 2 → 3 e 1 → 4; 5 veio de fora → 6; 7 nunca foi caso.
func test_chain_of_infection() -> void:
	var sim := _sim([[1.0, 1, 0, 3.0], [2.0, 2, 1, 4.0], [2.5, 5, -1, 5.0], [3.0, 3, 2, 6.0], [4.0, 4, 1, 7.0], [5.0, 6, 5, 8.0]], [0])
	var h := CaseHistory.of(sim, 2)
	assert_eq(h.infections.size(), 1)
	assert_eq([h.infections[0].time, h.infections[0].infector, h.infections[0].place], [2.0, 1, Vector2(4.0, 1.0)])
	assert_eq(h.infected, PackedInt32Array([3]))
	assert_eq(h.ancestors, PackedInt32Array([1, 0]), "de quem pegou, até o caso inicial")
	assert_eq(h.descendants, PackedInt32Array([3]))
	assert_true(not h.index_case)
	h = CaseHistory.of(sim, 0)
	assert_true(h.index_case and h.infections.is_empty(), "caso inicial")
	assert_eq(h.descendants, PackedInt32Array([1, 2, 3, 4]), "toda a cadeia, sem o caso de fora")
	h = CaseHistory.of(sim, 5)
	assert_eq(h.infections[0].infector, -1, "veio de fora")
	assert_eq(h.descendants, PackedInt32Array([6]))
	h = CaseHistory.of(sim, 7)
	assert_true(h.infections.is_empty() and h.descendants.is_empty() and not h.index_case, "nunca foi caso")


## Com reinfecção (SIS), a origem é a da última infecção, e a cadeia não entra em círculo.
func test_reinfection_uses_the_right_episode() -> void:
	var sim := _sim([[1.0, 1, 0, 1.0], [2.0, 2, 1, 1.0], [3.0, 1, 2, 1.0], [4.0, 3, 1, 1.0]], [0])
	var h := CaseHistory.of(sim, 1)
	assert_eq(h.infections.size(), 2)
	assert_eq(h.infections[1].infector, 2, "a segunda vez veio de 2")
	assert_eq(h.ancestors, PackedInt32Array([2, 1, 0]), "2 tinha pegado do próprio 1")
	assert_eq(h.infected, PackedInt32Array([2, 3]))
	assert_eq(h.chain_cases, 3, "2, o próprio 1 de novo e 3")
	assert_eq(h.descendants, PackedInt32Array([2, 3]), "destaque no mapa: cada indivíduo uma vez")


## Infectar a mesma pessoa duas vezes são dois casos na cadeia.
func test_chain_counts_infections_not_people() -> void:
	var sim := _sim([[1.0, 1, 0, 1.0], [2.0, 1, 0, 1.0], [3.0, 2, 1, 1.0]], [0])
	var h := CaseHistory.of(sim, 0)
	assert_eq(h.infected.size(), 2)
	assert_eq(h.chain_cases, 3)
	assert_eq(h.descendants.size(), 2)


## Rodada SIS de verdade: a cadeia nunca é menor que as infecções diretas, e as cadeias dos casos
## iniciais cobrem todas as infecções. A soma pode passar do total: um caso inicial que se
## reinfecta na cadeia de outro põe os mesmos casos nas duas.
func test_chains_with_reinfection_cover_every_infection() -> void:
	var def := ModelLoader.load_model("res://models/sis.json")
	var p := def.param_defaults()
	p["N"] = 200
	var rules := AbmRules.new(CompiledModel.new(def, p, false))
	var config := AbmConfig.new()
	var sim := AbmSim.new(rules, config, 0.1, 40.0, 3, AbmCalibration.measure(rules, config, 0.1, 3))
	sim.run()
	var total := 0
	for id in sim.index_ids:
		total += CaseHistory.of(sim, id).chain_cases
	assert_true(total >= sim.ev_t.size() and sim.ev_t.size() > 300, "%d de %d" % [total, sim.ev_t.size()])
	for id in 200:
		var h := CaseHistory.of(sim, id)
		assert_true(h.chain_cases >= h.infected.size(), "nº %d" % id)


func test_agent_lookup_after_death_and_removal() -> void:
	var sim := _sim([], [0])
	assert_eq(CaseHistory.agent_of(sim, 4), 4)
	sim.agent_id[4] = 99
	assert_eq(CaseHistory.agent_of(sim, 4), -1, "morreu e foi reposto")
	assert_eq(CaseHistory.agent_of(sim, 99), 4)


## Numa rodada de verdade, todo caso chega a um caso inicial.
func test_every_case_traces_back_to_an_index_case() -> void:
	var def := ModelLoader.load_model("res://models/sir.json")
	var p := def.param_defaults()
	p["N"] = 300
	var rules := AbmRules.new(CompiledModel.new(def, p, false))
	var config := AbmConfig.new()
	var sim := AbmSim.new(rules, config, 0.1, 60.0, 3, AbmCalibration.measure(rules, config, 0.1, 3))
	sim.run()
	assert_true(sim.ev_t.size() > 50, "houve epidemia")
	for e in range(0, sim.ev_t.size(), 7):
		var h := CaseHistory.of(sim, sim.ev_infectee[e])
		assert_true(h.ancestors[-1] in sim.index_ids, "raiz da cadeia")
