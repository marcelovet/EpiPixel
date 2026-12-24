extends TestCase
## Comparador: um só fator, mesmas seeds, diferença par a par.


func _with_comparator(base: Scenario, body: Callable) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var c := Comparator.new()
	tree.root.add_child(c)
	c.set_base(base)
	await body.call(c)
	tree.root.remove_child(c)
	c.free()


func _small() -> Scenario:
	var s := Scenario.new("sir")
	s.values["N"] = 200.0
	s.values["t_max"] = 60.0
	s.config.replicas = 6
	return s


func _finish(c: Comparator) -> void:
	for controller in c.controllers:
		controller.finish_ensemble_now()


func test_equal_scenarios_never_differ() -> void:
	await _with_comparator(_small(), func(c: Comparator) -> void:
		_finish(c)
		var diffs := c.paired_differences()
		assert_eq(diffs.size(), 3)
		for diff in diffs:
			assert_eq(diff, PackedFloat64Array([0, 0, 0, 0, 0, 0]), "zero em toda réplica")
		assert_eq(c.ode_outcome(0), c.ode_outcome(1), "mesma EDO")
		c.seek(30.0)
		assert_eq(c.controllers[0].sim.px, c.controllers[1].sim.px, "mesma rodada visível"))


func test_changing_the_factor_undoes_the_previous_one() -> void:
	await _with_comparator(_small(), func(c: Comparator) -> void:
		c.select_factor("gamma")
		c.set_value(0.2)
		c.apply_now()
		assert_near(c.b.values["gamma"], 0.2, 0.0)
		assert_near((c._value_b.get_child(1) as SpinBox).value, 0.2, 1e-9, "o controle mostra o valor")
		assert_near(c.a.values["gamma"], 0.1, 0.0, "A não muda")
		c.select_factor("beta")
		c.set_value(0.4)
		c.apply_now()
		assert_near(c.b.values["beta"], 0.4, 0.0)
		assert_near(c.b.values["gamma"], 0.1, 0.0, "o fator anterior foi desfeito"))


## Cada fator muda só a parte dele no cenário.
func test_every_factor_changes_only_its_part() -> void:
	var s := Scenario.new("sirv_aon")
	s.actions.append(Intervention.new(Intervention.Kind.MASK))
	var rural := Scenario.from_dict({"model": "sir", "population": "vila_rural"})
	for base: Scenario in [s, rural]:
		for f in ScenarioFactor.list_for(base):
			assert_eq(f.applied(base, f.value(base)).to_json(), base.to_json(), "%s com o valor de A" % f.id)
			var other: Variant = f.max_value if f.choices.is_empty() else f.choices[1 if f.choices[0] == f.value(base) else 0]
			if other == f.value(base):
				other = f.min_value
			var changed := _changes(base.to_dict(), f.applied(base, other).to_dict(), "")
			var expected := f.id.get_slice(":", 0)
			if f.id == "map":
				for path in changed:
					assert_true(path.begins_with("/map") or path.contains("radius") or path.contains("movement") or path.contains("contact_rule"), path)
			elif expected.begins_with("action"):
				for path in changed:
					assert_true(path.begins_with("/actions"), "%s mudou %s" % [f.id, path])
			else:
				assert_eq(changed.size(), 1, "%s mudou %s" % [f.id, changed])
			assert_true(not changed.is_empty(), "%s muda algo" % f.id)


func _changes(x: Variant, y: Variant, path: String) -> PackedStringArray:
	var out := PackedStringArray()
	if typeof(x) == TYPE_DICTIONARY and typeof(y) == TYPE_DICTIONARY:
		for key: Variant in x.merged(y):
			out.append_array(_changes(x.get(key), y.get(key), "%s/%s" % [path, key]))
	elif typeof(x) == TYPE_ARRAY and typeof(y) == TYPE_ARRAY and x.size() == y.size():
		for i in x.size():
			out.append_array(_changes(x[i], y[i], "%s/%d" % [path, i]))
	elif x != y:
		out.append(path)
	return out


## Dobrar γ corta o pico na EDO e em todas as réplicas.
func test_effect_is_measured_in_pairs() -> void:
	await _with_comparator(_small(), func(c: Comparator) -> void:
		c.select_factor("gamma")
		c.set_value(0.2)
		c.apply_now()
		_finish(c)
		assert_true(c.ode_outcome(1)[1] < 0.5 * c.ode_outcome(0)[1], "EDO")
		for d in c.paired_differences()[1]:
			assert_true(d < 0.0, "pico menor em toda réplica")
		assert_true(c._cells[11].text.begins_with("−"), c._cells[11].text))


func test_same_clock_and_both_worlds_in_the_window() -> void:
	var rural := Scenario.from_dict({"model": "sir", "population": "vila_rural", "values": {"t_max": 20.0}})
	await _with_comparator(rural, func(c: Comparator) -> void:
		c.select_factor("map")
		c.set_value("")
		c.apply_now()
		c.seek(3.0)
		assert_near(c.controllers[0].sim.t, 3.0, 0.11)
		assert_near(c.controllers[1].sim.t, 3.0, 0.11)
		await (Engine.get_main_loop() as SceneTree).process_frame
		await (Engine.get_main_loop() as SceneTree).process_frame
		var need := c.get_child(3).get_combined_minimum_size() as Vector2
		assert_true(need.x <= 1280.0 and need.y <= 720.0, "cabe na janela: %s" % need))


## Abate: a EDO não representa, e a tela mostra traço.
func test_actions_without_ode_counterpart() -> void:
	await _with_comparator(_small(), func(c: Comparator) -> void:
		c.select_factor("action_add")
		c.set_value(Intervention.Kind.CULLING)
		c.apply_now()
		assert_true(is_nan(c.ode_outcome(1)[0]))
		assert_eq(c._cells[1].text, "—"))
