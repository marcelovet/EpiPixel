extends TestCase
## Comportamentos animais: rebanho, território e fauna noturna (Fase 3b, critérios 7 e 11–13).

const SimTests := preload("res://tests/test_abm_sim.gd")
const Move := AbmConfig.Movement


func _map(zones: Array, width: float = 60.0, height: float = 30.0) -> WorldMap:
	var m := WorldMap.parse({"id": "m", "width": width, "height": height, "radius": 1, "zones": zones})
	assert_eq(m.error, "")
	return m


func _sim(c: AbmConfig, n: int, days: float, seed: int = 3) -> AbmSim:
	return AbmSim.new(SimTests.rules_for("sir", {"N": n, "I0": 0}), c, 0.1, days, seed, PackedFloat64Array([10.0]))


## Distância média ao vizinho mais próximo.
func _nearest(sim: AbmSim) -> float:
	var total := 0.0
	for i in sim.n:
		var best := INF
		for j in sim.n:
			if j != i:
				best = minf(best, Vector2(sim.px[i] - sim.px[j], sim.py[i] - sim.py[j]).length())
		total += best
	return total / sim.n


## Critério 12: agrupado (mais perto que ao acaso) e sempre no pasto; sem os três pesos,
## a distância é a de pontos ao acaso, 1/(2·√densidade).
func test_herd_gathers_inside_the_pasture() -> void:
	var c := AbmConfig.new()
	c.set_map(_map([{"kind": "pasture", "x": 5, "y": 5, "w": 40, "h": 20, "capacity": 100}]))
	c.movement = Move.HERD
	c.speed = 3.0
	var random := 0.5 / sqrt(200.0 / 800.0)
	var herd := _sim(c, 200, 20.0)
	var inside := true
	while not herd.done():
		herd.step()
		for i in herd.n:
			inside = inside and c.map.zone_at(herd.px[i], herd.py[i]) == 0
	assert_true(inside, "ninguém sai do pasto")
	var together := _nearest(herd)
	print("    vizinho mais próximo: rebanho %.2f; ao acaso %.2f" % [together, random])
	assert_true(together < 0.8 * random, "rebanho agrupado")
	var p := c.profile(0)
	p.cohesion = 0.0
	p.alignment = 0.0
	p.separation = 0.0
	var loose := _sim(c, 200, 20.0)
	loose.run()
	assert_rel(_nearest(loose), random, 0.12, "sem interação, ao acaso")


## O rebanho começa já formado: os contatos do início são os do regime.
func test_herd_starts_settled() -> void:
	var c := AbmConfig.new()
	c.set_map(_map([{"kind": "pasture", "x": 5, "y": 5, "w": 40, "h": 20, "capacity": 100}]))
	c.movement = Move.HERD
	c.speed = 3.0
	var early := 0.0
	var late := 0.0
	for seed in 12:
		var sim := _sim(c, 200, 60.0, seed)
		early += _nearest(sim) / 12.0
		sim.run()
		late += _nearest(sim) / 12.0
	assert_rel(early, late, 0.1, "vizinho mais próximo em t = 0 e t = 60")


## Critério 11: sem saídas, cada coordenada é Normal(centro, σ): E[d²] = 2σ².
func test_territory_has_the_stationary_spread() -> void:
	var c := AbmConfig.new()
	c.world_w = 4000.0
	c.world_h = 4000.0
	c.radius = 40.0
	c.movement = Move.TERRITORY
	c.speed = 6.0
	var p := c.profile(0)
	p.home_range = 3.0
	p.trip_rate = 0.0
	var sim := _sim(c, 400, 60.0)
	var mover: Territory = sim.movers[0]
	var squares := 0.0
	var far := 0
	while not sim.done():
		sim.step()
		for i in sim.n:
			var d2 := (sim.px[i] - mover.center_x[i]) ** 2 + (sim.py[i] - mover.center_y[i]) ** 2
			squares += d2
			far += 1 if d2 > 9.0 * 2.0 * log(2.0) else 0
	var total := float(sim.n * sim.total_steps)
	assert_rel(squares / total, 18.0, 0.03, "E[d²] = 2σ²")
	assert_near(far / total, 0.5, 0.01, "metade do tempo além da mediana de Rayleigh")


