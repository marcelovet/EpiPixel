extends TestCase
## Exportação: os arquivos dizem o mesmo que a tela, e o experimento reaberto refaz a rodada.

const FILE := "user://teste_exportar.zip"


func _with_scene(body: Callable) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	tree.root.add_child(scene)
	body.call(scene)
	tree.root.remove_child(scene)
	scene.free()


func _table(text: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var lines := text.strip_edges().split("\n")
	var names := lines[0].split(",")
	for i in range(1, lines.size()):
		var cells := lines[i].split(",")
		assert_eq(cells.size(), names.size(), "colunas na linha %d" % i)
		var row := {}
		for c in names.size():
			row[names[c]] = cells[c]
		out.append(row)
	return out


func test_tables_agree_with_the_screen() -> void:
	_with_scene(func(scene: Node) -> void:
		scene._abm_panel.config.replicas = 3
		scene.recompute()
		scene.abm.finish_ensemble_now()
		seek(scene, 60.0)
		var files: Dictionary = scene.run_export().files()
		var sim: AbmSim = scene.abm.sim
		var ode := _table(files["serie_edo.csv"])
		assert_eq(ode.size(), scene.recorder.t.size(), "pontos da EDO")
		var top := 0.0
		for row in ode:
			top = maxf(top, float(row["I"]))
		assert_near(top, scene.summary["peak_value"], 1e-6, "pico da EDO")
		assert_near(float(ode[-1]["cumulative_infections"]), scene.recorder.cumulative[-1], 1e-6, "casos da EDO")
		var abm := _table(files["serie_abm.csv"])
		var seen := {}
		for row in abm:
			seen[row["replica"]] = row
			assert_near(float(row["S"]) + float(row["I"]) + float(row["R"]), 1000.0, 1e-9, "N")
		assert_eq(seen.size(), 4, "rodada da tela e três réplicas")
		assert_near(float(seen["0"]["t"]), sim.t, 1e-9, "até o dia da tela")
		assert_eq(int(seen["2"]["cumulative_infections"]), int(scene.abm.ensemble_result["cases"][1]), "casos da réplica 2")
		var cases := _table(files["casos.csv"])
		assert_eq(cases.size(), sim.index_ids.size() + sim.ev_t.size(), "uma linha por infecção")
		var ongoing := cases.filter(func(r: Dictionary) -> bool: return r["end_reason"] == "ongoing")
		assert_eq(ongoing.size(), sim.counts[1], "em curso = infecciosos agora")
		assert_true(ongoing.all(func(r: Dictionary) -> bool: return r["t_end"] == ""), "sem fim")
		# Refeita só com a lista de casos, a curva fica entre contar ou não as infecções datadas em t.
		var outside := 0
		for row in abm:
			if row["replica"] != "0":
				continue
			var t := float(row["t"])
			var low := 0
			var high := 0
			for c in cases:
				var began := float(c["t_infection"])
				var stop := INF if c["t_end"] == "" else float(c["t_end"])
				low += 1 if (c["origin"] == "initial" or began < t - 1e-6) and stop > t + 1e-6 else 0
				high += 1 if began <= t + 1e-6 and stop >= t - 1e-6 else 0
			outside += 0 if low <= float(row["I"]) and float(row["I"]) <= high else 1
		assert_eq(outside, 0, "curva refeita pela lista de casos")
		var edges := _table(files["transmissao.csv"])
		assert_eq(edges.size(), sim.ev_t.size(), "toda infecção local tem quem transmitiu")
		for e in edges:
			assert_eq(cases[int(e["infection_id"])]["infector_id"], e["infector_id"], "aresta")
	)


func test_reopened_experiment_repeats_the_run() -> void:
	_with_scene(func(scene: Node) -> void:
		for i in scene.population_count():
			if scene.population_id(i) == "vila_rural":
				scene.select_population(i)
		assert_true(scene.population != null, "vila rural escolhida")
		scene.set_species_param(0, "gamma", 0.13)
		scene._actions_panel.add_action(Intervention.Kind.MASK)
		scene._abm_panel.config.seed = 77
		scene._abm_panel.config.replicas = 0
		scene.recompute()
		seek(scene, 20.0)
		assert_true(scene.data_files.write(scene.run_export().files(), FILE, ""), "gravou")
		var before := [scene.abm.sim.ev_t, scene.abm.sim.ev_infectee, scene.abm.sim.px, scene.recorder.totals]
		assert_true(before[0].size() > 0, "houve infecções")
		scene.select_population(0)
		scene.select_model(0)
		scene.data_files.open(FILE)
		seek(scene, 20.0)
		while scene.abm.sim.t < 20.0 - 1e-9:
			scene.abm.sim.step()
		assert_eq([scene.abm.sim.ev_t, scene.abm.sim.ev_infectee, scene.abm.sim.px, scene.recorder.totals], before, "mesma rodada")
	)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(FILE))


