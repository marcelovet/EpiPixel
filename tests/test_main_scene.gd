extends TestCase
## Teste de fumaça da interface: instancia a cena principal headless e
## percorre modelos e opções sem erros.


func _with_scene(body: Callable) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	tree.root.add_child(scene)
	await body.call(scene)
	tree.root.remove_child(scene)
	scene.free()


func test_all_models_render() -> void:
	await _with_scene(func(scene: Node) -> void:
		for i in scene.model_count():
			scene.select_model(i)
			assert_true(not scene.summary.is_empty(), "resumo calculado para o modelo %d" % i)
			assert_true(scene.recorder.t.size() > 1, "trajetória para o modelo %d" % i)
	)


func test_options_toggle() -> void:
	await _with_scene(func(scene: Node) -> void:
		var beta: float = scene.values["beta"]
		scene.set_density(true)
		assert_near(scene.values["beta"], beta / 1000.0, 1e-15, "β convertido para densidade")
		assert_near(scene.summary["r0_ngm"], 3.0, 1e-9, "R₀ preservado na conversão")
		scene.set_density(false)
		assert_near(scene.values["beta"], beta, 1e-12, "β convertido de volta")
		scene.set_vital(true)
		assert_true(scene.values["mu"] > 0.0, "μ ativado")
		scene.set_reparam(true)
		scene.set_vital(false)
		assert_near(scene.values["mu"], 0.0, 0.0, "μ zerado ao desligar")
		scene.set_chart_mode(1)
		scene.set_chart_mode(2)
		scene.set_cursor(50.0)
		assert_near(scene.cursor_t, 50.0, 1e-9, "cursor")
	)


func test_step_cap() -> void:
	await _with_scene(func(scene: Node) -> void:
		scene.values["t_max"] = 5000.0
		scene.values["dt"] = 0.01
		scene.recompute()
		assert_true(scene.recorder.t[scene.recorder.t.size() - 1] >= 4999.0, "horizonte completo")
		assert_true(scene.effective_dt >= 5000.0 / ScenarioRun.MAX_STEPS - 1e-12, "Δt limitado")
	)


func test_abm_runs_with_scene() -> void:
	await _with_scene(func(scene: Node) -> void:
		assert_true(scene.abm_enabled, "ABM ligado por padrão")
		assert_true(scene.abm.sim != null, "rodada visível criada")
		assert_true(scene.abm.contacts_mean > 0.0, "c̄ calibrado")
		scene.set_cursor(20.0)
		assert_true(scene.abm.sim.t >= 20.0 - 1e-9, "cursor avança o ABM")
		scene.set_cursor(5.0)
		assert_near(scene.cursor_t, scene.abm.sim.t, 1e-9, "não volta no tempo com ABM")
		scene.abm.advance(1.0, 1.0 / 60.0)
		for mode in 3:
			scene.set_chart_mode(mode)
		scene.restart_abm()
		assert_near(scene.abm.sim.t, 0.0, 1e-12, "reiniciar volta a t = 0")
	)


func test_abm_ensemble_in_scene() -> void:
	await _with_scene(func(scene: Node) -> void:
		scene._abm_panel.config.replicas = 3
		scene.values["t_max"] = 60.0
		scene.recompute()
		scene.abm.finish_ensemble_now()
		assert_true(not scene.abm.ensemble_result.is_empty(), "réplicas concluídas")
		assert_eq(scene.abm.ensemble_result["n"], 3, "3 réplicas")
		scene._update_abm_info()
		scene._abm_panel.set_calibrated(false, 0.02)
		scene.recompute()
		assert_near(scene.abm.config.p_contact, 0.02, 1e-12, "modo livre com p dado")
	)


func test_abm_limits_and_toggle() -> void:
	await _with_scene(func(scene: Node) -> void:
		scene.values["N"] = 6000.0
		scene.recompute()
		assert_true(scene.abm.sim == null, "ABM desligado acima de 5000 agentes")
		assert_true(scene._warnings.text.contains("5000"), "aviso exibido")
		scene.values["N"] = 1000.0
		scene.values["I0"] = 0.0
		scene.recompute()
		assert_true(scene.abm.sim != null, "I₀ = 0 não quebra")
		scene.set_abm_enabled(false)
		assert_true(scene.abm.sim == null, "ABM desligado")
		scene.set_cursor(50.0)
		assert_near(scene.cursor_t, 50.0, 1e-9, "cursor livre sobre a EDO")
	)


