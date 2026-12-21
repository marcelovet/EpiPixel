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
