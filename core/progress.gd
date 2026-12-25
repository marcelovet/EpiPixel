class_name Progress
extends RefCounted
## Tutoriais concluídos e estrelas das missões. Fica só neste computador, sem nome nem conta.

## Os testes trocam o caminho para não tocar no progresso de quem joga.
static var path: String = "user://progresso.json"


static func done() -> Array:
	var list: Variant = _read().get("tutoriais")
	return list if typeof(list) == TYPE_ARRAY else []


static func mark(id: String) -> void:
	var list := done()
	if list.has(id):
		return
	list.append(id)
	_write("tutoriais", list)


## Melhor resultado de uma missão (0 a 3 estrelas); −1 se nunca foi avaliada.
static func stars(id: String) -> int:
	var value: Variant = _missions().get(id)
	return clampi(int(value), 0, 3) if typeof(value) in [TYPE_INT, TYPE_FLOAT] else -1


static func mark_stars(id: String, count: int) -> void:
	if count <= stars(id):
		return
	var missions := _missions()
	missions[id] = count
	_write("missoes", missions)


static func _missions() -> Dictionary:
	var value: Variant = _read().get("missoes")
	return value if typeof(value) == TYPE_DICTIONARY else {}


## Um arquivo estragado conta como vazio.
static func _read() -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var reader := JSON.new()
	if reader.parse(FileAccess.get_file_as_string(path)) != OK or typeof(reader.data) != TYPE_DICTIONARY:
		return {}
	return reader.data


static func _write(key: String, value: Variant) -> void:
	var all := _read()
	all[key] = value
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_warning("não foi possível gravar o progresso em %s" % path)
		return
	file.store_string(JSON.stringify(all))
