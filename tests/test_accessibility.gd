extends TestCase
## Idiomas, tamanho do texto e teclado nas telas de verdade.

const WINDOW := Vector2(1280, 720)


## Abre o jogo com as opções dadas e devolve tudo ao normal depois.
func _with_game(options: Dictionary, body: Callable) -> void:
	Progress.path = "user://progresso_acessibilidade.json"
	for key: String in options:
		match key:
			"locale": Settings.locale = options[key]
			"text_scale": Settings.text_scale = options[key]
			"less_motion": Settings.less_motion = options[key]
	Settings.save()
	var tree := Engine.get_main_loop() as SceneTree
	var game := Game.new()
	tree.root.add_child(game)
	await tree.process_frame
	await body.call(game)
	tree.root.remove_child(game)
	game.queue_free()
	Settings.locale = "pt_BR"
	Settings.text_scale = 1.0
	Settings.less_motion = false
	Settings.save()
	GameUi.keyboard = false
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.path))


func _frames(n: int) -> void:
	for i in n:
		await (Engine.get_main_loop() as SceneTree).process_frame


func _key(code: Key, shift := false) -> void:
	var root := (Engine.get_main_loop() as SceneTree).root
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.shift_pressed = shift
		event.pressed = pressed
		root.push_input(event)
	await _frames(1)


func _check_fits(lab: Control, what: String) -> void:
	var need: Vector2 = lab._root.get_combined_minimum_size()
	assert_true(need.x <= WINDOW.x - 16.0 and need.y <= WINDOW.y - 16.0, "%s: precisa de %s" % [what, need])


## O Laboratório cabe na janela mínima em qualquer língua e tamanho de letra.
func test_lab_fits_in_every_language_and_size() -> void:
	for locale: String in Settings.LOCALES:
		for scale: float in Settings.TEXT_SCALES:
			await _with_game({"locale": locale, "text_scale": scale}, func(game: Game) -> void:
				game.open_lab()
				var lab: Control = game.lab
				var tag := "%s %d%%" % [locale, int(100 * scale)]
				for m in lab._model_select.item_count:
					lab.select_model(m)
					await _frames(2)
					_check_fits(lab, "%s, modelo %d" % [tag, m])
				lab.select_model(0)
				for i in lab._pop_select.item_count:
					lab.select_population(i)
					await _frames(2)
					_check_fits(lab, "%s, população %d" % [tag, i])
					assert_true(lab._chart._plot_rect().size.y >= 50.0, "%s, população %d: gráfico com %d px" % [tag, i, lab._chart._plot_rect().size.y])
				lab.select_population(0)
				for i in lab.map_count():
					lab.select_map(i)
					await _frames(2)
					_check_fits(lab, "%s, mapa %d" % [tag, i]))


## Menu, Comparador, tutoriais e missões: a largura cabe, e o que passar da altura rola.
func test_other_screens_fit() -> void:
	for locale: String in Settings.LOCALES:
		for scale: float in Settings.TEXT_SCALES:
			await _with_game({"locale": locale, "text_scale": scale}, func(game: Game) -> void:
				var tag := "%s %d%%" % [locale, int(100 * scale)]
				await _frames(2)
				_check_page(game.menu, tag + ", menu")
				game.open_comparator()
				await _frames(2)
				_check_page(game.comparator, tag + ", Comparador")
				for i in game.tutorials.size():
					game.open_tutorial(i)
					await _frames(2)
					_check_fits(game.guided, "%s, tutorial %d" % [tag, i])
				for i in game.missions.size():
					game.open_mission(i)
					await _frames(2)
					_check_page(game.mission_play, "%s, missão %d" % [tag, i]))


func _check_page(page: Control, what: String) -> void:
	var scroll: ScrollContainer = page.find_children("*", "ScrollContainer", true, false)[0]
	var need := (scroll.get_child(0) as Control).get_combined_minimum_size()
	assert_true(need.x <= WINDOW.x - 16.0, "%s: largura %d" % [what, need.x])
	assert_true(need.y <= WINDOW.y - 16.0 or Settings.text_scale >= 1.25, "%s: altura %d" % [what, need.y])


## Trocar uma opção refaz as telas e mantém o cenário do Laboratório.
func test_changing_the_language_keeps_the_scenario() -> void:
	await _with_game({}, func(game: Game) -> void:
		game.open_lab()
		game.lab.select_model(1)
		game.lab.values["beta"] = 0.45
		game.lab.recompute()
		var before: String = game.lab.scenario().to_json()
		game.open_menu()
		var option: OptionButton = game.menu.options["locale"]
		option.grab_focus()
		option.select(1)
		option.item_selected.emit(1)
		await _frames(2)
		assert_eq(TranslationServer.get_locale(), "en")
		assert_true(game.menu.options["locale"].has_focus(), "o foco continua no idioma")
		assert_eq(game.menu.find_children("*", "Label", true, false).filter(func(l: Label) -> bool: return l.text == "Tutorials").size(), 1)
		assert_eq(game.lab.scenario().to_json(), before, "cenário")
		assert_true(FileAccess.get_file_as_string(Settings.path).contains("\"en\""), "gravado"))