func test_closing_with_replicas_running() -> void:
	await _with_scene(func(scene: Node) -> void:
		scene._abm_panel.config.replicas = 40
		scene.recompute()
		scene.abm._pending_delay = 0.0
		scene.abm._process(0.01)
		assert_true(scene.abm.ensemble != null, "réplicas em andamento ao fechar")
	)


func test_far_seek_does_not_freeze() -> void:
	await _with_scene(func(scene: Node) -> void:
		scene.values["t_max"] = 5000.0
		scene.recompute()
		var start := Time.get_ticks_msec()
		scene.set_cursor(4000.0)
		var elapsed := Time.get_ticks_msec() - start
		assert_true(elapsed < 2500, "avanço síncrono limitado (%d ms)" % elapsed)
		assert_true(scene.abm.sim.t < 4000.0, "o restante fica para os próximos quadros")
		assert_true(scene._seek_target >= 4000.0, "alvo pendente")
		scene.restart_abm()
		assert_true(scene._seek_target < 0.0, "reiniciar cancela o avanço pendente")
	)


func _population_index(scene: Node, id: String) -> int:
	for i in scene.population_count():
		if scene.population_id(i) == id:
			return i
	return -1


func test_population_builds_species_series_and_indicators() -> void:
	await _with_scene(func(scene: Node) -> void:
		var idx := _population_index(scene, "caes_humanos")
		assert_true(idx > 0, "população de exemplo listada (0 = uma espécie)")
		scene.select_population(idx)
		assert_true(scene.population != null and scene.population.count() == 2, "duas espécies")
		assert_eq(scene.recorder.totals.size(), 6, "séries por espécie × compartimento")
		assert_eq((scene.summary["r0_species"] as PackedFloat64Array).size(), 2)
		assert_near(scene.summary["r0_species"][1], 0.0, 1e-12, "humanos: hospedeiro terminal")
		assert_true(scene.indicator_text("IND_R0_SPECIES").contains("0"), "R₀ por espécie exibido")
		assert_eq(scene.abm.rules.species, 2, "ABM com duas espécies")
		assert_eq(scene.abm.config.profile(0).movement, AbmConfig.Movement.LEVY, "perfil dos cães da população")
		scene.set_cursor(10.0)
		assert_true(scene.abm.sim.t >= 10.0 - 1e-9, "ABM multiespécie avança")
		for mode in 3:
			scene.set_chart_mode(mode)
		scene.set_density(true)
		assert_near(scene.summary["r0_ngm"], 0.45 / 0.2, 1e-9, "R₀ preservado na conversão da WAIFW")
		scene.set_density(false)
		scene.select_population(0)
		assert_true(scene.population == null, "volta a uma espécie")
		assert_eq(scene.recorder.totals.size(), 3)
		assert_eq(scene.abm.config.profiles.size(), 1, "um perfil")
	)


func test_waifw_edit_recomputes() -> void:
	await _with_scene(func(scene: Node) -> void:
		scene.select_population(_population_index(scene, "caes_humanos"))
		var before: float = scene.summary["r0_ngm"]
		scene.set_waifw(1, 1, 0.15)
		await scene.get_tree().process_frame
		await scene.get_tree().process_frame
		assert_true(scene.summary["r0_species"][1] > 0.0, "humanos passam a transmitir")
		assert_near(scene.summary["r0_ngm"], before, 1e-9, "sem humano → cão, o R₀ total é o maior dos blocos")
		scene.set_species_param(0, "gamma", 0.15)
		await scene.get_tree().process_frame
		await scene.get_tree().process_frame
		assert_near(scene.summary["r0_species"][0], 0.45 / 0.15, 1e-9, "γ dos cães editado")
	)


## Revisão A4/A7: o quadro e os indicadores mostram a referência sem espaço.
func test_reference_without_space_is_shown() -> void:
	await _with_scene(func(scene: Node) -> void:
		scene.abm.finish_ensemble_now()
		scene._refresh_abm_views()
		assert_true(scene.abm.ensemble_result.has("reference"), "referência calculada com as réplicas")
		assert_true(scene._abm_report.text.contains("Mesmo sem espaço"), "quadro: " + scene._abm_report.text)
		assert_true(scene.indicator_text("IND_ABM_R0").contains("a EDO prevê 2,6"), scene.indicator_text("IND_ABM_R0"))
		scene._abm_panel.config.profile(0).dispersion_k = 0.5
		scene.recompute()
		scene.abm.finish_ensemble_now()
		assert_true(not scene.abm.ensemble_result.has("reference"), "não vale com superespalhadores"))


