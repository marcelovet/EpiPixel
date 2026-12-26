extends SceneTree
## Harness da revisão da Fase 5 (Dados): exporta uma rodada do Laboratório para SAIDA (pasta).
## MODELO, POP, CENARIO (id de data/cenarios), DIA (0 = até o fim), SEED e REPS (padrão 0).


func _initialize() -> void:
	TranslationServer.set_locale("pt_BR")
	var lab: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(lab)
	await process_frame
	var d := {"model": OS.get_environment("MODELO") if OS.get_environment("MODELO") != "" else "sir"}
	if OS.get_environment("POP") != "":
		d["population"] = OS.get_environment("POP")
	if OS.get_environment("CENARIO") != "":
		d = JSON.parse_string(FileAccess.get_file_as_string("res://data/cenarios/%s.json" % OS.get_environment("CENARIO")))
	var s := Scenario.from_dict(d)
	if s.error != "":
		print("ERRO ", s.error)
	s.config.replicas = int(OS.get_environment("REPS"))
	if OS.get_environment("SEED") != "":
		s.config.seed = int(OS.get_environment("SEED"))
	lab.load_scenario(s)
	if s.config.replicas > 0:
		lab.abm.finish_ensemble_now()
	var day := float(OS.get_environment("DIA"))
	while not lab.abm.sim.done() and (day <= 0.0 or lab.abm.sim.t < day - 1e-6):
		lab.abm.sim.step()
	var out: String = OS.get_environment("SAIDA")
	DirAccess.make_dir_recursive_absolute(out)
	var files: Dictionary = lab.run_export().files()
	for name: String in files:
		FileAccess.open(out.path_join(name), FileAccess.WRITE).store_string(files[name])
	# O que o painel de indicadores mostra (R₀ emergente e valor esperado).
	if s.config.replicas > 0:
		lab._refresh_abm_report() if lab.has_method("_refresh_abm_report") else await create_timer(1.0).timeout
		var labels: Array = lab.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text)
		for i in labels.size():
			if labels[i].contains("emergente"):
				print("PAINEL ", labels.slice(i, i + 2))
		print("R0 emergente por réplica: média ", IndicatorsPanel._mean_ci(lab.abm.ensemble_result["r0_emergent"]))
	print("OK ", out, " t=", lab.abm.sim.t, " casos=", lab.abm.sim.case_agent.size())
	quit()
