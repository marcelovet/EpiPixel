extends TestCase
## O que as missões pedem ao motor: agir com a rodada em curso, gatilho por casos, orçamento
## e vacinação por tipo de lugar.

const K := Intervention.Kind


## Rodada de um cenário, com contatos fixos (a calibração não importa aqui).
func _sim(s: Scenario, days: float, actions: Array[Intervention] = [], seed: int = 5) -> AbmSim:
	var config := s.config.copy()
	config.actions = actions
	var rules := AbmRules.new(CompiledModel.new(s.definition, s.model_values(), s.density, s.population))
	var c_bar := PackedFloat64Array()
	c_bar.resize(rules.species * rules.species)
	c_bar.fill(3.0)
	return AbmSim.new(rules, config, 0.1, days, seed, c_bar)


func _scenario(map: String, population: String = "", model: String = "sirv_aon") -> Scenario:
	var d := {"model": model, "values": ({"N": 400, "I0": 10, "p0": 0.0, "nu": 0.0} if model.begins_with("sirv") else {"N": 400, "I0": 10}), "map": map}
	if population != "":
		d["population"] = population
	return Scenario.from_dict(d)


func _state(sim: AbmSim) -> Array:
	return [sim.px, sim.py, sim.comp, sim.ev_t, sim.ev_infectee, sim.ev_infector, sim.recorder.totals]


func _action(d: Dictionary) -> Intervention:
	return Intervention.from_dict(d)


## Critério 7 do design: agir no dia t não muda nada antes de t, em todos os mapas; e a ação
## posta com a rodada em curso dá o mesmo que uma rodada que já nascesse com ela.
func test_acting_now_does_not_change_the_past_on_any_map() -> void:
	var cases := [
		["", "", ["vaccination", "mask", "isolation", "culling"]],
		["village", "", ["vaccination", "mask", "isolation", "closure", "barrier", "self_isolation"]],
		["pens", "", ["culling", "barrier", "isolation"]],
		["farm", "fazenda", ["closure", "barrier", "culling", "vaccination"]],
		["rural_village", "vila_rural", ["closure", "barrier", "mask", "culling", "vaccination"]],
		["wildland", "fauna_bovinos", ["barrier", "culling", "vaccination"]],
	]
	for c: Array in cases:
		var s := _scenario(c[0], c[1])
		assert_eq(s.error, "", c[0])
		var free := _sim(s, 16.0)
		while free.t < 8.0 - 1e-9:
			free.step()
		var before := _state(free).duplicate(true)
		for kind: String in c[2]:
			var a := _action({"kind": kind, "start": 8.0, "delay": 1.0, "rate": 1.0 if kind != "vaccination" else 20.0,
				"coverage": 0.7})
			var born := _sim(s, 16.0, [a])
			while born.t < 8.0 - 1e-9:
				born.step()
			assert_true(_state(born) == before, "%s/%s mudou o passado" % [c[0], kind])
			born.run()
			var live := _sim(s, 16.0)
			while live.t < 8.0 - 1e-9:
				live.step()
			live.add_action(a)
			live.run()
			assert_true(_state(live) == _state(born), "%s/%s: em curso ≠ desde o início" % [c[0], kind])
	assert_true(cases.size() == 6)


func test_a_second_action_can_join_a_running_epidemic() -> void:
	var s := _scenario("village")
	var mask := _action({"kind": "mask", "start": 4.0})
	var doses := _action({"kind": "vaccination", "start": 9.0, "rate": 15.0})
	var born := _sim(s, 16.0, [mask, doses])
	born.run()
	var live := _sim(s, 16.0)
	while not live.done():
		if absf(live.t - 4.0) < 1e-6:
			live.add_action(mask)
		if absf(live.t - 9.0) < 1e-6:
			live.add_action(doses)
		live.step()
	assert_true(_state(live) == _state(born), "mesma rodada")
	assert_true(live.control.doses > 0 and live.control.mask_days > 0.0, "houve custo")


## Gatilho: w dias depois do X-ésimo caso. Na rodada da decisão cai no mesmo dia; em outra,
## quando os casos chegarem lá; e nunca, se não chegarem.
func test_trigger_follows_the_cases() -> void:
	var s := _scenario("village")
	var fixed := _action({"kind": "mask", "start": 7.3, "efficacy": 0.8, "coverage": 1.0})
	var born := _sim(s, 20.0, [fixed])
	born.run()
	var rec := born.recorder
	var row := rec.index_at(7.3)
	var cases := born.index_ids.size() + int(rec.cumulative[row])
	var first := 0
	while born.index_ids.size() + int(rec.cumulative[first]) < cases:
		first += 1
	var ruled := fixed.copy()
	ruled.trigger = cases
	ruled.wait = 7.3 - rec.t[first]
	ruled.start = 999.0
	var same := _sim(s, 20.0, [ruled])
	same.run()
	assert_true(_state(same) == _state(born), "mesma rodada pelo gatilho")
	var other := _sim(s, 20.0, [ruled], 6)
	while other.control.mask_days == 0.0 and not other.done():
		other.step()
	assert_true(other.index_ids.size() + other.ev_t.size() >= cases, "esperou os casos na outra rodada")
	ruled.trigger = 100000
	var never := _sim(s, 20.0, [ruled])
	never.run()
	assert_eq(never.control.mask_days, 0.0, "gatilho não atingido")


func test_budget_is_never_exceeded() -> void:
	var s := _scenario("village")
	var sim := _sim(s, 30.0, [_action({"kind": "vaccination", "start": 1, "rate": 30, "stock": 500}),
		_action({"kind": "vaccination", "start": 2, "rate": 30, "stock": 500}),
		_action({"kind": "closure", "place": "school", "start": 1}), _action({"kind": "closure", "place": "work", "start": 3})])
	sim.config.budget = {"doses": 77, "home_days": 900.0}
	sim.control = AbmControl.new(sim)
	sim.run()
	assert_eq(sim.control.doses, 77, "doses")
	assert_true(sim.control.home_days <= 900.0 and sim.control.home_days > 750.0, "casa: %s" % sim.control.home_days)
	var farm := _scenario("pens")
	var cull := _sim(farm, 30.0, [_action({"kind": "culling", "start": 1, "rate": 1.0})])
	cull.config.budget = {"culled": 37}
	cull.control = AbmControl.new(cull)
	cull.run()
	assert_eq(cull.control.culled, 37, "abatidos")


func test_vaccination_by_place_reaches_only_those_who_go_there() -> void:
	var s := _scenario("village")
	var sim := _sim(s, 15.0, [_action({"kind": "vaccination", "start": 1, "rate": 10, "stock": 60, "site": "school"})])
	var kinds := sim.movers[0].site_kinds(sim)
	sim.run()
	var v := sim.rules.model.definition.compartment_index("V")
	var vaccinated := 0
	for i in sim.n:
		if sim.comp[i] == v:
			vaccinated += 1
			assert_eq(kinds[i], WorldMap.Kind.SCHOOL, "vacinado fora da escola")
	assert_true(vaccinated > 20, "vacinados: %d" % vaccinated)
	# Sem lugares, a escolha não tem sentido e as doses vão para todos.
	var open := _sim(_scenario(""), 15.0, [_action({"kind": "vaccination", "start": 1, "rate": 10, "site": "school"})])
	open.run()
	assert_true(open.control.doses > 100, "campo aberto")
	var back := Intervention.from_dict(sim.config.actions[0].to_dict())
	assert_eq(back.site, WorldMap.Kind.SCHOOL, "ida e volta")