## Nada pode ultrapassar a janela mínima (1280 × 720), com qualquer modelo e população.
func test_layout_fits_the_window() -> void:
	await _with_scene(func(scene: Node) -> void:
		for i in scene.population_count():
			scene.select_population(i)
			for m in scene.model_count():
				scene.select_model(m)
				await (Engine.get_main_loop() as SceneTree).process_frame
				await (Engine.get_main_loop() as SceneTree).process_frame
				var needed: float = scene._root.get_combined_minimum_size().x
				assert_true(needed <= 1280.0 - 16.0, "largura mínima %d com população %d e modelo %d" % [needed, i, m]))


## Cada mapa abre com um comportamento que serve nele, sem avisos de erro do ABM.
func test_every_map_runs_and_shows_places() -> void:
	await _with_scene(func(scene: Node) -> void:
		assert_true(scene.map_count() >= 4, "campo aberto e exemplos")
		for i in range(1, scene.map_count()):
			scene.select_map(i)
			assert_eq(scene.abm.error, "", scene.map_id(i))
			scene.set_cursor(15.0)
			assert_true(scene.indicator_text("IND_ABM_PLACES").contains("%"), "lugares: " + scene.map_id(i))
			assert_true(scene._abm_report.text.contains("Contatos repetidos"), "quadro: " + scene.map_id(i))
		scene.select_map(0)
		assert_eq(scene.abm.config.movement, AbmConfig.Movement.RANDOM_WALK, "de volta ao campo aberto")
		assert_true(not scene._indicators._values["IND_ABM_PLACES"].visible, "sem lugares no campo aberto"))


## A regra "mesma transmissão por contato" leva o β do mapa à EDO e ao R₀ do painel.
func test_contact_rule_changes_the_ode() -> void:
	await _with_scene(func(scene: Node) -> void:
		for i in scene.map_count():
			if scene.map_id(i) == "village":
				scene.select_map(i)
		assert_near(scene.summary["r0_ngm"], 3.0, 1e-9, "mesmos contatos: R₀ digitado")
		scene._abm_panel.config.contact_rule = AbmConfig.ContactRule.SAME_PER_CONTACT
		scene.recompute()
		assert_near(scene.summary["r0_ngm"], 3.0 * scene.abm.factors[0], 1e-9, "R₀ com o β do mapa")
		assert_true(scene.abm.factors[0] < 0.5, "a vila tem menos contatos que o campo aberto")
		assert_near(scene.abm.sim.implied_beta(), 0.3 * scene.abm.factors[0], 1e-9, "o ABM usa o mesmo β"))


func test_layout_fits_the_window_on_every_map() -> void:
	await _with_scene(func(scene: Node) -> void:
		for i in scene.population_count():
			scene.select_population(i)
			for m in scene.map_count():
				scene.select_map(m)
				for frame in 2:
					await (Engine.get_main_loop() as SceneTree).process_frame
				var needed: float = scene._root.get_combined_minimum_size().x
				assert_true(needed <= 1280.0 - 16.0, "largura mínima %d com população %d e mapa %d" % [needed, i, m]))


func test_erlang_stages_are_explained_in_the_equations() -> void:
	await _with_scene(func(scene: Node) -> void:
		scene.values["k_I"] = 5
		scene.recompute()
		assert_true(scene._equations.text.contains("k = 5 — 5 subestágios I₁…I_k"), scene._equations.text))


