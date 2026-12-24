extends TestCase
## Níveis do mapa, câmera, clique e ficha do indivíduo, na cena principal.


func _with_scene(body: Callable) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	tree.root.add_child(scene)
	await body.call(scene)
	tree.root.remove_child(scene)
	scene.free()


func _frames(count: int) -> void:
	for k in count:
		await (Engine.get_main_loop() as SceneTree).process_frame


func test_levels_fit_the_window_on_every_map() -> void:
	await _with_scene(func(scene: Node) -> void:
		for m in scene.map_count():
			scene.select_map(m)
			for level in [WorldView.Level.ENLARGED, WorldView.Level.CLOSE, WorldView.Level.OVERVIEW]:
				scene.set_world_level(level)
				scene.set_cursor(scene.cursor_t + 1.0)
				await _frames(3)
				var needed: Vector2 = scene._root.get_combined_minimum_size()
				assert_true(needed.x <= 1264.0 and needed.y <= 704.0, "%s no mapa %d, nível %d" % [needed, m, level]))


func test_level_does_not_touch_the_run() -> void:
	await _with_scene(func(scene: Node) -> void:
		scene.set_cursor(20.0)
		var sim: AbmSim = scene.abm.sim
		var before := [sim.px.duplicate(), sim.comp.duplicate(), sim.t, sim.rng.randf()]
		for level in [1, 2, 0]:
			scene.set_world_level(level)
			await _frames(2)
		assert_true(scene.abm.sim == sim and [sim.px, sim.comp, sim.t] == before.slice(0, 3), "mesma rodada")
		assert_true(scene._chart.get_parent() == scene._center and scene._side_panels.all(func(p: Control) -> bool: return p.visible), "painéis de volta"))


func test_view_and_world_coordinates_agree() -> void:
	await _with_scene(func(scene: Node) -> void:
		var world: WorldView = scene._world
		for level in [0, 1, 2]:
			scene.set_world_level(level)
			world.move_camera(Vector2(5, 3))
			var p := Vector2(100, 70)
			assert_true(world.to_view(world.to_world(p)).is_equal_approx(p), "ida e volta no nível %d" % level)
			assert_eq(world.camera, Vector2(5, 3) if level == 2 else Vector2.ZERO, "só o aproximado rola")
		world.move_camera(Vector2(999, 999))
		assert_eq(world.to_world(WorldView.LARGE_VIEW), Vector2(32, 18), "a câmera não sai do mundo"))


func test_click_opens_the_history_and_marks_the_chain() -> void:
	await _with_scene(func(scene: Node) -> void:
		scene.set_cursor(30.0)
		var sim: AbmSim = scene.abm.sim
		var id := sim.ev_infectee[0]
		var world: WorldView = scene._world
		for level in [0, 1]:
			scene.set_world_level(level)
			assert_true(world.agent_at(world.to_view(world._position(id))) >= 0, "há alguém no ponto clicado")
			scene.inspect(id)
			assert_true(scene._inspector.is_visible_in_tree(), "ficha à vista no nível %d" % level)
		assert_true(scene._inspector.text.contains("pelo nº %d" % sim.ev_infector[0]), scene._inspector.text)
		assert_true(world._chain.has(sim.ev_infector[0]), "quem o infectou está destacado")
		scene.inspect(sim.index_ids[0])
		assert_true(scene._inspector.text.contains("Caso inicial"), "caso inicial")
		scene.recompute()
		assert_true(not scene._inspector.visible and world._selected == -1, "rodada nova: ficha fechada"))


func test_rural_village_in_the_interface() -> void:
	await _with_scene(func(scene: Node) -> void:
		for i in scene.population_count():
			if scene.population != null and scene.population.id == "vila_rural":
				break
			scene.select_population(i)
		assert_eq(scene.population.id, "vila_rural")
		assert_eq(scene.abm.error, "")
		assert_eq(scene._world.marker_count(), 12, "quatro espécies × três compartimentos")
		var tones := {}
		for g in 4:
			tones[WorldView.species_color(Color("#d95763"), g)] = true
		assert_eq(tones.size(), 4, "um tom por espécie")
		scene.set_world_level(WorldView.Level.ENLARGED)
		scene.set_cursor(40.0)
		await _frames(2)
		assert_true(scene.abm.sim.ev_t.size() > 0, "a doença circula"))


## Clique, roda, arraste e Esc chegando pela janela, como do mouse.
func test_mouse_and_keyboard_reach_the_map() -> void:
	await _with_scene(func(scene: Node) -> void:
		scene.set_cursor(20.0)
		await _frames(3)
		var world: WorldView = scene._world
		var viewport: Viewport = scene.get_viewport()
		var send := func(button: MouseButton, at: Vector2, pressed: bool) -> void:
			var e := InputEventMouseButton.new()
			e.button_index = button
			e.position = world.global_position + at
			e.global_position = e.position
			e.pressed = pressed
			viewport.push_input(e, true)
		var spot := world.to_view(world._position(5))
		send.call(MOUSE_BUTTON_LEFT, spot, true)
		send.call(MOUSE_BUTTON_LEFT, spot, false)
		assert_true(scene._inspector.agent >= 0, "o clique abre a ficha")
		for level in [1, 2]:
			send.call(MOUSE_BUTTON_WHEEL_UP, Vector2(200, 100), true)
			await _frames(3)
			assert_eq(int(world.level), level, "a roda aproxima")
		world.move_camera(Vector2(5, 5))
		scene.clear_selection()
		send.call(MOUSE_BUTTON_LEFT, Vector2(300, 300), true)
		var move := InputEventMouseMotion.new()
		move.position = world.global_position + Vector2(236, 300)
		move.global_position = move.position
		move.relative = Vector2(-64, 0)
		move.button_mask = MOUSE_BUTTON_MASK_LEFT
		viewport.push_input(move, true)
		send.call(MOUSE_BUTTON_LEFT, Vector2(236, 300), false)
		assert_eq(world.camera, Vector2(6, 5), "arrastar 64 px move um tile")
		assert_eq(scene._inspector.agent, -1, "arrastar não abre ficha")
		var key := InputEventKey.new()
		key.keycode = KEY_ESCAPE
		key.pressed = true
		viewport.push_input(key)
		assert_eq(int(world.level), 0, "Esc volta à visão geral"))
