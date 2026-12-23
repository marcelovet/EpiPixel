extends TestCase
## Comportamentos com lugares: confinamento e rotina diária (Fase 3b, critérios 5, 8, 10 e 14).

const SimTests := preload("res://tests/test_abm_sim.gd")
const HOME := WorldMap.Kind.HOME
const WORK := WorldMap.Kind.WORK


func _pens(cols: int, gap: float, capacity: int, rows: int = 1) -> WorldMap:
	var pitch := 1.0 + gap
	var map := WorldMap.parse({"id": "p", "width": cols * pitch, "height": rows * pitch, "radius": 1.5,
		"zones": [{"kind": "pen", "x": 0, "y": 0, "w": 1, "h": 1, "capacity": capacity,
			"repeat": {"cols": cols, "rows": rows, "dx": pitch, "dy": pitch}}]})
	assert_eq(map.error, "", "mapa de teste válido")
	return map


func _config(map: WorldMap, movement: AbmConfig.Movement, seed: int = 1) -> AbmConfig:
	var c := AbmConfig.new()
	c.set_map(map)
	c.movement = movement
	c.seed = seed
	return c


func _sim(c: AbmConfig, overrides: Dictionary, t_max: float = 10.0) -> AbmSim:
	return AbmSim.new(SimTests.rules_for("sir", overrides), c, 0.1, t_max, c.seed, PackedFloat64Array([10.0]))


func _village() -> WorldMap:
	return WorldMap.load_file("res://data/mapas/vila.json")


func test_confined_agents_stay_in_their_pen() -> void:
	var map := _pens(20, 2.0, 10)
	var c := _config(map, AbmConfig.Movement.CONFINED)
	c.speed = 20.0
	var sim := _sim(c, {"N": 200, "mu": 0.05})
	var start := PackedInt32Array()
	for i in sim.n:
		start.append(map.zone_at(sim.px[i], sim.py[i]))
	assert_true(not start.has(-1), "todos começam numa baia")
	for z in map.zone_count():
		assert_eq(start.count(z), 10, "10 por baia")
	var stayed := true
	var spread := 0.0
	while not sim.done():
		sim.step()
		for i in sim.n:
			stayed = stayed and map.zone_at(sim.px[i], sim.py[i]) == start[i]
			spread += absf(sim.px[i] - map.x0[start[i]] - 0.5)
	assert_true(stayed, "ninguém sai da baia, nem quem é reposto após morrer")
	assert_near(spread / (sim.n * sim.total_steps), 0.25, 0.01, "posição uniforme na baia (média de |x − ½| = ¼)")
	assert_true(sim.next_id > sim.n, "houve mortes")


## Critério 8: baias a mais de r uma da outra não se infectam.
func test_no_transmission_between_distant_pens() -> void:
	var map := _pens(20, 2.0, 10)
	var sim := _sim(_config(map, AbmConfig.Movement.CONFINED, 3), {"N": 200, "I0": 3, "beta": 1.0}, 60.0)
	var infected_pens := {}
	for i in sim.n:
		if sim.rules.infected[sim.comp[i]] == 1:
			infected_pens[map.zone_at(sim.px[i], sim.py[i])] = true
	sim.run()
	assert_true(sim.ev_t.size() > 5, "houve transmissão")
	for e in sim.ev_t.size():
		assert_true(infected_pens.has(map.zone_at(sim.ev_x[e], sim.ev_y[e])), "infecção fora das baias iniciais")


## Critério 5: muitas baias isoladas; cada uma com 1 caso segue a distribuição exata.
func test_isolated_pens_follow_the_exact_final_size() -> void:
	var n := 5
	var r0 := 3.0
	var pens := 200
	var exact: PackedFloat64Array = preload("res://tests/test_abm_substeps.gd").new()._final_size_distribution(n, r0)
	var observed := PackedFloat64Array()
	observed.resize(n)
	var used := 0
	for seed in 12:
		# r = 1,5 alcança a baia inteira (diagonal 1,41). λ = β·I/n: contatos = n.
		var c := _config(_pens(20, 2.0, n, 10), AbmConfig.Movement.CONFINED, 100 + seed)
		var rules := SimTests.rules_for("sir", {"N": n * pens, "I0": 100, "beta": 0.1 * r0})
		var sim := AbmSim.new(rules, c, 0.1, 150.0, c.seed, PackedFloat64Array([float(n)]))
		var index := PackedInt32Array()
		index.resize(pens)
		var pen_of := PackedInt32Array()
		for i in sim.n:
			pen_of.append(c.map.zone_at(sim.px[i], sim.py[i]))
			if rules.infected[sim.comp[i]] == 1:
				index[pen_of[i]] += 1
		sim.run()
		var cases := PackedInt32Array()
		cases.resize(pens)
		for i in sim.n:
			if sim.comp[i] != 0:
				cases[pen_of[i]] += 1
		for z in pens:
			if index[z] == 1:
				observed[cases[z] - 1] += 1.0
				used += 1
	var chi := 0.0
	for k in n:
		chi += (observed[k] - used * exact[k]) ** 2 / (used * exact[k])
	print("    %d baias de %d com 1 caso: χ² = %.1f (crítico 18,5)" % [used, n, chi])
	assert_true(used > 500, "baias suficientes")
	assert_true(chi < 18.47, "tamanho final por baia: χ² = %.1f" % chi)