func test_actions_change_the_epidemic_and_show_their_effect() -> void:
	await _with_scene(func(scene: Node) -> void:
		var free: float = scene.summary["peak_value"]
		scene._actions_panel.load_scenario("mascara_isolamento")
		scene.recompute()
		assert_true(scene.summary["peak_value"] < 0.7 * free, "pico menor")
		assert_near(scene.summary["r0_ngm"], 3.0, 1e-9, "R₀ é o da epidemia sem medidas")
		assert_true(scene.recorder.rt[1999] < scene.recorder.rt[0], "Rₜ cai")
		scene.abm.finish_ensemble_now()
		scene._refresh_abm_views()
		assert_true(scene.indicator_text("IND_ACT_CASES").contains("ABM"), scene.indicator_text("IND_ACT_CASES"))
		assert_true(scene.indicator_text("IND_ACT_COSTS").contains("isoladas"), scene.indicator_text("IND_ACT_COSTS"))
		scene._actions_panel.clear_actions()
		scene.recompute()
		assert_near(scene.summary["peak_value"], free, 0.0, "sem medidas, tudo volta")
		scene._refresh_abm_views()
		assert_true(not scene._indicators._values["IND_ACT_CASES"].visible))


## Fechar lugares leva à EDO o β medido com eles fechados; sem mapa, a medida não se aplica.
func test_closure_reaches_the_ode() -> void:
	await _with_scene(func(scene: Node) -> void:
		scene._actions_panel.load_scenario("escola")
		scene.recompute()
		assert_true(scene._abm_panel.config.actions.is_empty(), "sem mapa, sem efeito")
		for i in scene.map_count():
			if scene.map_id(i) == "village":
				scene.select_map(i)
		assert_eq(scene._abm_panel.config.actions.size(), 1)
		var closed: float = R0Ngm.r0(scene.timeline.at(20.0))
		assert_true(closed < 2.8 and closed > 1.0, "R com a escola fechada: %.2f" % closed)
		assert_near(R0Ngm.r0(scene.timeline.at(60.0)), 3.0, 1e-9, "reaberta"))


## A16 e A17: o exemplo de abate só alcança o rebanho, não é oferecido onde só há pessoas, e a
## EDO exibida é a da epidemia sem medidas, com aviso.
func test_culling_in_the_interface() -> void:
	await _with_scene(func(scene: Node) -> void:
		var free: float = scene.summary["peak_value"]
		scene._actions_panel.load_scenario("abate")
		scene.recompute()
		assert_eq(scene._abm_panel.config.actions.size(), 1, "uma espécie genérica: disponível")
		assert_near(scene.summary["peak_value"], free, 0.0, "EDO sem medidas")
		assert_true(scene._warnings.text.contains(scene.tr("WARN_CULLING")))
		scene.abm.finish_ensemble_now()
		scene._refresh_abm_views()
		assert_true(scene.indicator_text("IND_ACT_CASES").contains("quem mora com quem"), scene.indicator_text("IND_ACT_CASES"))
		assert_true(scene._abm_report.text.contains(scene.tr("REPORT_CULLING")))
		for i in scene.map_count():
			if scene.map_id(i) == "village":
				scene.select_map(i)
		assert_true(scene._abm_panel.config.actions.is_empty(), "moradores da vila: indisponível"))


func test_culling_targets_only_livestock() -> void:
	var panel := ActionsPanel.new()
	panel._ready()
	var names := PackedStringArray(["SPECIES_CATTLE", "SPECIES_HUMAN"])
	var available := []
	available.resize(ActionsPanel.KIND_KEYS.size())
	available.fill(true)
	panel.setup(names, available, PackedByteArray([1, 0]), PackedByteArray([0, 1]))
	var a := panel.add_action(Intervention.Kind.CULLING)
	assert_eq(panel.targets_for(a), [-1, 0], "todas as que podem ser abatidas, ou só bovinos")
	assert_eq(panel.effective().size(), 1)
	a.species = 1
	assert_eq(panel.effective().size(), 0, "alvo guardado de outra população")
	assert_eq(panel.targets_for(panel.add_action(Intervention.Kind.ISOLATION)), [-1, 0, 1])
	assert_eq(panel.targets_for(panel.add_action(Intervention.Kind.MASK)), [-1, 1], "máscara: só pessoas")
	panel.load_scenario("festa")
	assert_eq(panel.actions[0].species, 1, "festa de pessoas, não de bovinos")
	panel.free()
	for path in Population.list_files():
		var pop := Population.load_file(path)
		for g in pop.count():
			assert_eq(pop.cullable[g] == 1, pop.species_ids[g] == "cattle", "%s em %s" % [pop.species_ids[g], pop.id])
			assert_eq(pop.people[g] == 1, pop.species_ids[g] == "human", "%s em %s" % [pop.species_ids[g], pop.id])


