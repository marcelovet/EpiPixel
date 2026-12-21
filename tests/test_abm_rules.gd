extends TestCase
## Regras do ABM derivadas do modelo compilado.


func _rules(model_id: String, overrides: Dictionary = {}, density: bool = false) -> AbmRules:
	var def := ModelLoader.load_model("res://models/%s.json" % model_id)
	var params := def.param_defaults()
	params.merge(overrides, true)
	return AbmRules.new(CompiledModel.new(def, params, density))


func test_sir_rules() -> void:
	var r := _rules("sir", {"k_I": 3})
	assert_eq(r.error, "", "sem erro")
	assert_eq(r.n_agents, 1000, "N agentes")
	assert_eq(r.compartments, 3, "compartimentos")
	assert_eq(r.contact_dest[0], PackedInt32Array([1]), "S → I por contato")
	assert_near(r.contact_rate[0][0], 0.3, 1e-12, "taxa de contato β")
	assert_near(r.contact_unit_rate[0][0], 1.0, 1e-12, "taxa unitária (β = 1)")
	assert_eq(r.clock_dest[1], PackedInt32Array([2]), "I → R por relógio")
	assert_near(r.clock_rate[1][0], 0.1, 1e-12, "γ")
	assert_eq(r.clock_k[1][0], 3, "Erlang k_I")
	assert_eq(r.clock_dest[0].size(), 0, "S sem relógio")
	assert_near(r.infectivity[1], 1.0, 1e-12, "κ de I")
	assert_eq(r.infected[1], 1, "I infectado")
	assert_eq(r.infected[0], 0, "S não infectado")
	assert_eq(r.seed_compartment, 1, "semente em I")
	assert_eq(r.c_factor, PackedFloat64Array([1.0]), "C em frequência")
	assert_eq(_rules("sir", {}, true).c_factor, PackedFloat64Array([1000.0]), "C em densidade")


func test_seir_erlang_on_latent() -> void:
	var r := _rules("seir", {"k_E": 3, "mu": 0.01})
	var e := 1
	var found := false
	for k in r.clock_dest[e].size():
		if r.clock_dest[e][k] == 2:
			found = true
			assert_eq(r.clock_k[e][k], 3, "k_E no relógio E → I")
		elif r.clock_dest[e][k] == AbmRules.DEATH:
			assert_eq(r.clock_k[e][k], 1, "morte exponencial em E")
	assert_true(found, "E → I por relógio")
	assert_eq(r.infected[e], 1, "E infectado")
	assert_near(r.infectivity[e], 0.0, 0.0, "E não infeccioso")


func test_sirv_rules() -> void:
	var aon := _rules("sirv_aon", {"nu": 0.01, "epsilon": 0.9})
	var v := 3
	assert_eq(aon.clock_dest[0], PackedInt32Array([v]), "S → V por relógio (aon)")
	assert_near(aon.clock_rate[0][0], 0.009, 1e-12, "ε·ν")
	assert_eq(aon.contact_dest[0], PackedInt32Array([1]), "S → I por contato (aon)")
	var leaky := _rules("sirv_leaky", {"epsilon": 0.9})
	assert_eq(leaky.contact_dest[v], PackedInt32Array([1]), "V → I por contato (leaky)")
	assert_near(leaky.contact_rate[v][0], 0.03, 1e-12, "β(1 − ε)")
	assert_near(leaky.contact_unit_rate[v][0], 0.1, 1e-12, "(1 − ε) com β = 1")


func test_vital_dynamics() -> void:
	var r := _rules("sirs", {"mu": 0.01})
	assert_eq(r.birth_compartment, 0, "nascimentos em S")
	for ci in r.compartments:
		assert_true(AbmRules.DEATH in r.clock_dest[ci], "morte em %d" % ci)
	assert_eq(_rules("sir").birth_compartment, 0, "compartimento de nascimento conhecido mesmo com μ = 0")


func test_initial_counts_sum_to_n() -> void:
	var r := _rules("sirv_aon", {"p0": 0.333, "epsilon": 0.9, "N": 997, "I0": 3})
	var counts := r.initial_counts()
	var total := 0
	for c in counts:
		total += c
	assert_eq(total, 997, "soma = N")
	assert_eq(counts[1], 3, "I₀")
	# V(0) = ε·p0·(N − I0) = 0,9·0,333·994 = 297,9 → 298
	assert_eq(counts[3], 298, "V(0) arredondado pelos maiores restos")
	var none := _rules("sir", {"I0": 0}).initial_counts()
	assert_eq(none[1], 0, "I₀ = 0")
	assert_eq(none[0], 1000, "todos suscetíveis")


func test_errors() -> void:
	assert_true(_rules("sir", {"N": 6000}).error != "", "N acima do limite")
	var def := ModelLoader.parse({
		"id": "x", "compartments": [{"id": "S"}, {"id": "I", "infected": true, "infectivity": 1.0}],
		"parameters": [{"id": "beta", "transmission": true, "default": 0.3}],
		"transitions": [{"from": "S", "to": "I", "type": "contact", "rate": "beta"},
			{"from": "*", "type": "death", "rate": "mu"}],
		"initial": {"seed": "I", "remainder": "S"}})
	var params := def.param_defaults()
	params["mu"] = 0.01
	var r := AbmRules.new(CompiledModel.new(def, params))
	assert_true(r.error != "", "mortes sem nascimento")
