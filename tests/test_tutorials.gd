extends TestCase
## Tutoriais, menu e troca de modos.

const PROGRESS_TEST := "user://progresso_teste.json"


func _with_game(body: Callable) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	Progress.path = PROGRESS_TEST
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PROGRESS_TEST))
	var game: Game = load("res://scenes/game.tscn").instantiate()
	tree.root.add_child(game)
	await body.call(game)
	tree.root.remove_child(game)
	game.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PROGRESS_TEST))
	Progress.path = "user://progresso.json"


func _frames(count: int) -> void:
	for i in count:
		await (Engine.get_main_loop() as SceneTree).process_frame


func test_files_are_valid_and_in_order() -> void:
	var ids := []
	for t in Tutorial.load_all():
		assert_eq(t.error, "", t.id)
		assert_eq(t.quiz.size(), 3, t.id)
		ids.append(t.id)
	assert_eq(ids, ["sir", "sis", "sirs", "seir", "sirv", "sird"])
	assert_true(Tutorial.parse({}).error != "", "arquivo vazio")


## Cada número citado, recalculado pelo motor e arredondado como no texto, nas duas línguas.
func test_every_quoted_number_matches_the_engine() -> void:
	var abm := AbmController.new()
	for t in Tutorial.load_all():
		for fact in t.facts:
			var s := t.scenario.copy()
			s.abm_enabled = false
			s.values.merge(fact["set"], true)
			var run := ScenarioRun.new()
			run.compute(s, abm)
			var shown: String = fact["shown"]
			var value := _quantity(run, fact["get"])
			var decimals := shown.trim_suffix("%").get_slice(",", 1).length() if shown.contains(",") else 0
			for locale: String in Settings.LOCALES:
				TranslationServer.set_locale(locale)
				var expected := shown if locale == "pt_BR" else shown.replace(",", ".")
				var text := Fmt.pct(value, decimals) if shown.ends_with("%") else Fmt.num(value, decimals)
				assert_eq(text, expected, "%s: %s %s" % [t.key(fact["in"]), fact["get"], fact["set"]])
				assert_true(_has_number(tr(t.key(fact["in"])), expected), "%s (%s) não cita %s" % [t.key(fact["in"]), locale, expected])
			TranslationServer.set_locale("pt_BR")
	abm.free()


## A29: na seed do tutorial, a rodada visível tem o desfecho que o texto descreve. Os textos citam
## a EDO; aqui, os infecciosos ou os casos do mapa precisam ficar perto dela.
func test_the_visible_run_agrees_with_the_text() -> void:
	# tutorial, mudança, dia do passo, grandeza, tolerância relativa e absoluta
	var cases := [
		["sir", {}, 60, "peak", 0.15, 0.0], ["sir", {"gamma": 0.2}, 60, "peak", 0.25, 0.0],
		["sis", {}, 100, "final", 0.15, 0.0], ["sis", {"gamma": 0.2}, 100, "final", 0.25, 0.0],
		["sis", {"gamma": 0.35}, 100, "final", 0.0, 2.0],
		["sirs", {}, 200, "peak", 0.15, 0.0], ["sirs", {"omega": 0.05}, 150, "final", 0.25, 0.0],
		["seir", {}, 100, "peak", 0.15, 0.0], ["seir", {"sigma": 0.1}, 150, "peak", 0.15, 0.0],
		["sirv", {"p0": 0.5}, 100, "cases", 0.25, 0.0], ["sirv", {"p0": 0.5}, 100, "peak", 0.35, 0.0],
		["sirv", {"p0": 0.8}, 60, "cases", 0.0, 10.0],
		["sird", {}, 100, "deaths", 0.15, 0.0], ["sird", {"alpha": 0.3}, 60, "deaths", 0.0, 10.0],
	]
	await _with_game(func(game: Game) -> void:
		for case: Array in cases:
			for index in game.tutorials.size():
				if game.tutorials[index].id == case[0]:
					game.open_tutorial(index)
			var lab: Control = game.guided
			lab.values.merge(case[1], true)
			lab.recompute()
			var sim: AbmSim = lab.abm.sim
			while sim.t < case[2] - 0.05 and not sim.done():
				sim.substep()
			var on_map := AbmMetrics.infectious_series(sim.rules, sim.recorder)
			var last: int = lab.recorder.t.bsearch(case[2] - 1e-6)
			var ode := Summary.infectious_series(lab.model, lab.recorder).slice(0, last + 1)
			var pair := Vector2(on_map[-1], ode[-1])
			if case[3] == "peak":
				pair = Vector2(AbmMetrics.peak(on_map, sim.recorder.t).y, AbmMetrics.peak(ode, lab.recorder.t).y)
			elif case[3] == "cases":
				pair = Vector2(sim.ev_t.size(), lab.recorder.cumulative[last])
			elif case[3] == "deaths":
				pair = Vector2(sim.counts[3], lab.recorder.totals[3][last])
			print("    %s %s até o dia %d, %s: mapa %d; EDO %.1f" % [case[0], case[1], case[2], case[3], pair.x, pair.y])
			assert_near(pair.x, pair.y, case[4] * pair.y + case[5], "%s %s, %s" % [case[0], case[1], case[3]]))


