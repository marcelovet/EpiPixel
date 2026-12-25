extends TestCase
## Tela das missões: decidir com a rodada em curso, avaliar, explicar e guardar as estrelas.

const PROGRESS_TEST := "user://progresso_teste_missoes.json"


func _with_game(body: Callable) -> void:
	Progress.path = PROGRESS_TEST
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PROGRESS_TEST))
	var game: Game = load("res://scenes/game.tscn").instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(game)
	body.call(game)
	game.queue_free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PROGRESS_TEST))
	Progress.path = "user://progresso.json"


func _advance_to(play: MissionPlay, day: float) -> void:
	while play.abm.sim.t < day - 1e-6:
		play.abm.sim.step()


func test_every_mission_opens_with_its_texts() -> void:
	_with_game(func(game: Game) -> void:
		for k in game.missions.size():
			game.open_mission(k)
			var m := game.missions[k]
			var keys := ["TITLE", "BRIEF", "GOAL", "LESSON"]
			for tool in m.tools.size():
				keys.append("TOOL%d" % (tool + 1))
			for suffix: String in keys:
				assert_true(tr(m.key(suffix)) != m.key(suffix), "%s sem texto" % m.key(suffix))
			assert_true(game.mission_play.visible and not game.menu.visible, m.id)
			assert_near(game.mission_play.abm.sim.t, 0.0, 1e-9, m.id)
			for label: Label in game.mission_play.find_children("*", "Label", true, false):
				assert_true(not label.text.contains("MISSION_") and not label.text.contains("%s") and not label.text.contains("%d"),
					"%s: texto por traduzir ou preencher: %s" % [m.id, label.text])
		game.open_menu()
		assert_true(game.mission_play == null and game.menu.visible, "volta ao menu"))


func test_decide_evaluate_and_keep_the_stars() -> void:
	_with_game(func(game: Game) -> void:
		game.open_mission(3)
		var play := game.mission_play
		_advance_to(play, 1.0)
		assert_true(play.decide(1, {"duration": 60}) and play.decide(0, {"rate": 0.3}), "decidiu")
		assert_true(not play.decide(0), "cada medida tem um limite de usos")
		assert_eq(play.abm.sim.config.actions.size(), 3, "trânsito e duas decisões")
		assert_near(play.decisions[0].start, 1.0, 1e-6, "vale a partir de hoje")
		play.finish_now()
		assert_true(play.result["stars"] >= 1, "estrelas: %s" % play.result["stars"])
		assert_eq(Progress.stars("farm"), int(play.result["stars"]), "estrelas guardadas")
		var text := play.result_text()
		assert_true(text.contains(tr("MISSION_ODE_CULLING")) and not text.contains("%"  + "d"), text)
		assert_true(not play.can_decide(0), "acabou")
		# Outra tentativa: outra rodada, do zero, com a mesma calibração.
		var c_bar := play.abm.c_bar
		var before := play.abm.sim.ev_t.slice(0, 5)
		play.retry()
		assert_true(play.result.is_empty() and play.decisions.is_empty() and play.can_decide(0), "recomeçou")
		assert_eq(play.abm.sim.config.actions.size(), 1, "só o evento da missão")
		_advance_to(play, 10.0)
		assert_true(play.abm.c_bar == c_bar, "mesmos contatos")
		assert_true(play.abm.sim.ev_t.slice(0, 5) != before, "outra epidemia"))


## O plano gravado na tela recebe a mesma nota que o mesmo plano avaliado fora dela.
func test_idle_run_reports_failure_and_ode() -> void:
	_with_game(func(game: Game) -> void:
		game.open_mission(0)
		var play := game.mission_play
		play.finish_now()
		assert_eq(play.result["successes"], play.mission.idle_successes, "sem decisões: a nota de não agir")
		assert_eq(play.result["stars"], 0)
		assert_eq(Progress.stars("doses"), 0, "avaliada, sem estrelas")
		play.retry()
		play.decide(0, {"stock": 200, "rate": 40, "site": "work"})
		play.finish_now()
		for entry in play._chart._series:
			assert_true(not String(entry["name"]).begins_with("MISSION_"), "legenda: %s" % entry["name"])
		assert_true(play.result_text().contains(tr("WARN_VACCINE_SITE")), "a EDO não conhece o lugar"))


func test_leaving_during_the_evaluation_is_safe() -> void:
	_with_game(func(game: Game) -> void:
		game.open_mission(4)
		var play := game.mission_play
		play.abm.sim.run()
		play._evaluate()
		assert_true(play.evaluation != null, "avaliando")
		game.open_menu()
		assert_true(game.mission_play == null, "saiu"))


func test_best_stars_are_kept() -> void:
	Progress.path = PROGRESS_TEST
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PROGRESS_TEST))
	assert_eq(Progress.stars("doses"), -1, "nunca avaliada")
	Progress.mark("sir")
	Progress.mark_stars("doses", 2)
	Progress.mark_stars("doses", 1)
	assert_eq(Progress.stars("doses"), 2, "vale a melhor")
	assert_eq(Progress.done(), ["sir"], "os tutoriais continuam lá")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PROGRESS_TEST))
	Progress.path = "user://progresso.json"


func test_exhausted_budget_is_explained() -> void:
	_with_game(func(game: Game) -> void:
		game.open_mission(2)
		var play := game.mission_play
		play.decide(0, {"place": "work", "duration": 14})
		play.finish_now()
		assert_true(not play.result_text().contains(tr("MISSION_ODE_BUDGET")), "sobrou")
		play.retry()
		play.decide(0, {"place": "work", "duration": 42})
		play.decide(0, {"place": "school", "duration": 42})
		play.finish_now()
		assert_true(play.result_text().contains(tr("MISSION_ODE_BUDGET")), "acabou: %s" % Mission.spent(play.abm.sim, "home_days")))


## A32: com duas espécies, a frase da EDO fala das pessoas da meta, e não dos bovinos.
func test_ode_text_is_about_the_species_of_the_goal() -> void:
	_with_game(func(game: Game) -> void:
		game.open_mission(1)
		var play := game.mission_play
		play.decide(0, {"duration": 30})
		play.decide(1, {"stock": 180, "rate": 20})
		play.finish_now()
		var ode := play._ode
		var people := Summary.ever_infected(ode.model, ode.recorder, 1)
		var free := Summary.ever_infected(ode.model, ode.free_recorder, 1)
		print("    pessoas na EDO: %.2f sem medidas, %.3f com o plano" % [free, people])
		assert_true(people > 0.0 and people < 0.5 and free > 1.0, "pessoas")
		# As duas espécies somadas são os casos da EDO, pois ninguém começa infectado.
		assert_near(people + Summary.ever_infected(ode.model, ode.recorder, 0), ode.recorder.cumulative[-1], 1e-6, "soma")
		assert_true(play.result_text().contains(tr("MISSION_ODE_CASES") % [MissionPlay._mean(free), MissionPlay._mean(people)]),
			play.result_text())
		var names := play._chart._series.map(func(e: Dictionary) -> String: return e["name"])
		assert_true(names.has(tr("MISSION_SERIES_PLAN") + tr("MISSION_SERIES_ALL")), "legenda: %s" % [names]))
