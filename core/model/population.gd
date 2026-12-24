class_name Population
extends RefCounted
## População multiespécie (data/populacoes/*.json): quem está exposto à doença.
## Cada espécie sobrescreve parâmetros do modelo (exceto o de transmissão e os de
## simulação, que são globais); a WAIFW dá β_gh, a taxa de transmissão da espécie h
## (fonte, coluna) para a espécie g (quem se infecta, linha). Ver docs/EQUACOES.md §7.

const DATA_DIR := "res://data/populacoes"
## Grupo de parâmetros que não varia por espécie (t_max, Δt).
const GLOBAL_GROUP := "sim"

var id: String = ""
var name_key: String = ""
var description_key: String = ""
## Id do mapa com lugares ("" = campo aberto).
var map_id: String = ""
var species_ids := PackedStringArray()
var species_names := PackedStringArray()
## Por espécie: parâmetros próprios (sobrescrevem os valores globais).
var species_params: Array[Dictionary] = []
## Por espécie: perfil padrão do ABM (ver AbmProfile.from_dict).
var species_abm: Array[Dictionary] = []
## 1 = o abate sanitário pode atingir a espécie (nunca pessoas).
var cullable := PackedByteArray()
## 1 = pessoas: só elas usam máscara, têm medo, se isolam por conta própria e se aglomeram.
var people := PackedByteArray()
## β_gh em ordem de linhas: waifw[g·G + h].
var waifw := PackedFloat64Array()
var error: String = ""


static func list_files() -> PackedStringArray:
	var out := PackedStringArray()
	for f in DirAccess.get_files_at(DATA_DIR):
		if f.ends_with(".json"):
			out.append(DATA_DIR.path_join(f))
	out.sort()
	return out


static func load_file(path: String) -> Population:
	var data: Variant = null
	if FileAccess.file_exists(path):
		data = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(data) != TYPE_DICTIONARY:
		var bad := Population.new()
		bad.error = "não foi possível ler %s como objeto JSON" % path
		return bad
	return parse(data)


static func parse(d: Dictionary) -> Population:
	var p := Population.new()
	p.id = str(d.get("id", ""))
	p.name_key = str(d.get("name", ""))
	p.description_key = str(d.get("description", ""))
	p.map_id = str(d.get("map", ""))
	for s: Dictionary in d.get("species", []):
		p.species_ids.append(str(s.get("id", "")))
		p.species_names.append(str(s.get("name", "")))
		p.species_params.append((s.get("params", {}) as Dictionary).duplicate())
		p.species_abm.append((s.get("abm", {}) as Dictionary).duplicate())
		p.cullable.append(1 if s.get("cullable", false) else 0)
		p.people.append(1 if s.get("people", false) else 0)
	p.error = p._parse_waifw(d.get("waifw", []))
	if p.error == "":
		p.error = p._validate()
	return p


func _parse_waifw(rows: Variant) -> String:
	var g := count()
	if typeof(rows) != TYPE_ARRAY or (rows as Array).size() != g:
		return "a WAIFW deve ter uma linha por espécie (%d)" % g
	for row: Variant in rows:
		if typeof(row) != TYPE_ARRAY or (row as Array).size() != g:
			return "a WAIFW deve ter uma coluna por espécie (%d)" % g
		for v: Variant in row:
			if typeof(v) != TYPE_FLOAT and typeof(v) != TYPE_INT or float(v) < 0.0:
				return "valores da WAIFW devem ser números ≥ 0"
			waifw.append(float(v))
	return ""


func _validate() -> String:
	if id == "" or count() == 0:
		return "população sem id ou sem espécies"
	for g in count():
		if species_ids[g] == "" or species_ids.count(species_ids[g]) > 1:
			return "id de espécie vazio ou repetido: '%s'" % species_ids[g]
		if float(species_params[g].get("N", 0.0)) < 1.0:
			return "a espécie %s precisa de N ≥ 1" % species_ids[g]
	return ""


## Verifica se a população serve para o modelo (o β vem só da WAIFW).
func validate_for(def: ModelDefinition) -> String:
	if transmission_parameter(def) == "":
		return "o modelo %s não tem parâmetro de transmissão" % def.id
	for g in count():
		for pid in species_params[g]:
			var p := def.parameter(pid)
			if p != null and p.transmission:
				return "a espécie %s não pode definir %s: β vem da WAIFW" % [species_ids[g], pid]
	return ""


## Id do (único) parâmetro de transmissão do modelo, ou "" se não houver.
static func transmission_parameter(def: ModelDefinition) -> String:
	for p in def.parameters:
		if p.transmission:
			return p.id
	return ""


func count() -> int:
	return species_ids.size()


func beta(g: int, h: int) -> float:
	return waifw[g * count() + h]


func set_beta(g: int, h: int, value: float) -> void:
	waifw[g * count() + h] = maxf(0.0, value)


## Maior β_gh (0 se a WAIFW for nula).
func beta_max() -> float:
	var out := 0.0
	for v in waifw:
		out = maxf(out, v)
	return out


## Valores dos parâmetros da espécie g: os globais `base`, sobrescritos pelos da
## espécie que o modelo tem (exceto transmissão e simulação).
func values_for(def: ModelDefinition, g: int, base: Dictionary) -> Dictionary:
	var out := base.duplicate()
	for pid in species_params[g]:
		var p := def.parameter(pid)
		if p != null and not p.transmission and p.group != GLOBAL_GROUP:
			out[pid] = float(species_params[g][pid])
	return out


## Parâmetros do modelo que variam por espécie (na ordem do modelo).
static func species_parameters(def: ModelDefinition) -> Array[ParameterDef]:
	var out: Array[ParameterDef] = []
	for p in def.parameters:
		if not p.transmission and p.group != GLOBAL_GROUP:
			out.append(p)
	return out


func to_dict() -> Dictionary:
	var species := []
	var rows := []
	for g in count():
		species.append({"id": species_ids[g], "name": species_names[g], "params": species_params[g].duplicate(),
			"abm": species_abm[g].duplicate(), "cullable": cullable[g] == 1, "people": people[g] == 1})
		rows.append(Array(waifw.slice(g * count(), (g + 1) * count())))
	return {"id": id, "name": name_key, "description": description_key, "map": map_id, "species": species, "waifw": rows}


func copy() -> Population:
	var c := Population.new()
	c.id = id
	c.name_key = name_key
	c.description_key = description_key
	c.map_id = map_id
	c.species_ids = species_ids.duplicate()
	c.species_names = species_names.duplicate()
	for d in species_params:
		c.species_params.append(d.duplicate())
	for d in species_abm:
		c.species_abm.append(d.duplicate())
	c.cullable = cullable.duplicate()
	c.people = people.duplicate()
	c.waifw = waifw.duplicate()
	c.error = error
	return c
