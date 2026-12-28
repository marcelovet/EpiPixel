class_name ExperimentFile
extends RefCounted
## Lê o experimento de um arquivo exportado (o ZIP ou o `metadados.json`). O arquivo vem de
## fora: tipos e faixas são conferidos antes de qualquer cálculo, e nada nele é avaliado como
## expressão. `Scenario.error` diz o que impediu a leitura.

## Bem acima de qualquer experimento.
const MAX_BYTES := 4000000
const MAX_ACTIONS := 100
const MAX_SPECIES := 8
## Faixas aceitas: [mínimo, máximo].
const CONFIG_LIMITS := {"radius": [0.5, 6.0], "p_contact": [0.0, 0.2], "replicas": [0, 100], "seed": [0, 999999999],
	"calibration_seed": [-1, 999999999]}
const PROFILE_LIMITS := {"speed": [0.0, 20.0], "turn_sd": [0.0, 100.0], "levy_alpha": [1.05, 10.0], "dispersion_k": [0.0, 100.0],
	"work_start": [0.0, 24.0], "work_end": [0.0, 24.0], "schedule_sd": [0.0, 24.0], "deviation": [0.0, 1.0],
	"school_share": [0.0, 1.0], "market_share": [0.0, 1.0], "market_hours": [0.0, 24.0], "cohesion": [0.0, 100.0],
	"alignment": [0.0, 100.0], "separation": [0.0, 100.0], "perception": [0.1, 20.0], "company": [1.0, 1000.0],
	"home_range": [0.1, 128.0], "trip_rate": [0.0, 10.0], "trip_days": [0.01, 100.0], "night_range": [0.1, 128.0]}
const ACTION_LIMITS := {"start": [0.0, 5000.0], "delay": [0.0, 1000.0], "duration": [0.0, 5000.0], "coverage": [0.0, 1.0],
	"efficacy": [0.0, 1.0], "rate": [0.0, 1000.0], "stock": [0, 100000], "fatigue": [0.0, 5000.0], "threshold": [0.0001, 1.0],
	"lag": [0.0, 1000.0], "trigger": [0, 100000], "wait": [0.0, 5000.0]}
## Taxas de transmissão mudam de escala com N (densidade) e com R₀ digitado.
const MAX_TRANSMISSION := 1000.0
const TOLERANCE := 1e-6
## O que as conferências devolvem quando está tudo certo. Não é "" porque uma função que para
## num erro de script devolve "", e isso não pode valer como aprovação.
const VALID := "ok"


## O arquivo veio desta plataforma e desta versão do jogo? Senão, a mesma seed pode dar outra
## rodada: seno e cosseno diferem no último algarismo entre sistemas.
static func made_here(path: String) -> bool:
	var text := ZipFile.read_text(path, RunExport.METADATA, MAX_BYTES) if path.get_extension().to_lower() == "zip" else FileAccess.get_file_as_string(path)
	var d: Variant = JSON.parse_string(text)
	return typeof(d) == TYPE_DICTIONARY and d.get("platform") == OS.get_name() \
		and d.get("version") == str(ProjectSettings.get_setting("application/config/version"))


static func read(path: String) -> Scenario:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return _bad(_text("FILE_ERROR_OPEN"))
	var text := ""
	if path.get_extension().to_lower() == "zip":
		file.close()
		if ZipFile.declared_size(path, RunExport.METADATA) > MAX_BYTES:
			return _bad(_text("FILE_ERROR_TOO_BIG"))
		text = ZipFile.read_text(path, RunExport.METADATA, MAX_BYTES)
		if text == "":
			return _bad(_text("FILE_ERROR_ZIP") % RunExport.METADATA)
	elif file.get_length() > MAX_BYTES:
		return _bad(_text("FILE_ERROR_TOO_BIG"))
	else:
		text = file.get_as_text()
	return parse(text)


