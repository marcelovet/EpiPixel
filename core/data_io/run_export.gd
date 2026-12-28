class_name RunExport
extends RefCounted
## Os arquivos de dados de uma simulação, como texto: séries, casos, transmissões e metadados.
## Nomes de arquivos em português; colunas em inglês, sem acento, iguais em qualquer idioma.
## Vírgula separa colunas, ponto separa decimais e campo vazio = não se aplica.

const FORMAT := 1
const METADATA := "metadados.json"
const END_REASONS := ["ongoing", "recovered", "death", "culled", "disease_death"]
const OUTSIDE := "outside"
## Casas decimais dos números.
const DECIMALS := 10

## O cenário que gerou os dados: com ele se refaz a rodada.
var scenario: Scenario
var model: CompiledModel
## EDO (null = não exportar), sem as medidas (null = não há) e se ela representa as ações.
var ode: Recorder
var free_ode: Recorder
var ode_represents_actions: bool = true
var step: float = 0.0
## Rodada da tela (null = ABM desligado) e réplicas (`Ensemble.result`, vazio se não terminaram).
var sim: AbmSim
var replicas: Dictionary = {}
## Avaliação de uma missão (`MissionEvaluation.result`) e outros metadados.
var evaluation: Dictionary = {}
var extra: Dictionary = {}


static func number(v: float) -> String:
	return "" if is_nan(v) or is_inf(v) else String.num(v, DECIMALS)


func files() -> Dictionary:
	var out := {}
	if ode != null:
		out["serie_edo.csv"] = _ode_table(ode)
		if free_ode != null:
			out["serie_edo_sem_medidas.csv"] = _ode_table(free_ode)
	if sim != null:
		out["serie_abm.csv"] = _abm_table()
		out["casos.csv"] = _case_table()
		out["transmissao.csv"] = _transmission_table()
	if evaluation.has("values"):
		out["avaliacao.csv"] = _evaluation_table()
	out[METADATA] = Scenario.exact_json(metadata())
	return out


func metadata() -> Dictionary:
	var d := {
		"format": FORMAT, "game": "EpiPixel", "version": str(ProjectSettings.get_setting("application/config/version")),
		"godot": Engine.get_version_info()["string"], "platform": OS.get_name(), "time_unit": "days", "step": step,
		"ode_represents_actions": ode_represents_actions, "scenario": scenario.to_dict(),
	}
	if sim != null:
		d["exported_until"] = sim.t
		d["run_finished"] = sim.done()
		d["mean_contacts"] = Array(sim.c_bar)
		var seeds := []
		for i in replicas.get("runs", []).size():
			seeds.append(Ensemble.replica_seed(sim.config.seed, i))
		d["replica_seeds"] = seeds
	d.merge(extra)
	return d


# --- Tabelas --------------------------------------------------------------------

## "S", ou "S_human" com uma população.
func _slot_names() -> PackedStringArray:
	var out := PackedStringArray()
	var compartments := scenario.definition.compartments
	for s in model.slot_count():
		var name: String = compartments[s % compartments.size()].id
		out.append(name if scenario.population == null else "%s_%s" % [name, scenario.population.species_ids[s / compartments.size()]])
	return out


func _header(first: Array, rt_name: String) -> String:
	return ",".join(first + Array(_slot_names()) + ["incidence", "cumulative_infections", rt_name])


static func _rows(out: PackedStringArray, prefix: String, t: PackedFloat64Array, totals: Array, others: Array) -> void:
	var columns: Array[PackedFloat64Array] = []
	columns.assign([t] + Array(totals) + others)
	var cells := PackedStringArray()
	cells.resize(columns.size())
	for i in t.size():
		for c in columns.size():
			cells[c] = number(columns[c][i]) if i < columns[c].size() else ""
		out.append(prefix + ",".join(cells))


static func _text(lines: PackedStringArray) -> String:
	return "\n".join(lines) + "\n"


func _ode_table(rec: Recorder) -> String:
	var lines := PackedStringArray([_header(["t"], "rt_instant")])
	_rows(lines, "", rec.t, rec.totals, [rec.incidence, rec.cumulative, rec.rt])
	return _text(lines)


func _abm_table() -> String:
	var lines := PackedStringArray([_header(["replica", "t"], "rt_cohort")])
	var rec := sim.recorder
	_rows(lines, "0,", rec.t, rec.totals, [rec.incidence, rec.cumulative, AbmMetrics.cohort_rt(sim)])
	var runs: Array = replicas.get("runs", [])
	for i in runs.size():
		var run: Dictionary = runs[i]
		_rows(lines, "%d," % (i + 1), run["t"], run["totals"], [run["incidence"], run["cumulative"], run["rt"]])
	return _text(lines)


func _species(g: int) -> String:
	return scenario.species_id(g)


func _case_table() -> String:
	var lines := PackedStringArray(["infection_id,agent_id,species,group,t_infection,t_infectious,t_end,end_reason,origin,infector_id,infector_infection_id,x,y,place"])
	var map := sim.config.map
	var first := sim.index_ids.size()
	for r in sim.case_agent.size():
		var source := sim.case_source[r]
		var home := sim.case_home[r]
		var origin := "initial" if r < first else ("contact" if source >= 0 else "imported")
		var place := ""
		if map != null:
			var z := map.zone_at(sim.case_x[r], sim.case_y[r])
			place = WorldMap.KIND_IDS[map.kind[z]] if z >= 0 else OUTSIDE
		lines.append(",".join([str(r), str(sim.case_agent[r]), _species(sim.case_species[r]),
			"%s_%d" % [WorldMap.KIND_IDS[map.kind[home]], home] if home >= 0 else "",
			number(sim.case_t[r]), number(sim.case_onset[r]), number(sim.case_end[r]), END_REASONS[sim.case_reason[r]], origin,
			str(sim.case_agent[source]) if source >= 0 else "", str(source) if source >= 0 else "",
			number(sim.case_x[r]), number(sim.case_y[r]), place]))
	return _text(lines)


## Uma linha por transmissão conhecida, com o tempo de infecção dos dois.
func _transmission_table() -> String:
	var lines := PackedStringArray(["infector_infection_id,infection_id,infector_id,agent_id,infector_species,species,t_infector,t_infection"])
	for r in sim.case_agent.size():
		var source := sim.case_source[r]
		if source >= 0:
			lines.append(",".join([str(source), str(r), str(sim.case_agent[source]), str(sim.case_agent[r]),
				_species(sim.case_species[source]), _species(sim.case_species[r]), number(sim.case_t[source]), number(sim.case_t[r])]))
	return _text(lines)


func _evaluation_table() -> String:
	var lines := PackedStringArray(["replica,seed,value,cost,success"])
	for i in evaluation["values"].size():
		lines.append("%d,%d,%s,%s,%d" % [i + 1, evaluation["seeds"][i], number(evaluation["values"][i]),
			number(evaluation["costs"][i]), evaluation["met"][i]])
	return _text(lines)
