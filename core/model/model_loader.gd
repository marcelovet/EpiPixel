class_name ModelLoader
extends RefCounted
## Lê e valida definições de modelo em JSON (res://models/*.json).
## Os parâmetros de `common.json` (N, I₀, μ, t_max, dt) são mesclados a todo modelo.

const MODELS_DIR := "res://models"
const COMMON_FILE := "common.json"
## Variáveis extras disponíveis nas expressões: C = 1 (frequência) ou N (densidade).
const EXTRA_VARS := ["C"]


static func list_models() -> PackedStringArray:
	var out := PackedStringArray()
	for f in DirAccess.get_files_at(MODELS_DIR):
		if f.ends_with(".json") and f != COMMON_FILE:
			out.append(MODELS_DIR.path_join(f))
	out.sort()
	return out


static func load_model(path: String) -> ModelDefinition:
	var data: Variant = _read_json(path)
	if typeof(data) != TYPE_DICTIONARY:
		var bad := ModelDefinition.new()
		bad.error = "não foi possível ler %s como objeto JSON" % path
		return bad
	return parse(data)


## Constrói e valida um modelo a partir de um dicionário (mescla common.json).
static func parse(data: Dictionary) -> ModelDefinition:
	var m := ModelDefinition.new()
	m.id = str(data.get("id", ""))
	m.name_key = str(data.get("name", ""))
	m.description_key = str(data.get("description", ""))
	for c in data.get("compartments", []):
		m.compartments.append(CompartmentDef.from_dict(c))
	for p in data.get("parameters", []):
		m.parameters.append(ParameterDef.from_dict(p))
	var common: Variant = _read_json(MODELS_DIR.path_join(COMMON_FILE))
	if typeof(common) == TYPE_DICTIONARY:
		for p in common.get("parameters", []):
			if not m.has_parameter(str(p.get("id", ""))):
				m.parameters.append(ParameterDef.from_dict(p))
	m.initial = data.get("initial", {})
	m.analytic = data.get("analytic", {})
	m.error = _parse_transitions(m, data.get("transitions", []))
	if m.error == "":
		m.error = _validate(m)
	return m


static func _read_json(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		return null
	return JSON.parse_string(FileAccess.get_file_as_string(path))


static func _parse_transitions(m: ModelDefinition, list: Array) -> String:
	for d: Dictionary in list:
		var type_name := str(d.get("type", ""))
		if not TransitionDef.TYPE_NAMES.has(type_name):
			return "tipo de transição inválido: '%s'" % type_name
		var from_id := str(d.get("from", ""))
		# "from": "*" em mortes expande para todos os compartimentos vivos.
		var origins: Array[String] = []
		if from_id == "*":
			for c in m.compartments:
				if c.alive:
					origins.append(c.id)
		else:
			origins.append(from_id)
		for o in origins:
			var t := TransitionDef.new()
			t.type = TransitionDef.TYPE_NAMES[type_name]
			t.from_id = o
			t.to_id = str(d.get("to", ""))
			t.rate_expr = str(d.get("rate", ""))
			t.label = str(d.get("label", ""))
			t.erlang_k = d.get("erlang_k", 1)
			if typeof(t.erlang_k) == TYPE_FLOAT:
				t.erlang_k = int(t.erlang_k)
			m.transitions.append(t)
	return ""


static func _validate(m: ModelDefinition) -> String:
	if m.id == "" or m.compartments.is_empty():
		return "modelo sem id ou sem compartimentos"
	var seen := {}
	for c in m.compartments:
		if seen.has(c.id):
			return "compartimento duplicado: " + c.id
		seen[c.id] = true
		if not CompartmentDef.SHAPES.has(c.shape):
			return "forma inválida em %s: %s" % [c.id, c.shape]
		if typeof(c.infectivity) == TYPE_STRING and not m.has_parameter(c.infectivity):
			return "infectividade de %s refere parâmetro inexistente: %s" % [c.id, c.infectivity]
		if c.is_infectious() and not c.infected:
			return "compartimento infeccioso %s deve ter \"infected\": true (entra na NGM)" % c.id
	var names := m.parameter_ids()
	names.append_array(EXTRA_VARS)
	var erlang_origins := {}
	var has_contact := false
	for t in m.transitions:
		var needs_from := t.type != TransitionDef.Type.BIRTH
		var needs_to := t.type != TransitionDef.Type.DEATH
		if needs_from and m.compartment_index(t.from_id) < 0:
			return "origem inexistente: '%s'" % t.from_id
		if needs_to and m.compartment_index(t.to_id) < 0:
			return "destino inexistente: '%s'" % t.to_id
		var err := Expr.validate(t.rate_expr, names)
		if err != "":
			return err
		if not m.has_parameter(t.rate_expr) and t.label == "":
			return "transição %s→%s com taxa composta exige 'label'" % [t.from_id, t.to_id]
		if typeof(t.erlang_k) == TYPE_STRING and not m.has_parameter(t.erlang_k):
			return "erlang_k refere parâmetro inexistente: %s" % t.erlang_k
		if typeof(t.erlang_k) == TYPE_INT and int(t.erlang_k) < 1:
			return "erlang_k deve ser ≥ 1"
		if t.is_erlang():
			if erlang_origins.has(t.from_id):
				return "só uma transição Erlang por compartimento (%s)" % t.from_id
			erlang_origins[t.from_id] = true
		if t.type == TransitionDef.Type.CONTACT:
			has_contact = true
	if has_contact:
		var any_infectious := false
		for c in m.compartments:
			any_infectious = any_infectious or c.is_infectious()
		if not any_infectious:
			return "há transição por contato, mas nenhum compartimento infeccioso"
	for key in ["seed", "remainder"]:
		if m.compartment_index(str(m.initial.get(key, ""))) < 0:
			return "condição inicial '%s' refere compartimento inexistente" % key
	var values: Dictionary = m.initial.get("values", {})
	for cid in values:
		if m.compartment_index(cid) < 0:
			return "condição inicial para compartimento inexistente: " + cid
		var err := Expr.validate(str(values[cid]), names)
		if err != "":
			return err
	var analytic_names := names.duplicate()
	analytic_names.append("R0")
	if m.analytic.has("r0"):
		var err := Expr.validate(str(m.analytic["r0"]), names)
		if err != "":
			return err
	var endemic: Variant = m.analytic.get("endemic")
	if typeof(endemic) == TYPE_DICTIONARY:
		for cid in endemic:
			if m.compartment_index(cid) < 0:
				return "equilíbrio endêmico para compartimento inexistente: " + cid
			var err := Expr.validate(str(endemic[cid]), analytic_names)
			if err != "":
				return err
	return ""
