extends TestCase
## Populações multiespécie (data/populacoes/*.json).


func _sir() -> ModelDefinition:
	return ModelLoader.load_model("res://models/sir.json")


func _two(waifw: Array = [[0.3, 0.1], [0.05, 0.2]]) -> Dictionary:
	return {
		"id": "p", "name": "POP_X", "description": "POP_X_DESC",
		"species": [
			{"id": "a", "name": "SPECIES_A", "params": {"N": 300, "I0": 2, "gamma": 0.2}},
			{"id": "b", "name": "SPECIES_B", "params": {"N": 700, "I0": 0}},
		],
		"waifw": waifw,
	}


func test_example_files_load_and_fit_every_model() -> void:
	var files := Population.list_files()
	assert_true(files.size() >= 2, "exemplos em data/populacoes")
	for path in files:
		var pop := Population.load_file(path)
		assert_eq(pop.error, "", "erro em " + path)
		assert_true(pop.count() >= 2, "várias espécies em " + path)
		for mpath in ModelLoader.list_models():
			assert_eq(pop.validate_for(ModelLoader.load_model(mpath)), "", "%s com %s" % [path, mpath])


func test_parse_reads_species_and_waifw() -> void:
	var pop := Population.parse(_two())
	assert_eq(pop.error, "")
	assert_eq(pop.species_ids, PackedStringArray(["a", "b"]))
	assert_eq(float(pop.species_params[0]["N"]), 300.0)
	assert_eq(float(pop.species_params[0]["gamma"]), 0.2)
	assert_near(pop.beta(0, 1), 0.1, 1e-12, "linha = quem se infecta, coluna = fonte")
	assert_near(pop.beta(1, 0), 0.05, 1e-12)
	pop.set_beta(1, 0, 0.4)
	assert_near(pop.beta(1, 0), 0.4, 1e-12)


func test_copy_is_independent() -> void:
	var pop := Population.parse(_two())
	var c := pop.copy()
	c.set_beta(0, 0, 9.0)
	c.species_params[0]["N"] = 5
	assert_near(pop.beta(0, 0), 0.3, 1e-12)
	assert_eq(float(pop.species_params[0]["N"]), 300.0)


func test_non_square_waifw_is_an_error() -> void:
	assert_true(Population.parse(_two([[0.3, 0.1]])).error != "", "uma linha para duas espécies")
	assert_true(Population.parse(_two([[0.3], [0.1]])).error != "", "uma coluna para duas espécies")
	assert_true(Population.parse(_two([[0.3, -0.1], [0.0, 0.2]])).error != "", "β negativo")


func test_species_without_n_is_an_error() -> void:
	var d := _two()
	d["species"][1]["params"].erase("N")
	assert_true(Population.parse(d).error != "")


func test_transmission_override_is_rejected_for_model() -> void:
	var d := _two()
	d["species"][0]["params"]["beta"] = 0.9
	var pop := Population.parse(d)
	assert_eq(pop.error, "")
	assert_true(pop.validate_for(_sir()) != "", "β vem da WAIFW, não da espécie")


func test_unknown_parameters_are_ignored_by_model() -> void:
	var d := _two()
	d["species"][0]["params"]["sigma"] = 0.5
	var pop := Population.parse(d)
	assert_eq(pop.validate_for(_sir()), "", "σ não existe no SIR: ignorado")
	var vals := pop.values_for(_sir(), 0, {"beta": 0.3, "gamma": 0.1, "N": 1000, "I0": 5, "t_max": 50})
	assert_false_has(vals, "sigma")
	assert_eq(float(vals["gamma"]), 0.2, "sobrescrito pela espécie")
	assert_eq(float(vals["t_max"]), 50.0, "parâmetros de simulação são globais")


func assert_false_has(d: Dictionary, key: String) -> void:
	assert_true(not d.has(key), "não deveria ter " + key)