func test_mission_export_repeats_the_run_in_the_lab() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var play := MissionPlay.new()
	tree.root.add_child(play)
	play.start(Mission.load_all()[0], false)
	play.retry()
	for day in 8:
		play._step_day()
	assert_true(play.decide(0), "decidiu")
	play.finish_now()
	var files := play.run_export().files()
	var graded := _table(files["avaliacao.csv"])
	assert_eq(graded.size(), Mission.REPLICAS, "uma linha por epidemia")
	assert_eq(graded.filter(func(r: Dictionary) -> bool: return r["success"] == "1").size(), int(play.result["successes"]), "sucessos")
	var opened := ExperimentFile.parse(files[RunExport.METADATA])
	assert_eq(opened.error, "")
	_with_scene(func(scene: Node) -> void:
		scene.load_scenario(opened)
		scene.abm.sim.run()
		assert_eq(scene.abm.sim.ev_t, play.abm.sim.ev_t, "mesma rodada")
		assert_eq(scene.abm.sim.control.doses, play.abm.sim.control.doses, "mesmas doses")
		assert_true(scene._warnings.text.contains(tr("WARN_BUDGET")), "avisa dos limites")
	)
	tree.root.remove_child(play)
	play.free()


func test_comparator_exports_both_sides() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var comparator := Comparator.new()
	tree.root.add_child(comparator)
	var s := Scenario.new("sir")
	s.config.replicas = 2
	comparator.set_base(s)
	for c in comparator.controllers:
		c.finish_ensemble_now()
	var files := comparator.export_files()
	for side: String in ["A", "B"]:
		assert_true(files.has(side + "/casos.csv") and files.has(side + "/serie_edo.csv"), side)
		assert_eq(ExperimentFile.parse(files["%s/%s" % [side, RunExport.METADATA]]).error, "", side)
	tree.root.remove_child(comparator)
	comparator.free()


func _metadata(s: Scenario) -> Dictionary:
	var e := RunExport.new()
	e.scenario = s
	return JSON.parse_string(Scenario.exact_json(e.metadata()))


func test_everything_the_game_ships_can_be_reopened() -> void:
	for path in ModelLoader.list_models():
		for on in [false, true]:
			var s := Scenario.new(path.get_file().get_basename())
			s.set_vital(on)
			s.set_density(on)
			assert_eq(ExperimentFile.parse(JSON.stringify(_metadata(s))).error, "", "%s %s" % [path, on])
	for path in Population.list_files():
		var s := Scenario.new("sir")
		s.population = Population.load_file(path)
		s.use_population_profiles()
		for on in [false, true]:
			s.set_density(on)
			assert_eq(ExperimentFile.parse(JSON.stringify(_metadata(s))).error, "", path)
	for m in Mission.load_all():
		assert_eq(ExperimentFile.parse(JSON.stringify(_metadata(m.scenario))).error, "", m.id)
	for t in Tutorial.load_all():
		assert_eq(ExperimentFile.parse(JSON.stringify(_metadata(t.scenario))).error, "", t.id)


func test_bad_files_are_refused() -> void:
	var s := Scenario.new("sir")
	s.population = Population.load_file("res://data/populacoes/vila_rural.json")
	s.use_population_profiles()
	s.actions.append(Intervention.new(Intervention.Kind.MASK))
	assert_eq(ExperimentFile.parse(JSON.stringify(_metadata(s))).error, "", "o original serve")
	for text: String in ["", "[]", "{}", "não é json", "{\"game\": \"EpiPixel\"}"]:
		assert_true(ExperimentFile.parse(text).error != "", "aceitou: " + text)
	# Cada caso troca um campo: caminho e valor.
	var bad := [[["format"], 99], [["scenario", "model"], "../sir"], [["scenario", "model"], 3], [["scenario", "values"], "x"],
		[["scenario", "values", "dt"], 0.0], [["scenario", "values", "t_max"], 1e12], [["scenario", "values", "beta"], "nan"],
		[["scenario", "values", "beta"], -1], [["scenario", "values", "inventado"], 1], [["scenario", "actions"], {}],
		[["scenario", "actions", 0, "kind"], "bomba"], [["scenario", "actions", 0, "rate"], [1]], [["scenario", "actions", 0, "species"], 99],
		[["scenario", "actions", 0, "site"], 0], [["game"], 0],
		[["scenario", "abm", "radius"], 0], [["scenario", "abm", "seed"], "1"], [["scenario", "abm", "profiles", 0, "movement"], "voa"],
		[["scenario", "abm", "profiles", 0], 7], [["scenario", "abm", "budget"], {"doses": "muitas"}], [["scenario", "map"], "nenhum_lugar"],
		[["scenario", "population", "waifw", 0, 0], -3], [["scenario", "population", "waifw", 0], []],
		[["scenario", "population", "species", 0, "id"], "=1+1,x"], [["scenario", "population", "species", 0, "name"], "[url]oi"],
		[["scenario", "population", "species", 0, "params", "N"], 1e9], [["scenario", "population", "species"], []]]
	for change: Array in bad:
		var d := _metadata(s)
		var at: Variant = d
		for k in change[0].size() - 1:
			at = at[change[0][k]]
		at[change[0][-1]] = change[1]
		assert_true(ExperimentFile.parse(JSON.stringify(d)).error != "", "aceitou %s = %s" % change)
	assert_true(ExperimentFile.read("user://nao_existe.zip").error != "", "arquivo ausente")


