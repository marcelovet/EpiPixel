extends TestCase
## Onde ocorrem as infecções (Fase 3b, critérios 7 e 9).

const SimTests := preload("res://tests/test_abm_sim.gd")


## Critério 7: com S quase constante, fração por lugar ∝ tempo no lugar × contatos lá.
func test_share_by_place_follows_time_and_density() -> void:
	var c := AbmConfig.new()
	c.set_map(WorldMap.parse({"id": "two", "width": 40, "height": 10, "radius": 1, "zones": [
		{"kind": "home", "x": 0, "y": 0, "w": 10, "h": 10, "capacity": 1},
		{"kind": "work", "x": 20, "y": 0, "w": 20, "h": 10, "capacity": 1}]}))
	c.movement = AbmConfig.Movement.ROUTINE
	var p := c.profile(0)
	p.schedule_sd = 0.0
	p.deviation = 0.0
	p.market_share = 0.0
	var rules := SimTests.rules_for("sir", {"N": 1000, "I0": 300, "beta": 0.05, "gamma": 0.005})
	var contacts := AbmCalibration.measure(rules, c, 0.1, 1)
	var totals := PackedFloat64Array()
	totals.resize(WorldMap.KIND_IDS.size() + 1)
	for seed in 150:
		var sim := AbmSim.new(rules, c, 0.1, 1.0, seed, contacts)
		sim.run()
		var places := AbmMetrics.infections_by_place(sim)
		for k in totals.size():
			totals[k] += places[k]
	var home := 0.6 * ContactBasis.pair_probability(10, 10, 1, c.kernel)
	var work := 0.4 * ContactBasis.pair_probability(20, 10, 1, c.kernel)
	var expected := home / (home + work)
	var n := totals[WorldMap.Kind.HOME] + totals[WorldMap.Kind.WORK]
	var observed := totals[WorldMap.Kind.HOME] / n
	print("    em casa: %.3f; esperado %.3f (%d infecções)" % [observed, expected, int(n)])
	assert_near(observed, expected, 3.0 * sqrt(expected * (1.0 - expected) / n), "fração em casa")
	assert_near(totals[WorldMap.KIND_IDS.size()], 0.0, 0.0, "nenhuma fora dos lugares")


## Critério 9: metade do Δt não muda o pico nem os lugares da transmissão.
func test_half_time_step_keeps_peaks_and_places() -> void:
	var peaks: Array[Vector3] = []
	var homes: Array[Vector2] = []
	for dt: float in [0.1, 0.05]:
		var c := AbmConfig.new()
		c.set_map(WorldMap.load_file("res://data/mapas/vila.json"))
		c.movement = AbmConfig.Movement.ROUTINE
		c.seed = 12
		var rules := SimTests.rules_for("sir", {"N": 600, "I0": 20})
		var e := Ensemble.new(rules, c, dt, 90.0, AbmCalibration.measure(rules, c, dt, 12), 240)
		e.start()
		e.wait()
		peaks.append(IndicatorsPanel._mean_ci(e.result["peaks"]))
		var places: PackedFloat64Array = e.result["places"]
		var total := 0.0
		for v in places:
			total += v
		homes.append(Vector2(places[WorldMap.Kind.HOME] / total, total))
	var se := sqrt((peaks[0].z - peaks[0].x) ** 2 + (peaks[1].z - peaks[1].x) ** 2) / 1.96
	var share_se := sqrt(homes[0].x * (1.0 - homes[0].x) * (1.0 / homes[0].y + 1.0 / homes[1].y))
	print("    Δt 0,1 e 0,05: picos %.1f e %.1f (EP %.1f); em casa %.4f e %.4f (EP %.4f)" % [peaks[0].x, peaks[1].x, se,
		homes[0].x, homes[1].x, share_se])
	assert_near(peaks[1].x, peaks[0].x, 0.01 * peaks[0].x + 2.0 * se, "média dos picos")
	assert_near(homes[1].x, homes[0].x, 0.01 + 2.0 * share_se, "fração em casa")


func test_open_field_has_no_places() -> void:
	var rules := SimTests.rules_for("sir", {"N": 200})
	var c := AbmConfig.new()
	var sim := AbmSim.new(rules, c, 0.1, 20.0, 1, PackedFloat64Array([4.0]))
	sim.run()
	assert_true(AbmMetrics.infections_by_place(sim).is_empty())
	var e := Ensemble.new(rules, c, 0.1, 20.0, PackedFloat64Array([4.0]), 2)
	e.start()
	e.wait()
	assert_true(not e.result.has("places"))
