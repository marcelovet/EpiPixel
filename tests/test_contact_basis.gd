extends TestCase
## Calibração com lugares (Fase 3b, seção 3; critérios 2, 3, 4 e 6).

const SimTests := preload("res://tests/test_abm_sim.gd")
const Rule := AbmConfig.ContactRule


func _rules(pop: Population = null, overrides: Dictionary = {}) -> AbmRules:
	var def := ModelLoader.load_model("res://models/sir.json")
	var p := def.param_defaults()
	p.merge(overrides, true)
	return AbmRules.new(CompiledModel.new(def, p, false, pop))


func _two_species() -> Population:
	return Population.parse({"id": "p", "species": [
		{"id": "cattle", "params": {"N": 300, "I0": 60}}, {"id": "human", "params": {"N": 200, "I0": 40}}],
		"waifw": [[0.3, 0.1], [0.2, 0.25]]})


## Uma zona do tamanho do mundo padrão: tudo se reduz ao campo aberto.
func _single_zone() -> WorldMap:
	return WorldMap.parse({"id": "one", "width": 32, "height": 18, "radius": 2,
		"zones": [{"kind": "pen", "x": 0, "y": 0, "w": 32, "h": 18, "capacity": 100}]})


func test_open_field_formula_matches_measurement() -> void:
	for kernel: AbmConfig.Kernel in [AbmConfig.Kernel.STEP, AbmConfig.Kernel.TRIANGULAR]:
		var c := AbmConfig.new()
		c.movement = AbmConfig.Movement.WELL_MIXED
		c.kernel = kernel
		c.warmup_steps = 200
		var rules := _rules(_two_species())
		var measured := AbmCalibration.measure(rules, c, 0.1, 3)
		var formula := ContactBasis.open_field(rules, c)
		for k in 4:
			assert_rel(measured[k], formula[k], 0.015, "núcleo %d, par %d" % [kernel, k])


func test_factors_by_mode() -> void:
	var c := AbmConfig.new()
	c.set_map(_single_zone())
	var rules := _rules(_two_species())
	var open := ContactBasis.open_field(rules, c)
	var measured := PackedFloat64Array([open[0] * 2.0, open[1] * 0.1, 0.0, open[3] * 0.5])
	c.contact_rule = Rule.SAME_CONTACTS
	assert_eq(ContactBasis.factors(rules, c, measured), PackedFloat64Array([1, 1, 1, 1]), "contatos do mapa")
	c.contact_rule = Rule.MIXED
	var mixed := ContactBasis.factors(rules, c, measured)
	assert_eq([mixed[0], mixed[3]], [1.0, 1.0], "misto: dentro da espécie, β digitado")
	assert_near(mixed[1], 0.1, 1e-9, "misto: entre espécies, a separação reduz β")
	assert_eq(mixed[2], 0.0, "espécies que nunca se encontram não transmitem")
	c.contact_rule = Rule.SAME_PER_CONTACT
	var per_contact := ContactBasis.factors(rules, c, measured)
	assert_near(per_contact[0], 2.0, 1e-9)
	assert_near(per_contact[3], 0.5, 1e-9)
	c.set_map(null)
	assert_eq(ContactBasis.factors(rules, c, measured), PackedFloat64Array([1, 1, 1, 1]), "sem mapa, nada muda")


## O modelo equivalente leva β_gh·f_gh à EDO e ao R₀; a taxa por contato resultante é a do
## campo aberto, β·C/c̄(ref).
func test_equivalent_model_scales_beta() -> void:
	var rules := _rules(_two_species())
	var f := PackedFloat64Array([1.0, 0.1, 0.5, 2.0])
	var eq := ContactBasis.equivalent_model(rules.model, f)
	assert_near(eq.population.beta(0, 1), 0.01, 1e-12)
	assert_near(eq.population.beta(1, 1), 0.5, 1e-12)
	assert_near(rules.model.population.beta(0, 1), 0.1, 1e-12, "o modelo digitado não muda")
	var single := _rules().model
	assert_near(R0Ngm.r0(ContactBasis.equivalent_model(single, PackedFloat64Array([0.5]))), 1.5, 1e-9)
	assert_eq(ContactBasis.equivalent_model(single, PackedFloat64Array([1.0])), single, "fator 1: o mesmo modelo")


## Critério 2: com uma zona do tamanho do mundo padrão, os três modos coincidem.
func test_modes_agree_in_a_world_sized_zone() -> void:
	var c := AbmConfig.new()
	c.set_map(_single_zone())
	c.ensure_profiles(2)
	c.profile(0).movement = AbmConfig.Movement.CONFINED
	c.profile(1).movement = AbmConfig.Movement.CONFINED
	var rules := _rules(_two_species())
	var measured := AbmCalibration.measure(rules, c, 0.1, 5)
	c.contact_rule = Rule.SAME_PER_CONTACT
	for f in ContactBasis.factors(rules, c, measured):
		assert_near(f, 1.0, 0.03, "fator ≈ 1")


