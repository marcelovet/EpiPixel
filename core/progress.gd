class_name Progress
extends RefCounted
## Tutoriais concluídos. Fica só neste computador, sem nome nem conta.

## Os testes trocam o caminho para não tocar no progresso de quem joga.
static var path: String = "user://progresso.json"


static func done() -> Array:
	if not FileAccess.file_exists(path):
		return []
	# Um arquivo estragado conta como vazio.
	var reader := JSON.new()
	if reader.parse(FileAccess.get_file_as_string(path)) != OK or typeof(reader.data) != TYPE_DICTIONARY:
		return []
	var list: Variant = (reader.data as Dictionary).get("tutoriais")
	return list if typeof(list) == TYPE_ARRAY else []


static func mark(id: String) -> void:
	var list := done()
	if list.has(id):
		return
	list.append(id)
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_warning("não foi possível gravar o progresso em %s" % path)
		return
	file.store_string(JSON.stringify({"tutoriais": list}))