## A19: IC do quociente pelo método delta, com a covariância entre as réplicas.
func test_ratio_interval_uses_the_covariance() -> void:
	var cases := PackedFloat64Array([100.0, 200.0, 50.0, 400.0])
	var averted := PackedFloat64Array([70.0, 140.0, 35.0, 280.0])
	var exact := IndicatorsPanel._ratio_ci(averted, cases)
	assert_near(exact.x, 0.7, 1e-6)
	assert_near(exact.z - exact.y, 0.0, 1e-6, "proporção constante: sem incerteza")
	averted[0] = 90.0
	var r := IndicatorsPanel._ratio_ci(averted, cases)
	var ratio := 545.0 / 750.0
	var ss := 0.0
	for i in 4:
		ss += ((averted[i] - ratio * cases[i]) / 187.5) ** 2
	assert_near(r.z - r.x, 3.182446 * sqrt(ss / 3.0 / 4.0), 1e-5, "t de Student com 3 graus de liberdade")


## Comportamentos e eventos: cada exemplo tem o efeito esperado na EDO, no mapa certo.
func test_behavior_scenarios_in_the_interface() -> void:
	await _with_scene(func(scene: Node) -> void:
		var free: Dictionary = scene.summary.duplicate()
		var cases: float = scene.recorder.cumulative[-1]
		var after := func(id: String) -> float:
			scene._actions_panel.load_scenario(id)
			scene.recompute()
			assert_eq(scene._abm_panel.config.actions.size(), scene._actions_panel.actions.size(), id + ": disponível")
			return scene.recorder.cumulative[-1]
		assert_true(after.call("ondas") < 0.8 * cases, "medo evita casos")
		assert_true(after.call("festa") > cases, "aglomeração aumenta")
		assert_true(after.call("cansaco") < cases, "máscara que cansa ainda ajuda")
		after.call("barreira")
		assert_near(scene.summary["r0_ngm"], free["r0_ngm"], 1e-9)
		scene._actions_panel.load_scenario("transito")
		scene.recompute()
		assert_true(scene._abm_panel.config.actions.is_empty(), "trânsito precisa de baias")
		for i in scene.map_count():
			if scene.map_id(i) == "pens":
				scene.select_map(i)
		assert_eq(scene._abm_panel.config.actions.size(), 1)
		assert_near(scene.summary["event_cases"], 0.0, 1e-6, "a EDO não vê o trânsito")
		assert_true(not scene.summary.has("averted"), "só um evento: nada a evitar")
		for i in scene.map_count():
			if scene.map_id(i) == "village":
				scene.select_map(i)
		scene._actions_panel.clear_actions()
		var a: Intervention = scene._actions_panel.add_action(Intervention.Kind.SELF_ISOLATION)
		a.efficacy = 0.0
		scene.recompute()
		var used: float = scene.timeline.models[0].modifiers.isolations[0][0].efficacy
		assert_true(used > 0.05 and used < 0.95, "eficácia vinda do mapa: %.2f" % used))


## A24: com viajantes e barreira, o percentual é o que a barreira evita, e o efeito dos
## viajantes aparece à parte. Sem casos para comparar (I₀ = 0 e sem viajantes), não há percentual.
func test_effect_of_a_measure_during_an_event() -> void:
	await _with_scene(func(scene: Node) -> void:
		scene.values["I0"] = 0
		scene._actions_panel.load_scenario("barreira")
		scene.recompute()
		var full: float = scene.recorder.cumulative[-1]
		var free: float = scene.free_recorder.cumulative[-1]
		assert_true(free > full and full > 0.0, "%.0f sem barreira, %.0f com" % [free, full])
		assert_near(scene.summary["averted"], free - full, 1e-9)
		assert_near(scene.summary["event_cases"], free, 1e-9, "sem viajantes, nenhum caso")
		scene.abm.finish_ensemble_now()
		scene._refresh_abm_views()
		assert_true(scene.indicator_text("IND_ACT_CASES").contains("%"), scene.indicator_text("IND_ACT_CASES"))
		assert_true(scene.indicator_text("IND_EVENT_CASES").contains("+"), scene.indicator_text("IND_EVENT_CASES"))
		scene._actions_panel.actions.remove_at(0)
		scene.recompute()
		scene.abm.finish_ensemble_now()
		scene._refresh_abm_views()
		for key: String in ["IND_ACT_CASES", "IND_ACT_PEAK"]:
			var text: String = scene.indicator_text(key)
			assert_true(text.contains("—") and not text.contains("%"), text))