## Um ZIP pequeno pode declarar um conteúdo enorme: a recusa vem antes de descomprimir.
func test_zip_size_is_checked_before_reading() -> void:
	var path := "user://teste_tamanho.zip"
	var text := JSON.stringify(_metadata(Scenario.new("sir")))
	ZipFile.write(path, {"outro.csv": "a,b", RunExport.METADATA: text})
	assert_eq(ZipFile.declared_size(path, RunExport.METADATA), text.to_utf8_buffer().size(), "tamanho no índice")
	assert_eq(ZipFile.declared_size(path, "ausente"), -1, "arquivo ausente do índice")
	assert_eq(ExperimentFile.read(path).error, "", "o original serve")
	ZipFile.write(path, {RunExport.METADATA: text + " ".repeat(ExperimentFile.MAX_BYTES)})
	assert_eq(ZipFile.read_text(path, RunExport.METADATA, ExperimentFile.MAX_BYTES), "", "não leu")
	assert_eq(ExperimentFile.read(path).error, tr("FILE_ERROR_TOO_BIG"), "recusado pelo tamanho")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


## Só vale o índice comum, no fim do arquivo: os defeituosos e os incomuns são recusados.
func test_unusual_zip_indexes_are_refused() -> void:
	var path := "user://teste_indice.zip"
	ZipFile.write(path, {RunExport.METADATA: "{}"})
	var good := FileAccess.get_file_as_bytes(path)
	assert_eq(ZipFile.declared_size(path, RunExport.METADATA), 2, "o original serve")
	var zeros := PackedByteArray()
	zeros.resize(70000)
	var commented := good.duplicate()
	commented.encode_u16(good.size() - 2, 4)
	var locator := PackedByteArray([0x50, 0x4b, 0x06, 0x07])
	var cases := {"vazio": PackedByteArray(), "curto": "PK".to_utf8_buffer(), "sem o fim": good.slice(0, good.size() - 30),
		"só zeros": zeros, "fim longe demais": good + zeros, "deslocado": "PK".to_utf8_buffer() + good, "ZIP64": commented + locator}
	for label: String in cases:
		_store(path, cases[label])
		assert_eq(ZipFile.declared_size(path, RunExport.METADATA), -1, label)
		assert_true(ExperimentFile.read(path).error != "", label)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


## A entrada lida é a que foi conferida, sem depender de como o leitor do Godot compara nomes ou
## acredita nos tamanhos.
func test_zip_reads_the_checked_entry() -> void:
	var path := "user://teste_entrada.zip"
	var name := RunExport.METADATA
	var decoy := name + "#x"
	ZipFile.write(path, {decoy: "outro conteúdo", name: "certo: ção"})
	var bytes := FileAccess.get_file_as_bytes(path)
	for at in bytes.size() - decoy.length():
		if bytes.slice(at, at + decoy.length()) == decoy.to_utf8_buffer():
			bytes[at + name.length()] = 0
	_store(path, bytes)
	assert_eq(ZipFile.read_text(path, name, 100), "certo: ção", "nome com byte zero")

	ZipFile.write(path, {name: "a".repeat(5000)})
	assert_eq(ZipFile.read_text(path, name, 5000), "a".repeat(5000), "comprimido")
	bytes = FileAccess.get_file_as_bytes(path)
	var index := bytes.decode_u32(bytes.size() - ZipFile.END_SIZE + 16)
	for change: Array in [["tamanho menor que o real", 24, 10], ["dados além do arquivo", 20, 0x7fffffff], ["entrada além do arquivo", 42, 0x7fffffff]]:
		var bad := bytes.duplicate()
		bad.encode_u32(index + change[1], change[2])
		_store(path, bad)
		# O Godot registra um erro ao descomprimir dados defeituosos.
		Engine.print_error_messages = false
		var text := ZipFile.read_text(path, name, 5000)
		Engine.print_error_messages = true
		assert_eq(text, "", change[0])

	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


