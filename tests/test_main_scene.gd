extends TestCase
## Teste de fumaça da interface: instancia a cena principal headless e
## percorre modelos e opções sem erros.


func _with_scene(body: Callable) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	tree.root.add_child(scene)
	body.call(scene)
	tree.root.remove_child(scene)
	scene.free()


func test_all_models_render() -> void:
	_with_scene(func(scene: Node) -> void:
		for i in scene.model_count():
			scene.select_model(i)
			assert_true(not scene.summary.is_empty(), "resumo calculado para o modelo %d" % i)
			assert_true(scene.recorder.t.size() > 1, "trajetória para o modelo %d" % i)
	)


func test_options_toggle() -> void:
	_with_scene(func(scene: Node) -> void:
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
	_with_scene(func(scene: Node) -> void:
		scene.values["t_max"] = 5000.0
		scene.values["dt"] = 0.01
		scene.recompute()
		assert_true(scene.recorder.t[scene.recorder.t.size() - 1] >= 4999.0, "horizonte completo")
		assert_true(scene.effective_dt >= 5000.0 / scene.MAX_STEPS - 1e-12, "Δt limitado")
	)
