class_name Scenario
extends RefCounted
## Tudo o que define uma simulação: modelo, valores, população, mapa, comportamentos, ações e
## seed. Vai e volta em JSON sem perder um bit. Usado pelo Laboratório, pelo Comparador e
## pelos tutoriais.

const MODEL_DIR := "res://models"
## μ ao ligar a dinâmica vital (expectativa de vida 1/μ = 1000 dias).
const DEFAULT_MU := 0.001
## Só animais vivem assim (`available_actions`).
const ANIMAL_MOVEMENTS := [AbmConfig.Movement.CONFINED, AbmConfig.Movement.HERD, AbmConfig.Movement.TERRITORY,
	AbmConfig.Movement.NOCTURNAL]
const CONFIG_FIELDS := ["radius", "calibrated", "p_contact", "replicas", "seed"]
const RULE_IDS := ["same_contacts", "mixed", "same_per_contact"]
const KERNEL_IDS := ["step", "triangular"]

var definition: ModelDefinition
var values: Dictionary = {}
var density: bool = false
var vital: bool = false
## null = uma espécie.
var population: Population = null
var abm_enabled: bool = true
## `config.actions` são as ações com efeito (`effective_actions`); `actions`, todas.
var config := AbmConfig.new()
var actions: Array[Intervention] = []
var error: String = ""


func _init(model_id: String = "") -> void:
	if model_id == "":
		return
	definition = ModelLoader.load_model(MODEL_DIR.path_join(model_id + ".json"))
	error = definition.error
	if error == "":
		values = definition.param_defaults()


## Os valores que o motor recebe: sem dinâmica vital, μ = 0.
func model_values() -> Dictionary:
	var p := values.duplicate()
	if not vital:
		p["mu"] = 0.0
	return p


func set_vital(on: bool) -> void:
	vital = on
	values["mu"] = DEFAULT_MU if on else 0.0
	if population != null:
		for d in population.species_params:
			d.erase("mu")


## Troca frequência ↔ densidade mantendo a transmissão: β ÷ N ao ir para densidade.
func set_density(on: bool) -> void:
	if on == density:
		return
	density = on
	var n := float(values["N"])
	scale_transmission(1.0 / n if on else n)
	if population != null:
		scale_waifw(not on)


func scale_transmission(factor: float) -> void:
	for p in definition.parameters:
		if p.transmission:
			values[p.id] = float(values[p.id]) * factor


## Converte a WAIFW entre frequência e densidade (β_gh ÷ N_h ao ir para densidade).
func scale_waifw(to_frequency: bool) -> void:
	for h in population.count():
		var n_h := maxf(1.0, float(population.values_for(definition, h, values)["N"]))
		for g in population.count():
			population.set_beta(g, h, population.beta(g, h) * (n_h if to_frequency else 1.0 / n_h))


## Perfis e mapa que vêm no arquivo da população (ou os de uma espécie genérica).
func use_population_profiles() -> void:
	var profiles: Array[AbmProfile] = []
	if population == null:
		profiles.append(AbmProfile.new())
	else:
		for g in population.count():
			profiles.append(AbmProfile.from_dict(population.species_abm[g], AbmProfile.new()))
	config.profiles = profiles
	set_map(WorldMap.find(population.map_id) if population != null else null)


## Troca o mapa, com o raio de contato e a regra de calibração dele.
func set_map(map: WorldMap) -> void:
	config.set_map(map)
	config.contact_rule = AbmConfig.ContactRule.MIXED if population != null and population.count() > 1 \
		else AbmConfig.ContactRule.SAME_CONTACTS


## Troca os comportamentos que não servem no mapa atual, e usa os lugares se houver.
func suit_movements() -> void:
	for g in config.profiles.size():
		var profile := config.profile(g)
		var id := species_id(g)
		if MovementBehavior.residence(profile.movement) >= 0:
			profile.movement = AbmConfig.Movement.RANDOM_WALK
		if config.map == null:
			continue
		for movement: AbmConfig.Movement in [AbmConfig.Movement.CONFINED, AbmConfig.Movement.ROUTINE, AbmConfig.Movement.HERD,
				AbmConfig.Movement.NOCTURNAL]:
			if not config.map.zones_for(MovementBehavior.residence(movement), id).is_empty():
				profile.movement = movement
				break


func species_count() -> int:
	return population.count() if population != null else 1


func species_id(g: int) -> String:
	return population.species_ids[g] if population != null else ""


## Por espécie: 1 = pode ser abatida; 1 = pessoas. Sem população definida, os indivíduos
## são genéricos.
func cullable() -> PackedByteArray:
	return population.cullable if population != null else PackedByteArray([1])


func people() -> PackedByteArray:
	return population.people if population != null else PackedByteArray([1])


## Por `Intervention.Kind`: a ação tem efeito neste modelo e neste mapa?
func available_actions() -> Array:
	var with_places := abm_enabled and config.map != null
	var moves := []
	for g in species_count():
		moves.append(config.profile(g).movement)
	# Indivíduos genéricos que vivem como animais não são pessoas.
	var animals := population == null and abm_enabled and ANIMAL_MOVEMENTS.has(moves[0])
	var routine := moves.has(AbmConfig.Movement.ROUTINE)
	var pens := with_places and moves.has(AbmConfig.Movement.CONFINED)
	var exposure := CompiledModel.exposure_transition(definition) >= 0
	var human := people().has(1) and not animals
	# O abate só existe para animais. Genéricos com rotina de casa e trabalho são pessoas.
	var can_cull := population.cullable.has(1) if population != null else not routine
	return [CompiledModel.vaccine_transition(definition) >= 0, human, true, with_places and routine, can_cull,
		human, human, true, exposure, exposure and human, pens]


