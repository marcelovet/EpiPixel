extends TestCase
## Calibração (c̄) e métricas do ABM.

const SimTests := preload("res://tests/test_abm_sim.gd")


func _config(movement: AbmConfig.Movement, kernel := AbmConfig.Kernel.STEP) -> AbmConfig:
	var c := AbmConfig.new()
	c.movement = movement
	c.kernel = kernel
	return c


func test_calibration_matches_rectangle_formula() -> void:
	var rules := SimTests.rules_for("sir")
	for movement in [AbmConfig.Movement.WELL_MIXED, AbmConfig.Movement.RANDOM_WALK]:
		var c := _config(movement)
		var expected := SimTests.expected_contacts(1000, c)
		var measured := AbmCalibration.measure(rules, c, 0.1, 17)[0]
		assert_rel(measured, expected, 0.03, "c̄ medido × fórmula do retângulo (movimento %d)" % movement)
	var step := AbmCalibration.measure(rules, _config(AbmConfig.Movement.WELL_MIXED), 0.1, 17)[0]
	var tri := AbmCalibration.measure(rules, _config(AbmConfig.Movement.WELL_MIXED, AbmConfig.Kernel.TRIANGULAR), 0.1, 17)[0]
	assert_true(tri > 0.25 * step and tri < 0.45 * step, "triangular ≈ 1/3 do degrau (%s / %s)" % [tri, step])
	var a := AbmCalibration.measure(rules, _config(AbmConfig.Movement.RANDOM_WALK), 0.1, 5)[0]
	var b := AbmCalibration.measure(rules, _config(AbmConfig.Movement.RANDOM_WALK), 0.1, 5)[0]
	assert_eq(a, b, "calibração reprodutível")


func test_calibration_large_radius_and_tiny_population() -> void:
	var c := _config(AbmConfig.Movement.RANDOM_WALK)
	c.radius = 50.0
	var rules := SimTests.rules_for("sir", {"N": 200})
	assert_near(AbmCalibration.measure(rules, c, 0.1, 1)[0], 199.0, 1e-9, "raio maior que o mapa: todos são vizinhos")
	assert_eq(AbmCalibration.measure(SimTests.rules_for("sir", {"N": 1, "I0": 0}), c, 0.1, 1)[0], 0.0, "um agente: c̄ = 0")


func _synthetic_sim() -> AbmSim:
	var sim := AbmSim.new(SimTests.rules_for("sir", {"N": 50, "I0": 2}), AbmConfig.new(), 0.5, 10.0, 1, PackedFloat64Array([5.0]))
	sim.index_ids = PackedInt32Array([0, 1])
	sim.ev_t = PackedFloat64Array([2.5, 2.7, 3.2, 5.1])
	sim.ev_infectee = PackedInt32Array([10, 12, 11, 13])
	sim.ev_infector = PackedInt32Array([0, 1, 0, 10])
	sim.case_agent = PackedInt32Array([0, 1, 10, 12, 11, 13])
	sim.case_t = PackedFloat64Array([0.0, 0.0, 2.5, 2.7, 3.2, 5.1])
	sim.case_source = PackedInt32Array([-1, -1, 0, 1, 0, 2])
	sim.recorder.t = PackedFloat64Array([0.0, 2.5, 3.0, 4.0, 5.5])
	return sim


func test_emergent_r0_and_cohort_rt() -> void:
	var sim := _synthetic_sim()
	assert_near(AbmMetrics.emergent_r0(sim), 1.5, 1e-12, "R₀ emergente = casos secundários dos iniciais")
	var rt := AbmMetrics.cohort_rt(sim)
	assert_eq(rt.size(), 5, "uma entrada por ponto da grade")
	assert_near(rt[0], 1.5, 1e-12, "coorte do dia 0")
	assert_near(rt[1], 0.5, 1e-12, "coorte do dia 2")
	assert_near(rt[2], 0.0, 1e-12, "coorte do dia 3")
	assert_true(is_nan(rt[3]), "dia sem infectados → NAN")
	assert_near(rt[4], 0.0, 1e-12, "coorte do dia 5")
	sim.index_ids = PackedInt32Array()
	assert_true(is_nan(AbmMetrics.emergent_r0(sim)), "sem casos iniciais → NAN")


## Quem se reinfecta transmite em cada infecção; as transmissões de uma não contam na outra.
func test_secondary_cases_belong_to_the_infection_not_the_individual() -> void:
	var sim := _synthetic_sim()
	# O caso inicial 0 se reinfecta no dia 3,2 (linha 4) e, nessa segunda vez, transmite ao 13.
	sim.ev_infectee[2] = 0
	sim.ev_infector[2] = 1
	sim.ev_infector[3] = 0
	sim.case_agent[4] = 0
	sim.case_source = PackedInt32Array([-1, -1, 0, 1, 1, 4])
	assert_near(AbmMetrics.emergent_r0(sim), 1.5, 1e-12, "só as transmissões da primeira infecção dos iniciais")
	var rt := AbmMetrics.cohort_rt(sim)
	assert_near(rt[0], 1.5, 1e-12, "coorte do dia 0")
	assert_near(rt[2], 1.0, 1e-12, "a reinfecção do dia 3 gerou um caso")


func test_each_infection_causes_one_at_the_sis_equilibrium() -> void:
	var rules := SimTests.rules_for("sis")
	var c := _config(AbmConfig.Movement.WELL_MIXED)
	var c_bar := AbmCalibration.measure(rules, c, 0.1, 7)
	var sim := AbmSim.new(rules, c, 0.1, 200.0, 7, c_bar)
	sim.run()
	var rt := AbmMetrics.cohort_rt(sim)
	var sum := 0.0
	var days := 0
	for i in rt.size():
		if sim.recorder.t[i] >= 60.0 and sim.recorder.t[i] <= 140.0 and not is_nan(rt[i]):
			sum += rt[i]
			days += 1
	assert_near(sum / days, 1.0, 0.1, "Rₜ de coorte no equilíbrio")
	assert_true(AbmMetrics.emergent_r0(sim) < 8.0, "R₀ emergente não soma as reinfecções (%s)" % AbmMetrics.emergent_r0(sim))


func test_early_extinction_and_peak() -> void:
	var sim := _synthetic_sim()
	sim.counts = PackedInt32Array([44, 0, 6])
	# 2 iniciais + 4 infecções = 6 casos = 12% de N.
	assert_true(not AbmMetrics.early_extinct(sim), "extinta após 12% de N não é precoce (limiar 5%)")
	assert_true(AbmMetrics.early_extinct(sim, 0.2), "extinta antes de 20% de N")
	sim.counts = PackedInt32Array([45, 1, 4])
	assert_true(not AbmMetrics.early_extinct(sim), "ainda há infectados")
	var t := PackedFloat64Array([0.0, 1.0, 2.0, 3.0])
	var series := PackedFloat64Array([1.0, 5.0, 3.0, 2.0])
	assert_eq(AbmMetrics.peak(series, t), Vector2(1.0, 5.0), "pico (tempo, valor)")