func _quantity(run: ScenarioRun, what: String) -> float:
	if what.begins_with("endemic:"):
		return run.summary["endemic"][what.get_slice(":", 1)]
	match what:
		"cases":
			return run.recorder.cumulative[-1]
		"fatality", "deaths":
			return run.summary[what][0]
		"mortality":
			return run.summary["deaths"][0] / float(run.params["N"])
		"n_over_r0":
			return float(run.params["N"]) / float(run.summary["r0_ngm"])
	return run.summary[what]


func _has_number(text: String, number: String) -> bool:
	return RegEx.create_from_string("(?<![0-9,.])" + number.replace(".", "\\.") + "(?![0-9]|[,.][0-9])").search(text) != null


## Alternativa certa com número precisa estar entre os números conferidos.
func test_numeric_answers_are_all_checked() -> void:
	for t in Tutorial.load_all():
		for q in t.quiz.size():
			var where := "Q%d_O%d" % [q + 1, int(t.quiz[q]["answer"]) + 1]
			if RegEx.create_from_string("[0-9]").search(tr(t.key(where)).replace("R₀", "")) != null:
				assert_true(t.facts.any(func(f: Dictionary) -> bool: return f["in"] == where), t.key(where))
	assert_true(true)


func test_every_text_exists() -> void:
	for t in Tutorial.load_all():
		var needed := ["TITLE", "OBJECTIVE", "END"]
		for i in t.steps.size():
			needed.append("S%d" % (i + 1))
			if t.steps[i]["type"] == "do":
				needed.append("S%d_DONE" % (i + 1))
			for k in int(t.steps[i].get("options", 0)):
				needed.append("S%d_O%d" % [i + 1, k + 1])
		for q in t.quiz.size():
			needed.append("Q%d" % (q + 1))
			for k in int(t.quiz[q]["options"]):
				needed.append_array(["Q%d_O%d" % [q + 1, k + 1], "Q%d_O%d_WHY" % [q + 1, k + 1]])
		for k: String in needed:
			assert_true(tr(t.key(k)) != t.key(k), "texto ausente: " + t.key(k))


## Faz cada tutorial do começo ao fim pelos controles da tela.
func test_every_tutorial_can_be_completed() -> void:
	await _with_game(func(game: Game) -> void:
		for index in game.tutorials.size():
			game.open_tutorial(index)
			await _frames(2)
			var t := game.tutorials[index]
			for i in t.steps.size():
				await _do_step(game, t.steps[i], "%s passo %d" % [t.id, i + 1])
				game.panel.advance()
				assert_eq(game.panel.index, i + 1, "%s avança" % t.id)
			for q in t.quiz.size():
				var answer := int(t.quiz[q]["answer"])
				game.panel.choose((answer + 1) % int(t.quiz[q]["options"]))
				assert_true(not game.panel.can_advance(), "errar não avança")
				game.panel.choose(answer)
				game.panel.advance()
			assert_true(Progress.done().has(t.id), "%s concluído" % t.id)
		game.open_menu()
		assert_true(game.menu._tutorial_buttons[0].text.ends_with("✔"), "marcado no menu")
		assert_true(game.guided == null))


