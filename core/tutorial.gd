class_name Tutorial
extends RefCounted
## Tutorial guiado (data/tutoriais/*.json): um cenário, passos e um quiz.
## Tipos de passo: "text" (explicação), "predict" (prever antes de ver; sem nota) e "do"
## (fazer algo no Laboratório). Os textos ficam no CSV, com a chave montada do id e da
## posição: TUT_SIR_S2, TUT_SIR_S2_DONE, TUT_SIR_S3_O1, TUT_SIR_Q1, TUT_SIR_Q1_O2_WHY...
## `facts` liga cada número citado nos textos ao motor; um teste os recalcula.

const DATA_DIR := "res://data/tutoriais"
const STEP_TYPES := ["text", "predict", "do"]

var id: String = ""
var order: int = 0
var scenario: Scenario
## {"type", "options" (predict), "unlock": [parâmetros] e "check" (do)}.
var steps: Array[Dictionary] = []
## {"options": quantas, "answer": índice da certa}.
var quiz: Array[Dictionary] = []
var facts: Array[Dictionary] = []
var error: String = ""


## Todos os tutoriais, na ordem em que se fazem.
static func load_all() -> Array[Tutorial]:
	var out: Array[Tutorial] = []
	for f in DirAccess.get_files_at(DATA_DIR):
		if f.ends_with(".json"):
			var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA_DIR.path_join(f)))
			out.append(parse(data if typeof(data) == TYPE_DICTIONARY else {}))
	out.sort_custom(func(a: Tutorial, b: Tutorial) -> bool: return a.order < b.order)
	return out


static func parse(d: Dictionary) -> Tutorial:
	var t := Tutorial.new()
	t.id = str(d.get("id", ""))
	t.order = int(d.get("order", 0))
	t.scenario = Scenario.from_dict(d.get("scenario", {}))
	t.steps.assign(d.get("steps", []))
	t.quiz.assign(d.get("quiz", []))
	t.facts.assign(d.get("facts", []))
	t.error = t.scenario.error if t.scenario.error != "" else t._validate()
	return t


func _validate() -> String:
	if id == "" or steps.is_empty():
		return "tutorial sem id ou sem passos"
	for step in steps:
		if not STEP_TYPES.has(step.get("type")):
			return "tipo de passo desconhecido: %s" % step.get("type")
		if step["type"] == "do" and (step.get("check", {}) as Dictionary).is_empty():
			return "um passo \"do\" precisa de \"check\""
		for pid: String in step.get("unlock", []):
			if not scenario.definition.has_parameter(pid):
				return "parâmetro desconhecido: %s" % pid
	for question in quiz:
		if int(question["answer"]) < 0 or int(question["answer"]) >= int(question["options"]):
			return "resposta fora das alternativas"
	return ""


## Chave de tradução: key("S2_DONE") = TUT_SIR_S2_DONE.
func key(suffix: String) -> String:
	return "TUT_%s_%s" % [id.to_upper(), suffix]


## O passo `index` foi cumprido? `check`: {"param", "value"} ou {"day"}.
func is_done(index: int, values: Dictionary, day: float) -> bool:
	var check: Dictionary = steps[index].get("check", {})
	if check.has("day"):
		return day >= float(check["day"]) - 1e-6
	if check.has("param"):
		var p := scenario.definition.parameter(check["param"])
		return absf(float(values[p.id]) - float(check["value"])) < 0.5 * p.step
	return true
