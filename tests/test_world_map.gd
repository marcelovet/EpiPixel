extends TestCase
## Mapas com lugares (data/mapas/*.json).


func _map(zones: Array, extra: Dictionary = {}) -> WorldMap:
	var d := {"id": "m", "name": "MAP_X", "description": "MAP_X_DESC", "width": 20, "height": 10, "radius": 1.0,
		"zones": zones}
	d.merge(extra, true)
	return WorldMap.parse(d)


func test_example_files_load() -> void:
	var files := WorldMap.list_files()
	assert_true(files.size() >= 3, "exemplos em data/mapas")
	for path in files:
		var m := WorldMap.load_file(path)
		assert_eq(m.error, "", "erro em " + path)
		assert_true(m.zone_count() > 0, "tem zonas: " + path)


func test_repeat_expands_a_grid_of_zones() -> void:
	var m := _map([{"kind": "home", "x": 1, "y": 1, "w": 2, "h": 1, "capacity": 4,
		"repeat": {"cols": 3, "rows": 2, "dx": 5, "dy": 3}}])
	assert_eq(m.error, "")
	assert_eq(m.zone_count(), 6)
	assert_eq(m.rect(5), Rect2(11, 4, 2, 1), "última: coluna 3, linha 2")
	assert_eq(m.capacity(WorldMap.Kind.HOME, ""), 24)
	assert_eq(m.zone_at(11.5, 4.5), 5)
	assert_eq(m.zone_at(9.0, 9.0), -1, "fora de qualquer zona")


func test_invalid_maps_are_rejected_with_a_message() -> void:
	var ok := {"kind": "home", "x": 1, "y": 1, "w": 2, "h": 2, "capacity": 4}
	var cases := {
		"tipo desconhecido": {"kind": "castle"},
		"fora do mundo": {"x": 19},
		"largura nula": {"w": 0},
		"sem capacidade": {"capacity": 0},
	}
	for label: String in cases:
		var bad := ok.duplicate()
		bad.merge(cases[label], true)
		assert_true(_map([bad]).error != "", label)
	assert_true(_map([]).error != "", "sem zonas")
	assert_true(_map([ok], {"width": 0}).error != "", "mundo sem largura")
	assert_true(_map([ok], {"radius": -1}).error != "", "raio negativo")
	assert_true(WorldMap.load_file("res://data/mapas/nao_existe.json").error != "", "arquivo inexistente")


func test_assignment_follows_capacity_and_species() -> void:
	var m := _map([
		{"kind": "home", "x": 0, "y": 0, "w": 2, "h": 2, "capacity": 10},
		{"kind": "home", "x": 5, "y": 0, "w": 2, "h": 2, "capacity": 30},
		{"kind": "pen", "x": 10, "y": 0, "w": 2, "h": 2, "capacity": 5, "species": ["cattle"]}])
	assert_eq(m.zones_for(WorldMap.Kind.PEN, "human"), PackedInt32Array(), "baia só para bovinos")
	assert_eq(m.zones_for(WorldMap.Kind.PEN, "cattle"), PackedInt32Array([2]))
	assert_eq(m.zones_for(WorldMap.Kind.PEN, "").size(), 1, "sem população, toda zona serve")
	var homes := m.assign(WorldMap.Kind.HOME, "human", 20, Rng.new(1))
	assert_eq([homes.count(0), homes.count(1)], [5, 15], "proporcional à capacidade")
	var crowded := m.assign(WorldMap.Kind.HOME, "human", 80, Rng.new(1))
	assert_eq([crowded.count(0), crowded.count(1)], [20, 60], "acima da capacidade, em proporção")
	assert_true(homes != m.assign(WorldMap.Kind.HOME, "human", 20, Rng.new(2)), "quem vai para onde é sorteado")
	assert_eq(homes, m.assign(WorldMap.Kind.HOME, "human", 20, Rng.new(1)), "mesma seed, mesma distribuição")
	assert_eq(m.assign(WorldMap.Kind.PEN, "human", 3, Rng.new(1)), PackedInt32Array([-1, -1, -1]), "sem lugar")


func test_close_homes_are_detected() -> void:
	var m := _map([{"kind": "home", "x": 1, "y": 1, "w": 2, "h": 2, "capacity": 4, "repeat": {"cols": 3, "rows": 1, "dx": 3.2}}])
	assert_true(not m.homes_closer_than(1.0), "folga de 1,2")
	assert_true(m.homes_closer_than(1.5), "raio maior que a folga")
	for path in WorldMap.list_files():
		var example := WorldMap.load_file(path)
		assert_true(not example.homes_closer_than(example.radius), path)


func test_scenery_and_looks_are_checked() -> void:
	var home := {"kind": "home", "x": 1, "y": 1, "w": 2, "h": 2, "capacity": 4}
	var dressed := home.duplicate()
	dressed["look"] = "barn"
	var m := _map([home, dressed], {"scenery": [{"kind": "river", "x": 0, "y": 5, "w": 20, "h": 2}]})
	assert_eq(m.error, "")
	assert_eq(m.look, PackedStringArray(["home", "barn"]), "sem look, o desenho é o do tipo")
	assert_eq(m.scenery[0]["rect"], Rect2i(0, 5, 20, 2))
	dressed["look"] = "castle"
	assert_true(_map([dressed]).error != "", "aparência desconhecida")
	assert_true(_map([home], {"scenery": [{"kind": "lava", "x": 0, "y": 0, "w": 1, "h": 1}]}).error != "", "cenário desconhecido")
	assert_true(_map([home], {"scenery": [{"kind": "river", "x": 15, "y": 0, "w": 9, "h": 1}]}).error != "", "rio fora do mapa")


## O rio, o caminho e o desenho dos lugares não podem mudar a rodada.
func test_scenery_does_not_change_the_run() -> void:
	var path := WorldMap.DATA_DIR.path_join("vila_rural.json")
	var plain: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	plain.erase("scenery")
	for z: Dictionary in plain["zones"]:
		z.erase("look")
	var pop := Population.load_file("res://data/populacoes/vila_rural.json")
	assert_eq(pop.error, "")
	var def := ModelLoader.load_model("res://models/sir.json")
	var runs: Array[PackedFloat32Array] = []
	for map: WorldMap in [WorldMap.load_file(path), WorldMap.parse(plain)]:
		var config := AbmConfig.new()
		config.set_map(map)
		config.profiles.clear()
		for g in pop.count():
			config.profiles.append(AbmProfile.from_dict(pop.species_abm[g], AbmProfile.new()))
		var rules := AbmRules.new(CompiledModel.new(def, def.param_defaults(), false, pop))
		assert_eq(MovementBehavior.problem(config, rules), "", "toda espécie tem o seu lugar")
		for g in pop.count():
			var kind := MovementBehavior.residence(config.profile(g).movement)
			if kind >= 0:
				assert_true(map.capacity(kind, pop.species_ids[g]) >= rules.species_agents[g], "cabem: " + pop.species_ids[g])
		var c_bar := PackedFloat64Array()
		c_bar.resize(16)
		c_bar.fill(2.0)
		var sim := AbmSim.new(rules, config, 0.1, 20.0, 7, c_bar)
		sim.run()
		runs.append(sim.px)
	assert_true(runs[0].size() == 820 and runs[0] == runs[1], "posições idênticas depois de 20 dias")