## Alvos possíveis de uma ação: −1 (todas as espécies possíveis) e cada espécie.
func targets_for(kind: Intervention.Kind) -> Array:
	return Intervention.possible_targets(kind, species_count(), cullable(), people())


func effective_actions() -> Array[Intervention]:
	var available := available_actions()
	return actions.filter(func(a: Intervention) -> bool: return available[a.kind] and targets_for(a.kind).has(a.species))


func copy() -> Scenario:
	var s := Scenario.new()
	s.definition = definition
	s.values = values.duplicate()
	s.density = density
	s.vital = vital
	s.population = population.copy() if population != null else null
	s.abm_enabled = abm_enabled
	s.config = config.copy()
	for a in actions:
		s.actions.append(a.copy())
	s.error = error
	return s


# --- JSON ---------------------------------------------------------------------

func to_dict() -> Dictionary:
	var profiles := []
	for g in species_count():
		profiles.append(config.profile(g).to_dict())
	var abm := {"enabled": abm_enabled, "kernel": KERNEL_IDS[config.kernel], "contact_rule": RULE_IDS[config.contact_rule],
		"profiles": profiles}
	for field: String in CONFIG_FIELDS:
		abm[field] = config.get(field)
	# Só o que veio de uma missão tem isto.
	if config.calibration_seed >= 0:
		abm["calibration_seed"] = config.calibration_seed
	if not config.budget.is_empty():
		abm["budget"] = config.budget.duplicate()
	return {"model": definition.id, "values": values.duplicate(), "density": density, "vital": vital,
		"population": population.to_dict() if population != null else null,
		"map": config.map.id if config.map != null else "", "abm": abm,
		"actions": actions.map(func(a: Intervention) -> Dictionary: return a.to_dict())}


## Campos ausentes ficam com o padrão. `population` pode ser o id de um arquivo ou a
## população inteira.
static func from_dict(d: Dictionary) -> Scenario:
	var s := Scenario.new(str(d.get("model", "sir")))
	if s.error != "":
		return s
	var given: Dictionary = d.get("values", {})
	for pid: String in given:
		s.values[pid] = float(given[pid])
	s.density = bool(d.get("density", false))
	s.vital = bool(d.get("vital", false))
	var pop: Variant = d.get("population")
	if typeof(pop) == TYPE_STRING and pop != "":
		s.population = Population.load_file(Population.DATA_DIR.path_join(pop + ".json"))
	elif typeof(pop) == TYPE_DICTIONARY:
		s.population = Population.parse(pop)
	if s.population != null and s.population.error != "":
		s.error = s.population.error
		return s
	s.use_population_profiles()
	if d.has("map"):
		var map: WorldMap = null
		if str(d["map"]) != "":
			map = WorldMap.find(str(d["map"]))
			if map == null:
				s.error = "mapa desconhecido: %s" % d["map"]
				return s
		s.set_map(map)
		s.suit_movements()
	s._read_abm(d.get("abm", {}))
	for a: Dictionary in d.get("actions", []):
		s.actions.append(Intervention.from_dict(a))
	return s


func _read_abm(d: Dictionary) -> void:
	abm_enabled = bool(d.get("enabled", true))
	for field: String in CONFIG_FIELDS:
		if d.has(field):
			config.set(field, type_convert(d[field], typeof(config.get(field))))
	config.calibration_seed = int(d.get("calibration_seed", -1))
	config.budget = (d.get("budget", {}) as Dictionary).duplicate()
	config.kernel = maxi(0, KERNEL_IDS.find(d.get("kernel", ""))) as AbmConfig.Kernel
	if d.has("contact_rule"):
		config.contact_rule = maxi(0, RULE_IDS.find(d["contact_rule"])) as AbmConfig.ContactRule
	var profiles: Array = d.get("profiles", [])
	for g in mini(profiles.size(), config.profiles.size()):
		config.profiles[g] = AbmProfile.from_dict(profiles[g], config.profiles[g])


func to_json() -> String:
	return exact_json(to_dict())


static func from_json(text: String) -> Scenario:
	var reader := JSON.new()
	if reader.parse(text) != OK or typeof(reader.data) != TYPE_DICTIONARY:
		var bad := Scenario.new()
		bad.error = "não é um objeto JSON"
		return bad
	return from_dict(decode(reader.data))


## JSON sem perda. O leitor do Godot descarta algarismos de parte dos números; esses vão como
## texto, com o decimal para quem lê e os bits exatos: "0.0049949112545427995 #3f74757a...".
static func exact_json(data: Variant) -> String:
	return JSON.stringify(_encode(data), "  ", true, true)


static func _encode(v: Variant) -> Variant:
	match typeof(v):
		TYPE_DICTIONARY:
			var out := {}
			for key: Variant in v:
				out[key] = _encode(v[key])
			return out
		TYPE_ARRAY:
			return (v as Array).map(_encode)
		TYPE_FLOAT:
			var text := JSON.stringify(v, "", true, true)
			if float(JSON.parse_string(text)) != v:
				var bits := PackedByteArray()
				bits.resize(8)
				bits.encode_double(0, v)
				return "%s #%s" % [text, bits.hex_encode()]
	return v


## Desfaz `exact_json` depois da leitura.
static func decode(v: Variant) -> Variant:
	match typeof(v):
		TYPE_DICTIONARY:
			var out := {}
			for key: Variant in v:
				out[key] = decode(v[key])
			return out
		TYPE_ARRAY:
			return (v as Array).map(decode)
		TYPE_STRING:
			var parts := (v as String).split(" #")
			if parts.size() == 2 and parts[0].is_valid_float() and parts[1].length() == 16 and parts[1].is_valid_hex_number():
				return parts[1].hex_decode().decode_double(0)
	return v