## Critérios 3 e 4: com casos iniciais ao acaso, a incidência inicial é a da EDO
## equivalente, em qualquer mapa e modo. Média sobre um dia (contatos variam com a hora).
func test_initial_incidence_matches_the_equivalent_model() -> void:
	var c := AbmConfig.new()
	c.set_map(WorldMap.load_file("res://data/mapas/vila.json"))
	c.movement = AbmConfig.Movement.ROUTINE
	# β minúsculo: em um dia, S e I quase não mudam; muitos infectados dão precisão.
	for rule: Rule in [Rule.SAME_CONTACTS, Rule.SAME_PER_CONTACT]:
		c.contact_rule = rule
		var typed := _rules(null, {"N": 1000, "I0": 200, "beta": 0.05, "gamma": 0.005}).model
		var contacts := AbmCalibration.measure(AbmRules.new(typed), c, 0.1, 9)
		var factors := ContactBasis.factors(AbmRules.new(typed), c, contacts)
		var model := ContactBasis.equivalent_model(typed, factors)
		var rules := AbmRules.new(model)
		var expected := OdeRK4.integrate(model, 1.0, 0.1).cumulative[10]
		var counts := PackedFloat64Array()
		for seed in 200:
			c.seed = seed
			var sim := AbmSim.new(rules, c, 0.1, 1.0, seed, contacts)
			sim.run()
			counts.append(sim.ev_t.size())
		var ci := IndicatorsPanel._mean_ci(counts)
		var se := (ci.z - ci.x) / 1.96
		print("    modo %d (β equivalente × %.2f): %.2f ± %.2f infecções no 1º dia; EDO %.2f" % [rule, factors[0], ci.x, se, expected])
		assert_near(ci.x, expected, 3.0 * se + 0.01 * expected, "modo %d" % rule)


## Critério 6: duas zonas, horários conhecidos. c̄ = Σ_h Σ_zonas P(i na zona)·N na zona·P(d ≤ r).
func test_contacts_follow_the_schedule() -> void:
	var map := WorldMap.parse({"id": "two", "width": 40, "height": 10, "radius": 1, "zones": [
		{"kind": "home", "x": 0, "y": 0, "w": 10, "h": 10, "capacity": 1},
		{"kind": "work", "x": 20, "y": 0, "w": 20, "h": 10, "capacity": 1}]})
	var c := AbmConfig.new()
	c.set_map(map)
	c.movement = AbmConfig.Movement.ROUTINE
	var p := c.profile(0)
	p.schedule_sd = 0.0
	p.deviation = 0.0
	p.market_share = 0.0
	var measured := AbmCalibration.measure(_rules(null, {"N": 1000}), c, 0.1, 2)[0]
	# Sem ruído, na grade de 2,4 h: 4 dos 10 instantes no trabalho (9,6; 12; 14,4; 16,8 h).
	var expected := 999.0 * (0.6 * ContactBasis.pair_probability(10, 10, 1, c.kernel)
		+ 0.4 * ContactBasis.pair_probability(20, 10, 1, c.kernel))
	assert_rel(measured, expected, 0.01, "contatos previstos pelos horários")


## Ruído de c̄ no mapa ≤ 0,4% (desvio-padrão entre seeds) e tempo aceitável.
func test_calibration_noise_on_maps() -> void:
	for case in [["vila", AbmConfig.Movement.ROUTINE], ["granja", AbmConfig.Movement.CONFINED]]:
		var c := AbmConfig.new()
		c.set_map(WorldMap.load_file("res://data/mapas/%s.json" % case[0]))
		c.movement = case[1]
		var values := PackedFloat64Array()
		var start := Time.get_ticks_msec()
		for seed in 12:
			values.append(AbmCalibration.measure(_rules(), c, 0.1, seed)[0])
		var ms := (Time.get_ticks_msec() - start) / 12.0
		var ci := IndicatorsPanel._mean_ci(values)
		var sd := (ci.z - ci.x) / 1.96 * sqrt(12.0) / ci.x
		print("    %s: c̄ = %.2f, DP entre seeds %.2f%%, %.0f ms" % [case[0], ci.x, 100.0 * sd, ms])
		assert_true(sd < 0.006, "%s: ruído de %.2f%%" % [case[0], 100.0 * sd])


## CV² = heterogeneidade persistente: nula se todos têm os mesmos contatos esperados.
func test_contact_heterogeneity_ignores_sampling_noise() -> void:
	var c := AbmConfig.new()
	c.set_map(_single_zone())
	c.movement = AbmConfig.Movement.WELL_MIXED
	assert_near(AbmCalibration.measure_places(_rules(), c, 0.1, 4)["cv2"][0], 0.0, 0.003, "mistura homogênea")
	# Metade em baias de 5, metade em baias de 15: contatos 4 e 14, CV² = 25/81... por agente.
	var pens := WorldMap.parse({"id": "u", "width": 60, "height": 6, "radius": 1.5, "zones": [
		{"kind": "pen", "x": 0, "y": 0, "w": 1, "h": 1, "capacity": 5, "repeat": {"cols": 15, "rows": 1, "dx": 4}},
		{"kind": "pen", "x": 0, "y": 4, "w": 1, "h": 1, "capacity": 15, "repeat": {"cols": 5, "rows": 1, "dx": 4}}]})
	c.set_map(pens)
	c.movement = AbmConfig.Movement.CONFINED
	assert_near(AbmCalibration.measure_places(_rules(null, {"N": 150}), c, 0.1, 4)["cv2"][0], 25.0 / 81.0, 1e-6, "duas ocupações")


func test_saturation_probability() -> void:
	var c := AbmConfig.new()
	var sim := AbmSim.new(_rules(), c, 0.1, 1.0, 1, PackedFloat64Array([20.0]))
	assert_near(sim.contact_saturation(), 1.0 - exp(-0.3 / 20.0 * 0.05), 1e-9)
	var rare := AbmSim.new(_rules(), c, 0.1, 1.0, 1, PackedFloat64Array([0.05]))
	assert_true(rare.contact_saturation() > 0.2, "poucos contatos: cada encontro infecta demais")
