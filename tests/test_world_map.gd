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
