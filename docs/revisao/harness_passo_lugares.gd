extends SceneTree
## Revisão da Fase 3b: a fração das infecções em casa e o pico mudam com metade do Δt?
## Mesma configuração de test_half_time_step_keeps_peaks_and_places, com a seed em SEED.
## Uso: SEED=101 GODOT --headless --path . -s res://docs/revisao/harness_passo_lugares.gd
## O erro-padrão sai da variação entre seeds: infecções da mesma rodada não são independentes.
const SimTests := preload("res://tests/test_abm_sim.gd")

func _initialize() -> void:
	var seed := int(OS.get_environment("SEED"))
	for dt: float in [0.1, 0.05]:
		var c := AbmConfig.new()
		c.set_map(WorldMap.load_file("res://data/mapas/vila.json"))
		c.movement = AbmConfig.Movement.ROUTINE
		c.seed = seed
		var rules := SimTests.rules_for("sir", {"N": 600, "I0": 20})
		var c_bar := AbmCalibration.measure(rules, c, dt, seed)
		var e := Ensemble.new(rules, c, dt, 90.0, c_bar, 240)
		e.start()
		e.wait()
		var total := 0.0
		for v in e.result["places"]:
			total += v
		print("RES %d %.2f %.6f %.4f %.5f" % [seed, dt, e.result["places"][WorldMap.Kind.HOME] / total,
			IndicatorsPanel._mean_ci(e.result["peaks"]).x, c_bar[0]])
	quit()