static func parse(text: String) -> Scenario:
	var reader := JSON.new()
	if text.length() > MAX_BYTES or reader.parse(text) != OK or typeof(reader.data) != TYPE_DICTIONARY:
		return _bad(_text("FILE_ERROR_NOT_EXPERIMENT"))
	var d: Dictionary = Scenario.decode(reader.data)
	if not _is_text(d.get("game"), "EpiPixel") or typeof(d.get("scenario")) != TYPE_DICTIONARY:
		return _bad(_text("FILE_ERROR_NOT_EXPERIMENT"))
	if typeof(d.get("format")) != TYPE_FLOAT or d["format"] > RunExport.FORMAT:
		return _bad(_text("FILE_ERROR_NEWER"))
	var problem := _check(d["scenario"])
	if problem == VALID:
		return Scenario.from_dict(d["scenario"])
	return _bad(problem if problem != "" else _text("FILE_ERROR_NOT_EXPERIMENT"))


static func _text(key: String) -> String:
	return TranslationServer.translate(key)


static func _bad(message: String) -> Scenario:
	var s := Scenario.new()
	s.error = message
	return s


static func _check(d: Dictionary) -> String:
	var id := str(d.get("model", ""))
	if not id.is_valid_identifier() or not FileAccess.file_exists(Scenario.MODEL_DIR.path_join(id + ".json")):
		return _text("FILE_ERROR_MODEL") % id.left(40)
	var base := Scenario.new(id)
	if base.error != "":
		return _text("FILE_ERROR_MODEL") % id.left(40)
	for key: String in ["density", "vital"]:
		if typeof(d.get(key)) != TYPE_BOOL:
			return _text("FILE_ERROR_FIELD") % key
	if typeof(d.get("map")) != TYPE_STRING or typeof(d.get("actions")) != TYPE_ARRAY or typeof(d.get("abm")) != TYPE_DICTIONARY:
		return _text("FILE_ERROR_FIELD") % "map, actions, abm"
	var problem := _check_values(d.get("values"), base.definition, true)
	if problem == VALID:
		problem = _check_population(d.get("population"), base.definition)
	if problem == VALID:
		problem = _check_abm(d["abm"])
	if problem == VALID:
		problem = _check_actions(d["actions"])
	return problem


static func _check_values(values: Variant, def: ModelDefinition, complete: bool) -> String:
	if typeof(values) != TYPE_DICTIONARY:
		return _text("FILE_ERROR_FIELD") % "values"
	for pid: Variant in values:
		var p := def.parameter(str(pid))
		if p == null:
			# Populações podem ter parâmetros de outros modelos, que este ignora.
			if complete or not _within(values[pid], [0.0, 1e6]):
				return _text("FILE_ERROR_UNKNOWN_PARAM") % str(pid).left(40)
			continue
		if not _within(values[pid], [0.0, MAX_TRANSMISSION] if p.transmission else [p.min_value, p.max_value]):
			return _text("FILE_ERROR_RANGE") % p.id
	if complete:
		for p in def.parameters:
			if not values.has(p.id):
				return _text("FILE_ERROR_MISSING_PARAM") % p.id
	return VALID


