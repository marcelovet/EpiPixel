class_name Mission
extends RefCounted
## Missão (data/missoes/*.json): um cenário, uma meta, um orçamento e as medidas que o jogador
## pode decidir durante a epidemia. Os textos ficam no CSV, com a chave montada do id:
## MISSION_DOSES_TITLE, MISSION_DOSES_GOAL...

const DATA_DIR := "res://data/missoes"
## Grandezas da meta: pico de infecciosos; infecções; indivíduos que chegam ao fim sem ter
## se infectado nem sido abatidos.
const MEASURES := ["peak", "cases", "healthy"]
## Custos, com o mesmo nome em AbmControl.
const COSTS := ["doses", "home_days", "culled", "mask_days", "barrier_days"]
## Réplicas da avaliação e sucesso exigido para cumprir a meta e para a terceira estrela.
const REPLICAS := 100
const PASS := 0.8
const EXCELLENT := 0.95

var id: String = ""
var order: int = 0
## `scenario.actions` são só eventos; `scenario.config.budget`, os limites.
var scenario: Scenario
var measure: String = "peak"
## Espécie da meta (−1 = todas).
var species: int = -1
var limit: float = 0.0
## A meta é chegar ao menos a `limit` (senão, não passar dele).
var at_least: bool = false
## Custo que dá a segunda estrela, e o valor até o qual ela é dada.
var cost: String = "doses"
var cost_target: float = 0.0
## {"kind", "uses" (quantas vezes), "fixed": {campo: valor}, "choices": {campo: [valores]}}.
var tools: Array[Dictionary] = []
## Plano que cumpre a meta, para os testes: ações com "trigger", "wait" e campos.
var reference: Array[Dictionary] = []
## Sucessos sem medida nenhuma nas réplicas da avaliação.
var idle_successes: int = 0
var error: String = ""


static func load_all() -> Array[Mission]:
	var out: Array[Mission] = []
	for f in DirAccess.get_files_at(DATA_DIR):
		if f.ends_with(".json"):
			var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA_DIR.path_join(f)))
			out.append(parse(data if typeof(data) == TYPE_DICTIONARY else {}))
	out.sort_custom(func(a: Mission, b: Mission) -> bool: return a.order < b.order)
	return out


static func parse(d: Dictionary) -> Mission:
	var m := Mission.new()
	m.id = str(d.get("id", ""))
	m.order = int(d.get("order", 0))
	m.scenario = Scenario.from_dict(d.get("scenario", {}))
	m.scenario.config.budget = d.get("budget", {})
	# A avaliação substitui as réplicas do Laboratório.
	m.scenario.config.replicas = 0
	var goal: Dictionary = d.get("goal", {})
	m.measure = str(goal.get("measure", ""))
	m.species = int(goal.get("species", -1))
	m.at_least = goal.has("min")
	m.limit = float(goal.get("min", goal.get("max", 0.0)))
	m.cost = str(d.get("cost", ""))
	m.cost_target = float(d.get("cost_target", 0.0))
	m.tools.assign(d.get("tools", []))
	m.reference.assign(d.get("reference", []))
	m.idle_successes = int(d.get("idle_successes", 0))
	m.error = m.scenario.error if m.scenario.error != "" else m._validate()
	return m


func _validate() -> String:
	if id == "" or tools.is_empty():
		return "missão sem id ou sem medidas"
	if not MEASURES.has(measure):
		return "meta desconhecida: '%s'" % measure
	for name: String in scenario.config.budget.keys() + [cost]:
		if not COSTS.has(name):
			return "custo desconhecido: '%s'" % name
	var events := Intervention.only_events(scenario.actions)
	if events.size() < scenario.actions.size():
		return "o cenário de uma missão só pode ter eventos"
	var available := scenario.available_actions()
	for tool in tools:
		var kind := Intervention.KIND_IDS.find(str(tool.get("kind", "")))
		if kind < 0 or not available[kind] or Intervention.EVENTS.has(kind) or kind == Intervention.Kind.FEAR:
			return "medida impossível nesta missão: '%s'" % tool.get("kind", "")
	return ""


## Chave de tradução: key("GOAL") = MISSION_DOSES_GOAL.
func key(suffix: String) -> String:
	return "MISSION_%s_%s" % [id.to_upper(), suffix]


## A medida `tool` com as escolhas dadas ({campo: valor}); as que faltam ficam na primeira opção.
func action(tool: int, picks: Dictionary = {}) -> Intervention:
	var d := {"kind": tools[tool]["kind"]}
	d.merge(tools[tool].get("fixed", {}))
	var choices: Dictionary = tools[tool].get("choices", {})
	for field: String in choices:
		d[field] = picks.get(field, choices[field][0])
	return Intervention.from_dict(d)


## Decide `a` agora, na rodada `sim`: no dia atual, e como regra para as réplicas — tantos
## dias depois do último caso ocorrido até aqui.
static func decide(a: Intervention, sim: AbmSim) -> void:
	sim.finish_step()
	var rec := sim.recorder
	var first := rec.cumulative.bsearch(rec.cumulative[-1])
	a.start = sim.t
	a.trigger = sim.index_ids.size() + int(rec.cumulative[-1])
	a.wait = sim.t - rec.t[first]


## Valor da grandeza da meta numa rodada (terminada ou em curso).
func value(sim: AbmSim) -> float:
	var rules := sim.rules
	match measure:
		"peak":
			var top := 0.0
			var series: Array[PackedFloat64Array] = []
			for s in rules.slots:
				if rules.infectivity[s] > 0.0 and _counts_species(s / rules.compartments):
					series.append(sim.recorder.totals[s])
			for i in sim.recorder.t.size():
				var now := 0.0
				for s in series:
					now += s[i]
				top = maxf(top, now)
			return top
		"cases":
			return sim.ev_t.size() if species < 0 else sim.ev_species.count(species)
	return _never_infected(sim)


## Vivos no fim que não estavam infectados no início nem se infectaram depois.
func _never_infected(sim: AbmSim) -> float:
	var hit := {}
	for i in sim.index_ids:
		hit[i] = true
	for i in sim.ev_infectee:
		hit[i] = true
	var out := 0
	for i in sim.n:
		if sim.comp[i] < sim.rules.slots and _counts_species(sim.species[i]) and not hit.has(sim.agent_id[i]):
			out += 1
	return out


func _counts_species(g: int) -> bool:
	return species < 0 or species == g


func success(result: float) -> bool:
	return result >= limit if at_least else result <= limit


static func spent(sim: AbmSim, name: String) -> float:
	return sim.control.get(name) if sim.control != null else 0.0


## 0 a 3: meta cumprida; custo até o alvo; as duas e 95% de sucesso.
func stars(success_rate: float, mean_cost: float) -> int:
	if success_rate < PASS:
		return 0
	if mean_cost > cost_target:
		return 1
	return 3 if success_rate >= EXCELLENT else 2
