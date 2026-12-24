extends TestCase
## Cenário gravado e lido: o mesmo resultado, bit a bit.


func _rural() -> Scenario:
	var s := Scenario.new("sir")
	s.population = Population.load_file("res://data/populacoes/vila_rural.json")
	s.population.set_beta(0, 1, 0.1234567890123)
	s.population.species_params[0]["gamma"] = 1.0 / 7.0
	s.use_population_profiles()
	s.config.seed = 7
	s.config.profile(2).trip_rate = 1.0 / 3.0
	s.actions.append(Intervention.new(Intervention.Kind.MASK))
	s.actions[0].species = 0
	s.actions[0].efficacy = 0.1 + 0.2
	return s


func test_numbers_survive_json() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var values := {}
	for i in 20000:
		values[str(i)] = rng.randf() * pow(10.0, rng.randi_range(-6, 4)) * (1.0 + rng.randf() * 1e-9)
	var back: Dictionary = Scenario.decode(JSON.parse_string(Scenario.exact_json(values)))
	var wrong := 0
	for key: String in values:
		if float(back[key]) != values[key]:
			wrong += 1
	assert_eq(wrong, 0, "números que mudaram")


func test_round_trip_keeps_everything() -> void:
	var s := _rural()
	var back := Scenario.from_json(s.to_json())
	assert_eq(back.error, "")
	assert_eq(back.to_json(), s.to_json())
	assert_eq(back.definition.id, "sir")
	assert_eq(back.config.map.id, "rural_village")
	assert_eq(back.population.waifw, s.population.waifw)
	assert_true(back.config.profile(2).trip_rate == 1.0 / 3.0, "perfil exato")
	assert_true(back.actions[0].efficacy == 0.1 + 0.2, "ação exata")


func test_round_trip_gives_the_same_run() -> void:
	var s := _rural()
	var series := []
	for x: Scenario in [s, Scenario.from_json(s.to_json())]:
		x.config.actions = x.effective_actions()
		var model := CompiledModel.new(x.definition, x.model_values(), x.density, x.population)
		var rules := AbmRules.new(model)
		var c_bar := PackedFloat64Array()
		c_bar.resize(16)
		c_bar.fill(1.0)
		var sim := AbmSim.new(rules, x.config, 0.1, 15.0, x.config.seed, c_bar)
		sim.run()
		series.append([sim.px, sim.ev_t, sim.ev_infectee, OdeRK4.integrate(model, 50.0, 0.1).totals])
	assert_true(series[0][1].size() > 0, "houve infecções")
	assert_eq(series[0], series[1], "mesma rodada")


func test_copy_is_independent() -> void:
	var s := _rural()
	var c := s.copy()
	c.values["gamma"] = 0.9
	c.population.set_beta(0, 0, 1.0)
	c.config.profile(0).speed = 19.0
	c.actions[0].start = 99.0
	assert_eq(_rural().to_json(), s.to_json(), "o original não mudou")


func test_partial_file_uses_defaults_and_errors_are_reported() -> void:
	var s := Scenario.from_dict({"model": "seir", "values": {"sigma": 0.5}})
	assert_eq(s.error, "")
	assert_near(s.values["sigma"], 0.5, 0.0)
	assert_near(s.values["beta"], 0.3, 0.0)
	assert_true(Scenario.from_dict({"model": "nada"}).error != "", "modelo desconhecido")
	assert_true(Scenario.from_dict({"model": "sir", "map": "nada"}).error != "", "mapa desconhecido")
	assert_true(Scenario.from_json("{").error != "", "JSON inválido")


## O Laboratório entrega o cenário da tela e o refaz.
func test_lab_exports_and_loads() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	tree.root.add_child(scene)
	var s := _rural()
	s.config.kernel = AbmConfig.Kernel.TRIANGULAR
	scene.load_scenario(s)
	assert_eq(scene.scenario().to_json(), s.to_json(), "ida e volta pela tela")
	assert_eq(scene.population.id, "vila_rural")
	var first: Recorder = scene.recorder
	scene.select_population(0)
	scene.load_scenario(s)
	assert_eq(scene.recorder.totals, first.totals, "mesma EDO")
	var single := Scenario.new("sirs")
	single.set_vital(true)
	single.set_density(true)
	scene.load_scenario(single)
	assert_true(scene.vital and scene.density and scene.population == null, "opções restauradas")
	assert_eq(scene.scenario().to_json(), single.to_json())
	tree.root.remove_child(scene)
	scene.free()
