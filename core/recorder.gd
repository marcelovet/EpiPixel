class_name Recorder
extends RefCounted
## Séries temporais de uma integração. Todas as séries têm o mesmo tamanho de `t`.

var t := PackedFloat64Array()
## Uma série por compartimento (ordem de `ModelDefinition.compartments`).
var totals: Array[PackedFloat64Array] = []
## Incidência instantânea (novas infecções/dia) e acumulada.
var incidence := PackedFloat64Array()
var cumulative := PackedFloat64Array()
## Rₜ efetivo; preenchido por `Summary.fill_rt`.
var rt := PackedFloat64Array()
## Estado completo (com subestágios) em cada ponto registrado.
var states: Array[PackedFloat64Array] = []
## Verdadeiro se algum estado negativo foi recortado para 0 (Δt grande demais).
var clipped: bool = false


func _init(compartment_count: int = 0) -> void:
	for i in compartment_count:
		totals.append(PackedFloat64Array())


func record(time: float, model: CompiledModel, x: PackedFloat64Array) -> void:
	t.append(time)
	var c := model.compartment_totals(x)
	for i in c.size():
		totals[i].append(c[i])
	incidence.append(model.incidence_rate(x))
	cumulative.append(x[model.accumulator_index])
	states.append(x.duplicate())


## Índice do último ponto com tempo ≤ `time` (busca binária).
func index_at(time: float) -> int:
	if t.is_empty():
		return -1
	var i := t.bsearch(time + 1e-9)
	return clampi(i - 1, 0, t.size() - 1)