static func _check_population(d: Variant, def: ModelDefinition) -> String:
	if d == null:
		return VALID
	if typeof(d) != TYPE_DICTIONARY or typeof(d.get("species")) != TYPE_ARRAY or typeof(d.get("waifw")) != TYPE_ARRAY:
		return _text("FILE_ERROR_POPULATION")
	var species: Array = d["species"]
	if species.is_empty() or species.size() > MAX_SPECIES:
		return _text("FILE_ERROR_POPULATION")
	for s: Variant in species:
		if typeof(s) != TYPE_DICTIONARY or not str(s.get("id", "")).is_valid_identifier() or not _is_key(s.get("name")) \
				or typeof(s.get("params")) != TYPE_DICTIONARY or typeof(s.get("abm")) != TYPE_DICTIONARY \
				or typeof(s.get("cullable")) != TYPE_BOOL or typeof(s.get("people")) != TYPE_BOOL:
			return _text("FILE_ERROR_SPECIES")
		var problem := _check_values(s["params"], def, false)
		if problem == VALID:
			problem = _check_profile(s["abm"])
		if problem != VALID:
			return problem
	for row: Variant in d["waifw"]:
		if typeof(row) != TYPE_ARRAY or (row as Array).any(func(v: Variant) -> bool: return not _within(v, [0.0, MAX_TRANSMISSION])):
			return _text("FILE_ERROR_RANGE") % "WAIFW"
	return VALID if _is_key(d.get("name")) and _is_key(d.get("description")) and typeof(d.get("map")) == TYPE_STRING else _text("FILE_ERROR_POPULATION")


## Chave de tradução: os textos na tela vêm sempre do jogo, não do arquivo.
static func _is_key(v: Variant) -> bool:
	return typeof(v) == TYPE_STRING and (v as String).is_valid_identifier()


## Comparar tipos diferentes com `==` é erro de script.
static func _is_text(v: Variant, text: String) -> bool:
	return typeof(v) == TYPE_STRING and v == text


static func _check_profile(p: Variant) -> String:
	if typeof(p) != TYPE_DICTIONARY:
		return _text("FILE_ERROR_BEHAVIOR")
	if p.has("movement") and not AbmProfile.MOVEMENT_NAMES.has(str(p["movement"])):
		return _text("FILE_ERROR_BEHAVIOR")
	return _check_limits(p, PROFILE_LIMITS)


static func _check_abm(d: Dictionary) -> String:
	if typeof(d.get("enabled")) != TYPE_BOOL or typeof(d.get("calibrated")) != TYPE_BOOL or typeof(d.get("profiles")) != TYPE_ARRAY \
			or not Scenario.KERNEL_IDS.has(d.get("kernel")) or not Scenario.RULE_IDS.has(d.get("contact_rule")):
		return _text("FILE_ERROR_AGENTS")
	for p: Variant in d["profiles"]:
		var problem := _check_profile(p)
		if problem != VALID:
			return problem
	var budget: Variant = d.get("budget", {})
	if typeof(budget) != TYPE_DICTIONARY:
		return _text("FILE_ERROR_LIMITS")
	for name: Variant in budget:
		if not Mission.COSTS.has(name) or not _within(budget[name], [0.0, 1e9]):
			return _text("FILE_ERROR_LIMITS")
	return _check_limits(d, CONFIG_LIMITS)


static func _check_actions(list: Array) -> String:
	if list.size() > MAX_ACTIONS:
		return _text("FILE_ERROR_MANY_ACTIONS")
	for a: Variant in list:
		if typeof(a) != TYPE_DICTIONARY or not Intervention.KIND_IDS.has(a.get("kind")) or not WorldMap.KIND_IDS.has(a.get("place")) \
				or not (_is_text(a.get("site"), "") or WorldMap.KIND_IDS.has(a.get("site"))) or not _within(a.get("species"), [-1, MAX_SPECIES]):
			return _text("FILE_ERROR_ACTION")
		var problem := _check_limits(a, ACTION_LIMITS)
		if problem != VALID:
			return problem
	return VALID


static func _check_limits(d: Dictionary, limits: Dictionary) -> String:
	for field: String in limits:
		if d.has(field) and not _within(d[field], limits[field]):
			return _text("FILE_ERROR_RANGE") % field
	return VALID


static func _within(v: Variant, limits: Array) -> bool:
	if typeof(v) != TYPE_FLOAT and typeof(v) != TYPE_INT or is_nan(v) or is_inf(v):
		return false
	var slack := TOLERANCE * maxf(1.0, absf(limits[1]))
	return v >= limits[0] - TOLERANCE and v <= limits[1] + slack