func _routine(noise: float, seed: int = 5) -> AbmConfig:
	var c := _config(_village(), AbmConfig.Movement.ROUTINE, seed)
	var p := c.profile(0)
	p.work_start = 8.0
	p.work_end = 17.0
	p.schedule_sd = noise
	p.deviation = 0.0
	p.market_share = 0.0
	p.school_share = 0.0
	return c


## Critério 10: fração do dia no trabalho = (17 − 8)/24; sem ruído, todos trocam juntos.
func test_routine_time_shares_match_the_schedule() -> void:
	var c := _routine(1.5)
	var sim := _sim(c, {"N": 1000, "I0": 0}, 20.0)
	var at := {HOME: 0, WORK: 0}
	while not sim.done():
		sim.step()
		for i in sim.n:
			var k := c.map.kind[c.map.zone_at(sim.px[i], sim.py[i])]
			at[k] = at.get(k, 0) + 1
	var total := float(sim.n * sim.total_steps)
	assert_near(at[WORK] / total, 9.0 / 24.0, 0.02 * 9.0 / 24.0, "fração no trabalho")
	assert_near((at[HOME] + at[WORK]) / total, 1.0, 1e-12, "só casa e trabalho")
	var exact := _sim(_routine(0.0), {"N": 300, "I0": 0}, 3.0)
	while not exact.done():
		exact.step()
		var hour := fposmod(exact.t + 1e-9, 1.0) * 24.0
		var expected := WORK if hour >= 8.0 and hour < 17.0 else HOME
		for i in exact.n:
			var z := exact.config.map.zone_at(exact.px[i], exact.py[i])
			if exact.config.map.kind[z] != expected:
				assert_true(false, "às %.1f h, alguém em %s" % [hour, WorldMap.KIND_IDS[exact.config.map.kind[z]]])
				return
	assert_true(true, "todos trocam no mesmo passo")


func test_routine_market_school_and_deviation() -> void:
	var c := _routine(1.5)
	c.profile(0).school_share = 0.25
	c.profile(0).market_share = 0.5
	c.profile(0).market_hours = 3.0
	c.profile(0).deviation = 0.1
	var sim := _sim(c, {"N": 1000, "I0": 0}, 20.0)
	var at := {}
	while not sim.done():
		sim.step()
		for i in sim.n:
			var k := c.map.kind[c.map.zone_at(sim.px[i], sim.py[i])]
			at[k] = at.get(k, 0) + 1
	var total := float(sim.n * sim.total_steps)
	# Desvio (10% dos dias): destino sorteado entre as 207 zonas (200 casas, 5 trabalhos...).
	assert_rel(at[WorldMap.Kind.SCHOOL] / total, 0.9 * 0.25 * 9.0 / 24.0, 0.06, "escola")
	assert_rel(at[WORK] / total, (0.9 * 0.75 + 0.1 * 5.0 / 207.0) * 9.0 / 24.0, 0.04, "trabalho")
	assert_rel(at[WorldMap.Kind.MARKET] / total, 0.5 * 3.0 / 24.0, 0.05, "mercado depois do trabalho")


## Critério 14: a ocupação de cada casa não deriva com nascimentos e mortes.
func test_homes_keep_their_residents_with_vital_dynamics() -> void:
	var c := _routine(0.0)
	var sim := _sim(c, {"N": 1000, "I0": 0, "mu": 0.5}, 20.0)
	var before := _home_occupancy(sim)
	sim.run()
	assert_true(sim.next_id > 5 * sim.n, "a população se renovou")
	assert_eq(_home_occupancy(sim), before, "mesma ocupação à meia-noite")


func _home_occupancy(sim: AbmSim) -> PackedInt32Array:
	var out := PackedInt32Array()
	out.resize(sim.config.map.zone_count())
	for i in sim.n:
		out[sim.config.map.zone_at(sim.px[i], sim.py[i])] += 1
	return out


func test_behaviors_that_need_a_map_say_so() -> void:
	var rules := SimTests.rules_for("sir", {"N": 100})
	var c := AbmConfig.new()
	assert_eq(MovementBehavior.problem(c, rules), "", "campo aberto: passeio aleatório serve")
	c.movement = AbmConfig.Movement.ROUTINE
	assert_true(MovementBehavior.problem(c, rules) != "", "rotina sem mapa")
	c.set_map(_pens(3, 1.0, 5))
	assert_true(MovementBehavior.problem(c, rules) != "", "rotina num mapa sem casas")
	c.movement = AbmConfig.Movement.CONFINED
	assert_eq(MovementBehavior.problem(c, rules), "", "confinado num mapa com baias")
	c.set_map(null)
	assert_eq([c.world_w, c.world_h, c.radius], [32.0, 18.0, 2.0], "sem mapa, o campo aberto padrão")
