extends TestCase
## Carregamento e validação das definições de modelo (JSON).

const EXPECTED_MODELS := ["seir", "sir", "sird", "sirs", "sirv_aon", "sirv_leaky", "sis"]


func _minimal() -> Dictionary:
	return {
		"id": "x", "name": "MODEL_SIR_NAME", "description": "MODEL_SIR_DESC",
		"compartments": [
			{"id": "S", "name": "COMP_S", "color": "#6abe30", "shape": "circle"},
			{"id": "I", "name": "COMP_I", "color": "#d95763", "shape": "triangle",
				"infected": true, "infectivity": 1.0},
			{"id": "R", "name": "COMP_R", "color": "#639bff", "shape": "square"},
		],
		"parameters": [
			{"id": "beta", "name": "PARAM_BETA", "symbol": "β", "unit": "UNIT_PER_DAY",
				"min": 0.0, "max": 2.0, "default": 0.3, "step": 0.01, "description": "PARAM_BETA_DESC"},
			{"id": "gamma", "name": "PARAM_GAMMA", "symbol": "γ", "unit": "UNIT_PER_DAY",
				"min": 0.0, "max": 1.0, "default": 0.1, "step": 0.01, "description": "PARAM_GAMMA_DESC"},
		],
		"transitions": [
			{"from": "S", "to": "I", "type": "contact", "rate": "beta"},
			{"from": "I", "to": "R", "type": "spontaneous", "rate": "gamma"},
		],
		"initial": {"seed": "I", "remainder": "S"},
	}


func test_all_models_load() -> void:
	var ids: Array = []
	for path in ModelLoader.list_models():
		var m := ModelLoader.load_model(path)
		assert_eq(m.error, "", "erro ao carregar " + path)
		ids.append(m.id)
	ids.sort()
	assert_eq(ids, EXPECTED_MODELS, "modelos disponíveis")


func test_common_parameters_merged() -> void:
	var m := ModelLoader.load_model("res://models/sir.json")
	var d := m.param_defaults()
	assert_near(d["N"], 1000.0, 0.0, "N padrão")
	assert_near(d["I0"], 5.0, 0.0, "I0 padrão")
	assert_near(d["beta"], 0.3, 1e-12, "β padrão")
	assert_near(d["gamma"], 0.1, 1e-12, "γ padrão")
	assert_near(d["mu"], 0.0, 0.0, "μ padrão")
	assert_near(d["dt"], 0.1, 1e-12, "dt padrão")


func test_spec_defaults() -> void:
	var seir := ModelLoader.load_model("res://models/seir.json").param_defaults()
	assert_near(seir["sigma"], 0.2, 1e-12, "σ padrão")
	var sirs := ModelLoader.load_model("res://models/sirs.json").param_defaults()
	assert_near(sirs["omega"], 1.0 / 180.0, 1e-12, "ω padrão")
	var sirv := ModelLoader.load_model("res://models/sirv_aon.json").param_defaults()
	assert_near(sirv["nu"], 0.01, 1e-12, "ν padrão")
	assert_near(sirv["epsilon"], 0.9, 1e-12, "ε padrão")


func test_minimal_model_parses() -> void:
	var m := ModelLoader.parse(_minimal())
	assert_eq(m.error, "", "modelo mínimo válido")
	assert_eq(m.compartments.size(), 3, "compartimentos")
	assert_eq(m.transitions[0].type, TransitionDef.Type.CONTACT, "tipo contato")


func test_invalid_models_rejected() -> void:
	var bad_target := _minimal()
	bad_target["transitions"][1]["to"] = "Z"
	assert_true(ModelLoader.parse(bad_target).error != "", "destino inexistente")

	var expr_without_label := _minimal()
	expr_without_label["transitions"][1]["rate"] = "gamma*2"
	assert_true(ModelLoader.parse(expr_without_label).error != "", "expressão sem rótulo")

	var unknown_param := _minimal()
	unknown_param["transitions"][1]["rate"] = "delta"
	assert_true(ModelLoader.parse(unknown_param).error != "", "parâmetro inexistente")

	var two_erlang := _minimal()
	two_erlang["transitions"].append({"from": "I", "to": "S", "type": "spontaneous",
		"rate": "gamma", "erlang_k": 2})
	two_erlang["transitions"][1]["erlang_k"] = 3
	assert_true(ModelLoader.parse(two_erlang).error != "", "duas saídas Erlang")

	var infectious_not_infected := _minimal()
	infectious_not_infected["compartments"][1]["infected"] = false
	assert_true(ModelLoader.parse(infectious_not_infected).error != "", "infeccioso sem 'infected'")

	var bad_type := _minimal()
	bad_type["transitions"][1]["type"] = "teleport"
	assert_true(ModelLoader.parse(bad_type).error != "", "tipo inválido")


func test_translation_keys_exist() -> void:
	var keys := _csv_keys()
	for path in ModelLoader.list_models():
		var m := ModelLoader.load_model(path)
		var needed: Array[String] = [m.name_key, m.description_key]
		for c in m.compartments:
			needed.append(c.name_key)
		for p in m.parameters:
			needed.append_array([p.name_key, p.unit_key, p.description_key])
		for k in needed:
			assert_true(keys.has(k), "chave de tradução ausente: %s (%s)" % [k, path])


func _csv_keys() -> Dictionary:
	var keys := {}
	var f := FileAccess.open("res://i18n/pt_BR.csv", FileAccess.READ)
	f.get_csv_line()
	while not f.eof_reached():
		var row := f.get_csv_line()
		if row.size() > 0 and row[0] != "":
			keys[row[0]] = true
	return keys


## Toda chave usada pela interface (literal em tr("...") ou composta) existe no CSV.
func test_ui_translation_keys_exist() -> void:
	var keys := _csv_keys()
	var needed: Array[String] = []
	var re := RegEx.create_from_string("tr\\(\"([A-Z0-9_]+)\"\\)")
	for dir in ["res://ui", "res://ui/charts", "res://ui/compartment_diagram", "res://ui/parameter_panel",
			"res://ui/indicators", "res://ui/equations", "res://ui/time_controls", "res://ui/game", "res://scenes"]:
		for f in DirAccess.get_files_at(dir):
			if f.ends_with(".gd"):
				for m in re.search_all(FileAccess.get_file_as_string(dir.path_join(f))):
					needed.append(m.get_string(1))
	for k in IndicatorsPanel.ROWS:
		needed.append_array([k, k + "_TIP"])
	for k in ["CHART_COMPARTMENTS", "CHART_INCIDENCE", "CHART_RT"]:
		needed.append_array([k, k + "_TIP"])
	for k in ParameterPanel.GROUP_KEYS.values():
		needed.append(k)
	assert_true(needed.size() > 40, "chaves encontradas: %d" % needed.size())
	for k in needed:
		assert_true(keys.has(k), "chave de tradução ausente: " + k)