func _do_step(game: Game, step: Dictionary, where: String) -> void:
	if step["type"] == "predict":
		assert_true(not game.panel.can_advance(), where + ": espera a previsão")
		game.panel.choose(0)
	elif step["type"] == "do":
		await _frames(1)
		assert_true(not game.panel.can_advance(), where + ": não vem pronto")
		var check: Dictionary = step["check"]
		if check.has("param"):
			for key: String in game.guided._params._controls:
				var pair: Array = game.guided._params._controls[key]
				assert_eq(pair[1].editable, key == check["param"], "%s: %s" % [where, key])
			game.guided._params._controls[check["param"]][1].value = check["value"]
			await _frames(2)
		else:
			game.guided.set_cursor(float(check["day"]))
			for i in 2000:
				if game.panel.can_advance():
					break
				await _frames(1)
	assert_true(game.panel.can_advance(), where + ": cumprido")


func test_modes_keep_the_lab_state() -> void:
	await _with_game(func(game: Game) -> void:
		assert_true(game.menu.visible)
		game.open_lab()
		assert_true(game.lab.visible and not game.menu.visible)
		game.lab.select_model(1)
		game.lab.values["gamma"] = 0.25
		game.lab.recompute()
		var before: String = game.lab.scenario().to_json()
		game.open_menu()
		assert_eq(game.lab.process_mode, Node.PROCESS_MODE_DISABLED, "em pausa")
		game.open_comparator()
		assert_eq(game.comparator.a.definition.id, game.lab.definition.id, "A vem do Laboratório")
		assert_near(game.comparator.a.values["gamma"], 0.25, 0.0)
		game.comparator.select_factor("beta")
		game.comparator.set_value(0.5)
		game.open_tutorial(0)
		assert_true(game.guided.definition.id == "sir")
		game.open_comparator()
		assert_eq(game.comparator.factor.id, "beta", "sem mudança em A, a comparação continua")
		game.open_lab()
		assert_eq(game.lab.scenario().to_json(), before, "o Laboratório não mudou"))


## No modo guiado, nada fora do roteiro muda o cenário, e o mapa não esconde o roteiro.
func test_guided_lab_is_locked() -> void:
	await _with_game(func(game: Game) -> void:
		game.open_tutorial(0)
		await _frames(2)
		assert_true(not game.guided._actions_panel.is_visible_in_tree() and not game.guided._abm_panel.is_visible_in_tree())
		assert_true(not game.guided._model_select.is_visible_in_tree() and not game.guided._level_select.is_visible_in_tree())
		game.guided.set_world_level(WorldView.Level.CLOSE)
		assert_eq(game.guided._world.level, WorldView.Level.OVERVIEW)
		assert_true(game.panel.is_visible_in_tree()))


## Antes de o estudante prever, a tela não mostra a resposta: curva só até o dia atual, sem a
## linha de equilíbrio, sem indicadores e sem a descrição do modelo.
func test_predictions_come_before_the_answer() -> void:
	await _with_game(func(game: Game) -> void:
		game.open_tutorial(1)
		await _frames(2)
		var lab: Control = game.guided
		assert_eq(game.panel.tutorial.steps[0]["type"], "predict")
		assert_true(not lab._description.is_visible_in_tree(), "descrição")
		assert_true(not lab._indicators.is_visible_in_tree() and not lab._abm_report.is_visible_in_tree(), "indicadores")
		assert_true(lab._chart._refs.is_empty(), "equilíbrio")
		assert_eq(lab._chart._series[0]["values"].size(), 1, "EDO só no dia 0")
		game.panel.choose(2)
		game.panel.advance()
		seek(lab, 20.0)
		await _frames(2)
		assert_true(lab._indicators.is_visible_in_tree(), "depois da previsão, aparecem")
		var drawn: PackedFloat64Array = lab._chart._series[0]["values"]
		assert_true(drawn.size() > 100 and drawn.size() < lab.recorder.t.size(), "até o dia 20"))


func test_broken_progress_file_is_ignored() -> void:
	await _with_game(func(_game: Game) -> void:
		for text: String in ["{", "[1]", "{\"tutoriais\": 3}"]:
			FileAccess.open(PROGRESS_TEST, FileAccess.WRITE).store_string(text)
			assert_eq(Progress.done(), [], text)
		Progress.mark("sir")
		Progress.mark("sir")
		assert_eq(Progress.done(), ["sir"]))
