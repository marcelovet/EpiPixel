extends TestCase
## Conjunto de réplicas: agregação, paralelo = sequencial (teste 8b) e cancelamento.

const SimTests := preload("res://tests/test_abm_sim.gd")


func _ensemble(n: int, t_max: float, overrides: Dictionary = {}) -> Ensemble:
	var rules := SimTests.rules_for("sir", overrides)
	var c := AbmConfig.new()
	c.seed = 4
	return Ensemble.new(rules, c, 0.1, t_max, PackedFloat64Array([SimTests.expected_contacts(rules.n_agents, c)]), n)


func test_percentile() -> void:
	var v := PackedFloat64Array([1.0, 2.0, 3.0, 4.0, 5.0])
	assert_near(Ensemble.percentile(v, 0.0), 1.0, 1e-12, "mínimo")
	assert_near(Ensemble.percentile(v, 1.0), 5.0, 1e-12, "máximo")
	assert_near(Ensemble.percentile(v, 0.5), 3.0, 1e-12, "mediana")
	assert_near(Ensemble.percentile(v, 0.025), 1.1, 1e-12, "2,5% (interpolação linear)")
	assert_near(Ensemble.percentile(PackedFloat64Array([7.0]), 0.975), 7.0, 1e-12, "um valor")


func test_parallel_equals_sequential() -> void:
	var a := _ensemble(6, 40.0, {"N": 200})
	a.run_blocking()
	var b := _ensemble(6, 40.0, {"N": 200})
	b.start()
	b.wait()
	assert_true(b.is_done(), "terminou")
	assert_eq(b.progress(), 1.0, "progresso completo")
	assert_eq(a.result["mean"], b.result["mean"], "médias idênticas")
	assert_eq(a.result["lo"], b.result["lo"], "faixas idênticas")
	assert_eq(a.result["r0_emergent"], b.result["r0_emergent"], "R₀ emergente idêntico")
	assert_eq(a.result["n"], 6, "número de réplicas")
	assert_eq(a.result["t"].size(), a.result["mean"][0].size(), "grade e séries do mesmo tamanho")
	var s0 := Ensemble.replica_seed(4, 0)
	assert_true(s0 != Ensemble.replica_seed(4, 1) and s0 != Ensemble.replica_seed(5, 0), "seeds distintas")


func test_aggregate_bounds() -> void:
	var e := _ensemble(8, 60.0, {"N": 300})
	e.run_blocking()
	var ok := true
	for ci in 3:
		for k in e.result["t"].size():
			ok = ok and e.result["lo"][ci][k] <= e.result["mean"][ci][k] + 1e-9
			ok = ok and e.result["mean"][ci][k] <= e.result["hi"][ci][k] + 1e-9
	assert_true(ok, "lo ≤ média ≤ hi")
	assert_eq(e.result["peaks"].size(), 8, "um pico por réplica")


func test_cancel_and_wait() -> void:
	var e := _ensemble(48, 200.0)
	var start := Time.get_ticks_msec()
	e.start()
	e.cancel()
	e.wait()
	assert_true(e.is_done(), "terminou após cancelar")
	assert_true(e.result.is_empty(), "sem resultado quando cancelado")
	assert_true(Time.get_ticks_msec() - start < 3000, "cancelamento rápido")
