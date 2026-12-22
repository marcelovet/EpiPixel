extends TestCase
## Subdivisão do passo do ABM (revisão A12) e tamanho final exato num grupo fechado
## (docs/revisao/06-treplica.md, §5, critério 1).

const SimTests := preload("res://tests/test_abm_sim.gd")


func _config(seed: int) -> AbmConfig:
	var c := AbmConfig.new()
	c.movement = AbmConfig.Movement.WELL_MIXED
	c.seed = seed
	return c


func _sim(id: String, overrides: Dictionary, dt: float) -> AbmSim:
	return AbmSim.new(SimTests.rules_for(id, overrides), _config(1), dt, 10.0, 1, PackedFloat64Array([20.0]))


## Taxa mais rápida × subpasso ≤ 0,05; nos padrões, um passo só.
func test_substeps_follow_the_fastest_rate() -> void:
	assert_eq(_sim("sir", {}, 0.1).substeps, 1, "padrão: β·Δt = 0,03")
	assert_eq(_sim("seir", {}, 0.1).substeps, 1, "SEIR padrão")
	assert_eq(_sim("sir", {"beta": 2.0, "gamma": 1.0}, 0.1).substeps, 4, "β = 2")
	assert_eq(_sim("seir", {"sigma": 1.0}, 0.1).substeps, 2, "σ manda quando é a mais rápida")
	assert_eq(_sim("sir", {}, 1.0).substeps, 6, "Δt grande")
	var dense := AbmRules.new(CompiledModel.new(ModelLoader.load_model("res://models/sir.json"),
		{"N": 1000, "I0": 5, "beta": 0.002, "gamma": 0.1, "k_I": 1}, true))
	assert_eq(AbmSim.new(dense, _config(1), 0.1, 10.0, 1, PackedFloat64Array([20.0])).substeps, 4, "densidade: β·N = 2")


## Os subpassos não mudam a grade registrada nem o relógio.
func test_substeps_keep_the_recorded_grid() -> void:
	var sim := _sim("sir", {"beta": 2.0, "gamma": 1.0}, 0.5)
	assert_eq(sim.substeps, 20)
	sim.substep()
	assert_near(sim.t, 0.025, 1e-12, "t avança um subpasso")
	assert_eq(sim.recorder.t.size(), 1, "nada registrado no meio do passo")
	sim.run()
	assert_eq(sim.recorder.t.size(), 21, "um ponto por passo")
	assert_near(sim.recorder.t[20], 10.0, 1e-9)


## A12: no limite dos controles (β = 2, γ = 1), com Δt de 0,1 e de 0,5 dia. Sem subdivisão,
## o pico esperado ficava a −1,5% e −26% (docs/revisao/06-treplica.md).
func test_no_bias_at_the_limit_of_the_controls() -> void:
	for dt: float in [0.1, 0.5]:
		var rules := SimTests.rules_for("sir", {"beta": 2.0, "gamma": 1.0, "I0": 20})
		var c := _config(404)
		var e := Ensemble.new(rules, c, dt, 20.0, PackedFloat64Array([SimTests.expected_contacts(1000, c)]), 800)
		e.reference_runs = 4000
		e.start()
		e.wait()
		var abm := IndicatorsPanel._mean_ci(e.result["peaks"])
		var ref := IndicatorsPanel._mean_ci(e.result["reference"]["peaks"])
		var se := sqrt((abm.z - abm.x) ** 2 + (ref.z - ref.x) ** 2) / 1.96
		print("    β = 2, γ = 1, Δt = %.1f: ABM %.1f; referência %.1f (%+.2f%% ± %.2f%%)" % [dt, abm.x, ref.x,
			100.0 * (abm.x / ref.x - 1.0), 100.0 * se / ref.x])
		assert_near(abm.x, ref.x, 0.005 * ref.x + 2.0 * se, "Δt = %s" % dt)


## Todos ao alcance de todos: a mistura é homogênea dentro do grupo, e o número de
## infectados segue a distribuição exata do SIR estocástico. Não depende da calibração.
func test_exact_final_size_in_a_closed_group() -> void:
	for case in [[5, 1.5], [5, 3.0], [10, 3.0]]:
		var n: int = case[0]
		var r0: float = case[1]
		var exact := _final_size_distribution(n, r0)
		var chi := _chi_square(n, r0, float(n), exact)
		var critical: float = {5: 18.47, 10: 27.88}[n]  # qui-quadrado, p = 0,001, n − 1 graus
		print("    grupo de %d, R₀ = %.1f: χ² = %.1f (crítico %.1f)" % [n, r0, chi, critical])
		assert_true(chi < critical, "grupo de %d, R₀ = %s: χ² = %.1f" % [n, r0, chi])
	# O teste tem poder: contar n − 1 contatos em vez de n dá R₀ 25% maior e é acusado.
	assert_true(_chi_square(5, 3.0, 4.0, _final_size_distribution(5, 3.0)) > 18.47, "detecta erro nos contatos")


func _chi_square(n: int, r0: float, contacts: float, exact: PackedFloat64Array) -> float:
	var rules := SimTests.rules_for("sir", {"N": n, "I0": 1, "beta": 0.1 * r0, "gamma": 0.1})
	var c := _config(55 + n)
	c.world_w = 1.0
	c.world_h = 1.0
	c.radius = 2.0
	var runs := 4000
	var e := Ensemble.new(rules, c, 0.1, 150.0, PackedFloat64Array([contacts]), runs)
	e.start()
	e.wait()
	var observed := PackedFloat64Array()
	observed.resize(n)
	for run in e._runs:
		var susceptible: PackedFloat64Array = run["totals"][0]
		observed[n - 1 - int(susceptible[susceptible.size() - 1])] += 1.0
	var chi := 0.0
	for k in n:
		chi += (observed[k] - runs * exact[k]) ** 2 / (runs * exact[k])
	return chi


## P(k novos infectados), k = 0..n−1, com 1 caso inicial: na cadeia de eventos, o próximo é
## infecção com probabilidade R₀·s/(R₀·s + n).
func _final_size_distribution(n: int, r0: float) -> PackedFloat64Array:
	var out := PackedFloat64Array()
	out.resize(n)
	var states := {Vector2i(n - 1, 1): 1.0}
	while not states.is_empty():
		var next := {}
		for state: Vector2i in states:
			var p: float = states[state]
			if state.y == 0:
				out[n - 1 - state.x] += p
				continue
			var infection := r0 * state.x / (r0 * state.x + n)
			if state.x > 0:
				var a := Vector2i(state.x - 1, state.y + 1)
				next[a] = next.get(a, 0.0) + p * infection
			var b := Vector2i(state.x, state.y - 1)
			next[b] = next.get(b, 0.0) + p * (1.0 - infection)
		states = next
	return out