func test_keyboard_moves_cursor_and_time() -> void:
	await _with_game({}, func(game: Game) -> void:
		game.open_lab()
		var lab: Control = game.lab
		lab.set_abm_enabled(false)
		await _frames(2)
		lab._chart.grab_focus()
		await _key(KEY_RIGHT)
		await _key(KEY_RIGHT, true)
		await _key(KEY_LEFT)
		assert_near(lab.cursor_t, 10.0, 1e-6, "1 + 10 − 1")
		await _key(KEY_END)
		assert_near(lab.cursor_t, lab.recorder.t[-1], 1e-6, "fim")
		await _key(KEY_HOME)
		assert_near(lab.cursor_t, 0.0, 1e-6, "começo")
		await _key(KEY_PERIOD)
		assert_near(lab.cursor_t, 1.0, 1e-6, "ponto")
		await _key(KEY_SPACE)
		assert_true(lab.playing, "espaço toca")
		await _key(KEY_SPACE)
		assert_true(not lab.playing, "espaço pausa"))


func test_keyboard_walks_through_the_infected() -> void:
	await _with_game({}, func(game: Game) -> void:
		game.open_lab()
		var lab: Control = game.lab
		await _frames(2)
		lab._world.grab_focus()
		var seen := {}
		for k in 5:
			await _key(KEY_RIGHT)
			seen[lab._world._focused] = true
		assert_eq(seen.size(), 5, "os cinco casos iniciais")
		var last: int = lab._world._focused
		await _key(KEY_RIGHT)
		assert_true(seen.has(lab._world._focused), "volta ao primeiro")
		await _key(KEY_LEFT)
		assert_eq(lab._world._focused, last, "seta para trás")
		await _key(KEY_ENTER)
		assert_eq(lab._inspector.agent, last, "ficha")
		assert_true(lab._inspector.visible))


func test_less_motion_keeps_individuals_still_between_steps() -> void:
	await _with_game({"less_motion": true}, func(game: Game) -> void:
		game.open_lab()
		var world: WorldView = game.lab._world
		game.lab.abm.sim.step()
		world.show_sim(game.lab.abm.sim, 0.3)
		assert_near(world._position(0).x, game.lab.abm.sim.px[0], 1e-6))


func test_controls_have_names_for_screen_readers() -> void:
	await _with_game({}, func(game: Game) -> void:
		game.open_lab()
		await _frames(3)
		var checked := 0
		for c: Control in game.find_children("*", "Control", true, false):
			if c.focus_mode != Control.FOCUS_ALL or c is ScrollContainer or c is RichTextLabel or not c.is_visible_in_tree():
				continue
			checked += 1
			var text: Variant = c.get("text")
			assert_true(c.accessibility_name != "" or (c is Button and not c is OptionButton and str(text) != ""), str(c.get_path()))
		assert_true(checked > 25, "controles: %d" % checked)
		assert_true(game.lab._chart.accessibility_description.contains("302"), game.lab._chart.accessibility_description))


## Um tutorial inteiro só com o teclado: Tab, Enter, setas e espaço.
func test_a_tutorial_without_the_mouse() -> void:
	await _with_game({}, func(game: Game) -> void:
		var first := game.menu.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text.begins_with("1. SIR"))[0] as Button
		for k in 10:
			if first.has_focus():
				break
			await _key(KEY_TAB)
		assert_true(first.has_focus(), "Tab chega ao primeiro tutorial")
		await _key(KEY_ENTER)
		await _frames(3)
		assert_true(game.panel != null, "abriu o tutorial")
		var guard := 0
		while game.panel != null and game.panel.index < game.panel.tutorial.steps.size() + game.panel.tutorial.quiz.size() and guard < 400:
			guard += 1
			var panel := game.panel
			var owner_ := game.get_viewport().gui_get_focus_owner()
			assert_true(owner_ != null, "passo %d sem foco" % panel.index)
			if owner_ == null:
				break
			if panel.can_advance() or panel.index >= panel.tutorial.steps.size() or panel.tutorial.steps[panel.index]["type"] != "do":
				# Próximo, ou uma alternativa; a já tentada fica desligada, e Tab leva à seguinte.
				if owner_ is Button and (owner_ as Button).disabled:
					await _key(KEY_TAB)
				else:
					await _key(KEY_ENTER)
			elif owner_ is HSlider:
				await _key(KEY_RIGHT)
			else:
				if not game.guided.playing:
					game.guided.speed = 16.0
					await _key(KEY_SPACE)
				await _frames(20)
		assert_eq(Progress.done(), ["sir"], "tutorial concluído em %d ações" % guard))


## Uma missão até a avaliação só com o teclado, com uma decisão no dia 0.
func test_a_mission_without_the_mouse() -> void:
	await _with_game({}, func(game: Game) -> void:
		for k in 20:
			if game.menu._mission_buttons[0].has_focus():
				break
			await _key(KEY_TAB)
		assert_true(game.menu._mission_buttons[0].has_focus(), "Tab chega à primeira missão")
		await _key(KEY_ENTER)
		await _frames(3)
		var play := game.mission_play
		assert_true(play != null, "abriu a missão")
		var button: Button = play._tools[0]["button"]
		for k in 60:
			if button.has_focus():
				break
			await _key(KEY_TAB)
		assert_true(button.has_focus(), "Tab chega ao botão de decidir")
		await _key(KEY_ENTER)
		assert_eq(play.decisions.size(), 1, "decisão tomada")
		for k in 60:
			if play._rush.has_focus():
				break
			await _key(KEY_TAB)
		await _key(KEY_ENTER)
		for k in 20000:
			if not play.result.is_empty():
				break
			await _frames(1)
		assert_true(not play.result.is_empty(), "avaliada")
		await _frames(2)
		assert_true(game.get_viewport().gui_get_focus_owner() is Button, "o foco vai para o resultado"))
