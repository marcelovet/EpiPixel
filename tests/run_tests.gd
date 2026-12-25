extends SceneTree
## Executor de testes headless.
## Uso: godot --headless --path . -s res://tests/run_tests.gd [-- filtro]
## Descobre res://tests/test_*.gd, roda cada método `test_*` e sai com
## código 1 se algum falhar. Um teste sem nenhuma asserção conta como falha
## (em GDScript, um erro de execução aborta o método silenciosamente).
## Um teste pode usar `await` (por exemplo, esperar um quadro para o _draw rodar).

const TESTS_DIR := "res://tests"

var _done := false


## Roda no primeiro quadro, quando a árvore de cenas já está ativa
## (testes de interface adicionam nós à raiz).
func _process(_delta: float) -> bool:
	if not _done:
		_done = true
		_run()
	return false


func _run() -> void:
	Settings.path = "user://opcoes_teste.json"
	Settings.save()
	var filter := ""
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		filter = args[0]
	var passed := 0
	var failed := 0
	for file in _test_files():
		var script: GDScript = load(TESTS_DIR.path_join(file))
		if script == null or not script.can_instantiate():
			failed += 1
			print("FALHOU %s (script não carregou)" % file)
			continue
		for method in script.get_script_method_list():
			var name: String = method["name"]
			if not name.begins_with("test_"):
				continue
			if filter != "" and not (file + ":" + name).contains(filter):
				continue
			var case: TestCase = script.new()
			await case.call(name)
			if case.assertions == 0:
				case.failures.append("nenhuma asserção executada (erro de execução?)")
			if case.failures.is_empty():
				passed += 1
			else:
				failed += 1
				print("FALHOU %s::%s" % [file, name])
				for f in case.failures:
					print("    - " + f)
	print("Resultado: %d passaram, %d falharam" % [passed, failed])
	quit(1 if failed > 0 or passed == 0 else 0)


func _test_files() -> PackedStringArray:
	var out := PackedStringArray()
	for f in DirAccess.get_files_at(TESTS_DIR):
		if f.begins_with("test_") and f.ends_with(".gd") and f != "test_case.gd":
			out.append(f)
	out.sort()
	return out