## A22 e A23 na interface: indisponível só com animais, e aviso com aglomerações simultâneas.
func test_people_only_actions_in_the_interface() -> void:
	await _with_scene(func(scene: Node) -> void:
		for k in 2:
			scene._actions_panel.add_action(Intervention.Kind.GATHERING)
		scene.recompute()
		assert_true(scene._warnings.text.contains(scene.tr("WARN_GATHERINGS")), "duas ao mesmo tempo")
		scene._actions_panel.load_scenario("ondas")
		for i in scene.population_count():
			if scene.population_id(i) == "fauna_bovinos":
				scene.select_population(i)
		scene.recompute()
		assert_true(scene._abm_panel.config.actions.is_empty(), "medo não se aplica a animais"))


## Com uma espécie, quem vive em baia ou rebanho é animal: abate sim, ações de pessoas não.
func test_generic_individuals_in_pens_are_animals() -> void:
	await _with_scene(func(scene: Node) -> void:
		for kind: Intervention.Kind in [Intervention.Kind.MASK, Intervention.Kind.FEAR, Intervention.Kind.SELF_ISOLATION,
				Intervention.Kind.GATHERING, Intervention.Kind.CULLING]:
			scene._actions_panel.add_action(kind)
		scene.recompute()
		assert_eq(scene._abm_panel.config.actions.size(), 5, "campo aberto: genéricos")
		for i in scene.map_count():
			if scene.map_id(i) == "pens":
				scene.select_map(i)
		var left: Array = scene._abm_panel.config.actions.map(func(a: Intervention) -> int: return a.kind)
		assert_eq(left, [Intervention.Kind.CULLING], "granja"))


## Com abate, a EDO não mostra o efeito das medidas, mas mostra o dos eventos.
func test_event_effect_with_culling() -> void:
	await _with_scene(func(scene: Node) -> void:
		var free: float = scene.recorder.cumulative[-1]
		scene._actions_panel.load_scenario("festa")
		scene.recompute()
		var effect: float = scene.summary["event_cases"]
		var peak: float = scene.summary["event_peak"]
		scene._actions_panel.add_action(Intervention.Kind.CULLING)
		scene.recompute()
		assert_true(effect > 0.0 and peak > 0.0)
		assert_near(scene.summary["event_cases"], effect, 1e-9)
		assert_near(scene.summary["event_peak"], peak, 1e-9)
		assert_true(is_nan(scene.summary["averted"]))
		assert_near(scene.recorder.cumulative[-1], free, 1e-9, "a EDO exibida é a sem nenhuma ação"))


## Quantil 97,5% da t de Student, contra a tabela.
func test_student_t_quantile() -> void:
	var table := {1: 12.706205, 2: 4.302653, 3: 3.182446, 5: 2.570582, 9: 2.262157, 10: 2.228139, 19: 2.093024, 39: 2.022691, 99: 1.984217, 100000: 1.959988}
	for df: int in table:
		assert_near(IndicatorsPanel._t975(df), table[df], 5e-4, "%d graus de liberdade" % df)


func _mouse(position: Vector2, pressed: Variant) -> InputEvent:
	if pressed == null:
		var motion := InputEventMouseMotion.new()
		motion.position = position
		motion.button_mask = MOUSE_BUTTON_MASK_LEFT
		return motion
	var click := InputEventMouseButton.new()
	click.position = position
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = pressed
	return click