## Outros programas podem gravar sem compressão. Um algarismo trocado tem de ser percebido pelo
## CRC, também em textos maiores que um bloco do deflate (65535 bytes).
func test_zip_without_compression_is_checked_too() -> void:
	var path := "user://teste_sem_compressao.zip"
	var name := RunExport.METADATA
	for text: String in ["beta = 0.3, ção", "beta = 0.3" + "x".repeat(65525), "beta = 0.3" + "x".repeat(150000)]:
		var stored := _stored_zip(path, name, text)
		_store(path, stored)
		assert_eq(ZipFile.read_text(path, name, 200000), text, "original de %d" % text.length())
		stored[ZipFile.LOCAL_SIZE + name.length() + "beta = 0.".length()] = "9".unicode_at(0)
		_store(path, stored)
		Engine.print_error_messages = false
		var read := ZipFile.read_text(path, name, 200000)
		Engine.print_error_messages = true
		assert_eq(read, "", "corrompido de %d" % text.length())
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


## O mesmo ZIP de uma entrada que o Godot grava, com os dados sem compressão (método 0).
func _stored_zip(path: String, name: String, text: String) -> PackedByteArray:
	ZipFile.write(path, {name: text})
	var zip := FileAccess.get_file_as_bytes(path)
	var end := zip.slice(zip.size() - ZipFile.END_SIZE)
	var index := zip.slice(end.decode_u32(16), end.decode_u32(16) + end.decode_u32(12))
	var data := text.to_utf8_buffer()
	var local := zip.slice(0, ZipFile.LOCAL_SIZE)
	local.encode_u16(8, 0)
	local.encode_u16(28, 0)
	index.encode_u16(10, 0)
	index.encode_u32(20, data.size())
	var body := local + name.to_utf8_buffer() + data
	end.encode_u32(16, body.size())
	return body + index + end


func _store(path: String, bytes: PackedByteArray) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_buffer(bytes)
	file.close()


func test_warns_when_the_file_came_from_another_system() -> void:
	_with_scene(func(scene: Node) -> void:
		var path := "user://teste_plataforma.json"
		for change: Array in [["", ""], ["platform", "Outro"], ["version", "0.0.1"]]:
			var d := _metadata(Scenario.new("sis"))
			if change[0] != "":
				d[change[0]] = change[1]
			var file := FileAccess.open(path, FileAccess.WRITE)
			file.store_string(JSON.stringify(d))
			file.close()
			scene.select_model(0)
			var before: String = scene.data_files.last_message()
			scene.data_files.open(path)
			assert_eq(scene.definition.id, "sis", "abriu")
			assert_eq(scene.data_files.last_message(), before if change[0] == "" else tr("OPEN_OTHER_SYSTEM"), str(change))
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	)


## No mesmo ZIP, a coluna rt_cohort e a lista de transmissões contam a mesma coisa, também com reinfecção.
func test_cohort_rt_matches_the_transmission_list() -> void:
	var lab: Control = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(lab)
	var s := Scenario.from_dict({"model": "sis"})
	s.config.replicas = 0
	lab.load_scenario(s)
	while not lab.abm.sim.done():
		lab.abm.sim.step()
	var files: Dictionary = lab.run_export().files()
	lab.free()
	var secondary := {}
	for line in files["transmissao.csv"].strip_edges().split("\n").slice(1):
		var id := int(line.get_slice(",", 0))
		secondary[id] = secondary.get(id, 0) + 1
	var sum := 0.0
	var size := 0
	for line in files["casos.csv"].strip_edges().split("\n").slice(1):
		if floorf(float(line.get_slice(",", 4))) == 100.0:
			sum += secondary.get(int(line.get_slice(",", 0)), 0)
			size += 1
	var rows: PackedStringArray = files["serie_abm.csv"].strip_edges().split("\n")
	var column := rows[0].split(",").find("rt_cohort")
	var checked := false
	for row in rows.slice(1):
		if absf(float(row.get_slice(",", 1)) - 100.5) < 1e-6:
			assert_near(float(row.get_slice(",", column)), sum / size, 1e-6, "coorte do dia 100")
			checked = true
	assert_true(checked and column > 0, "a coluna existe e o dia 100 foi comparado")
	assert_true(files["serie_edo.csv"].get_slice("\n", 0).ends_with("rt_instant"), "a EDO usa outro nome")