## Fração do tempo em saídas: início e fim ao acaso, com taxas r e 1/duração.
func test_territory_trips() -> void:
	var c := AbmConfig.new()
	c.world_w = 4000.0
	c.world_h = 4000.0
	c.radius = 40.0
	c.movement = Move.TERRITORY
	var p := c.profile(0)
	p.trip_rate = 0.2
	p.trip_days = 1.0
	var sim := _sim(c, 500, 80.0)
	var mover: Territory = sim.movers[0]
	var away := 0
	while not sim.done():
		sim.step()
		for i in sim.n:
			away += 1 if Vector2(sim.px[i] - mover.center_x[i], sim.py[i] - mover.center_y[i]).length() > 12.0 * p.home_range else 0
	var start := 1.0 - exp(-0.02)
	var finish := 1.0 - exp(-0.1)
	assert_rel(away / float(sim.n * sim.total_steps), start / (start + finish), 0.06, "fração do tempo em saídas")


func _wild() -> AbmConfig:
	var c := AbmConfig.new()
	c.set_map(_map([{"kind": "refuge", "x": 50, "y": 5, "w": 8, "h": 20, "capacity": 50, "species": ["wild"]},
		{"kind": "pasture", "x": 2, "y": 2, "w": 44, "h": 26, "capacity": 50, "species": ["cattle"]}]))
	c.profiles[0].movement = Move.NOCTURNAL
	c.profiles[0].night_range = 15.0
	c.profiles.append(AbmProfile.new())
	c.profiles[1].movement = Move.HERD
	return c


func _wild_model(overrides: Dictionary = {}) -> CompiledModel:
	var pop := Population.parse({"id": "p", "species": [
		{"id": "wild", "params": {"N": 200, "I0": 100}}, {"id": "cattle", "params": {"N": 300, "I0": 0}}],
		"waifw": [[0.05, 0.0], [0.6, 0.0]]})
	var def := ModelLoader.load_model("res://models/sir.json")
	var p := def.param_defaults()
	p.merge(overrides, true)
	return CompiledModel.new(def, p, false, pop)


## Critérios 7 e 13: de dia, todos no refúgio; transbordamento só à noite.
func test_nocturnal_wildlife_and_spillover_at_night() -> void:
	var c := _wild()
	var rules := AbmRules.new(_wild_model())
	assert_eq(MovementBehavior.problem(c, rules), "")
	var sim := AbmSim.new(rules, c, 0.1, 30.0, 2, PackedFloat64Array([5.0, 1.0, 1.0, 5.0]))
	var by_day := true
	var out_at_night := 0
	while not sim.done():
		sim.step()
		var hour := fposmod(sim.t + 1e-9, 1.0) * 24.0
		var night := hour >= 19.0 or hour < 5.0
		for i in sim.members[0]:
			var home := c.map.zone_at(sim.px[i], sim.py[i]) == 0
			by_day = by_day and (night or home)
			out_at_night += 1 if night and not home else 0
	assert_true(by_day, "ninguém fora do refúgio de dia")
	assert_true(out_at_night > 1000, "circulam à noite")
	var spillover := 0
	for e in sim.ev_t.size():
		if sim.ev_species[e] == 1:
			spillover += 1
			var hour := fposmod(sim.ev_t[e] + 1e-9, 1.0) * 24.0
			assert_true(hour >= 19.0 or hour < 5.0, "transbordamento às %.1f h" % hour)
	assert_true(spillover > 20, "houve transbordamento (%d)" % spillover)


## Critérios 3 e 4 no modo misto, com duas espécies: incidência do 1º dia por par.
func test_mixed_rule_incidence_with_two_species() -> void:
	var c := _wild()
	c.contact_rule = AbmConfig.ContactRule.MIXED
	var typed := _wild_model({"gamma": 0.005})
	var contacts := AbmCalibration.measure(AbmRules.new(typed), c, 0.1, 4)
	var model := ContactBasis.equivalent_model(typed, ContactBasis.factors(AbmRules.new(typed), c, contacts))
	assert_true(model.population.beta(1, 0) < 0.5 * typed.population.beta(1, 0), "a separação reduz β")
	var rules := AbmRules.new(model)
	var ode := OdeRK4.integrate(model, 1.0, 0.1)
	var expected := [100.0 - ode.totals[0][10], 300.0 - ode.totals[3][10]]
	var counts: Array[PackedFloat64Array] = [PackedFloat64Array(), PackedFloat64Array()]
	for seed in 250:
		var sim := AbmSim.new(rules, c, 0.1, 1.0, seed, contacts)
		sim.run()
		for g in 2:
			counts[g].append(sim.ev_species.count(g))
	for g in 2:
		var ci := IndicatorsPanel._mean_ci(counts[g])
		var se := (ci.z - ci.x) / 1.96
		print("    espécie %d: %.2f ± %.2f infecções no 1º dia; EDO %.2f" % [g, ci.x, se, expected[g]])
		assert_near(ci.x, expected[g], 3.0 * se + 0.02 * expected[g], "espécie %d" % g)