## Arrastar a marca no gráfico muda o dia da ação no painel, na EDO e no ABM.
func test_dragging_a_mark_moves_the_action() -> void:
	await _with_scene(func(scene: Node) -> void:
		var a: Intervention = scene._actions_panel.add_action(Intervention.Kind.MASK)
		a.start = 20.0
		a.delay = 5.0
		scene.recompute()
		var peak: float = scene.summary["peak_value"]
		var chart: LineChart = scene._chart
		chart.size = Vector2(700, 300)
		var plot := chart._plot_rect()
		var at := func(t: float) -> Vector2:
			return Vector2(plot.position.x + t / float(scene.values["t_max"]) * plot.size.x, plot.get_center().y)
		chart._gui_input(_mouse(at.call(25.0) + Vector2(2, 0), true))
		chart._gui_input(_mouse(at.call(35.0) + Vector2(2, 0), null))
		assert_near(a.start, 30.0, 1e-9, "10 dias para a direita")
		assert_near(a.delay, 5.0, 1e-9, "o atraso não muda")
		assert_near(scene._actions_panel._start_spins[a].value, 30.0, 1e-9, "painel")
		scene.recompute()
		assert_near(chart.marks[0]["t"], 35.0, 1e-9, "marca redesenhada")
		assert_true(scene.summary["peak_value"] > peak, "agir depois: pico maior na EDO")
		assert_near(scene.abm.sim.config.actions[0].start, 30.0, 1e-9, "ABM")
		# Antes do dia 0 não vai; ao soltar, o ponteiro volta a mover o cursor.
		chart._gui_input(_mouse(at.call(0.0), null))
		assert_near(a.start, 0.0, 1e-9, "limite")
		chart._gui_input(_mouse(at.call(0.0), false))
		scene.recompute()
		var asked := []
		chart.cursor_requested.connect(func(t: float) -> void: asked.append(t))
		chart._gui_input(_mouse(at.call(60.0), true))
		assert_true(asked.size() == 1 and a.start == 0.0, "clique fora da marca move o cursor")
	)


func test_vaccination_by_place_in_the_interface() -> void:
	await _with_scene(func(scene: Node) -> void:
		for i in scene.model_count():
			if ModelLoader.load_model(scene._paths[i]).id == "sirv_aon":
				scene.select_model(i)
		var a: Intervention = scene._actions_panel.add_action(Intervention.Kind.VACCINATION)
		var labels := func() -> Array:
			return scene._actions_panel.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text)
		scene.recompute()
		assert_true(not labels.call().has(tr("ACTION_SITE")), "sem lugares, sem escolha")
		scene.select_map(range(scene.map_count()).filter(func(i: int) -> bool: return scene.map_id(i) == "village")[0])
		scene.recompute()
		assert_true(labels.call().has(tr("ACTION_SITE")), "com rotina, escolhe o lugar")
		assert_true(not scene._warnings.text.contains(tr("WARN_VACCINE_SITE")), "sem aviso para todos")
		a.site = WorldMap.Kind.SCHOOL
		scene.recompute()
		assert_true(scene._warnings.text.contains(tr("WARN_VACCINE_SITE")), "a EDO não conhece o lugar")
	)


## Com ações, o estado é dividido entre quem adere e quem não; o diagrama soma as partes.
func test_diagram_totals_match_the_chart_with_actions() -> void:
	await _with_scene(func(scene: Node) -> void:
		scene.set_abm_enabled(false)
		scene._actions_panel.load_scenario("mascara_isolamento")
		scene.recompute()
		for day: float in [0.0, 30.0, 100.0]:
			scene.set_cursor(day)
			var at: int = scene.recorder.index_at(day)
			for c in scene.definition.compartments.size():
				assert_near(scene._diagram._totals[c], scene.recorder.totals[c][at], 1e-6, "dia %d, compartimento %d" % [day, c]))


## O pico do SIS só se aproxima do platô; com várias espécies, a soma esconde quem adoece.
func test_summary_tells_equilibrium_and_species() -> void:
	await _with_scene(func(scene: Node) -> void:
		scene.set_abm_enabled(false)
		assert_true(not scene._summary.text.contains("equilíbrio"), "SIR: %s" % scene._summary.text)
		scene.load_scenario(Scenario.from_dict({"model": "sis"}))
		assert_true(scene._summary.text.contains("equilíbrio com 667 infecciosos"), scene._summary.text)
		scene.load_scenario(Scenario.from_dict({"model": "sir", "population": "bovinos_humanos"}))
		for g in scene.population.species_names.size():
			var top := AbmMetrics.peak(Summary.infectious_series(scene.model, scene.recorder, g), scene.recorder.t)
			var part := "%s, pico de %s no dia %s" % [tr(scene.population.species_names[g]), Fmt.num(top.y, 0), Fmt.num(top.x, 0)]
			assert_true(scene._summary.text.contains(part), "%s em %s" % [part, scene._summary.text]))
