class_name CompiledModel
extends RefCounted
## Modelo pronto para integração: taxas avaliadas para um conjunto de
## parâmetros e compartimentos Erlang(k) expandidos em k subestágios
## (truque da cadeia linear). O vetor de estado tem um elemento por
## subestágio e, no fim, um acumulador da incidência acumulada.
##
## Arestas (fluxos elementares), por estado de origem x_s:
##   CONTACT:  r · x_s · Σ w_j x_j / N_vivo   (frequência)   ou   r · x_s · Σ w_j x_j (densidade)
##   LINEAR:   r · x_s     (espontânea, intervenção, morte, progressão entre subestágios)
##   BIRTH:    r · N_vivo
## Em todos os casos o fluxo sai de `src` (se ≥ 0) e entra em `dst` (se ≥ 0).

enum EdgeKind { CONTACT, LINEAR, BIRTH }

var definition: ModelDefinition
var params: Dictionary
var density: bool
var error: String = ""

## Número de estados (subestágios + acumulador).
var size: int = 0
var accumulator_index: int = 0
## Por compartimento: índice do primeiro subestágio e número de subestágios.
var stage_offset := PackedInt32Array()
var stage_count := PackedInt32Array()
## Por estado: peso infeccioso w (κ do compartimento), vivo (1/0), compartimento.
var infectious_weight := PackedFloat64Array()
var alive_mask := PackedFloat64Array()
var state_compartment := PackedInt32Array()

var edge_kind := PackedInt32Array()
var edge_src := PackedInt32Array()
var edge_dst := PackedInt32Array()
var edge_rate := PackedFloat64Array()
## Transição de origem de cada aresta; -1 para progressão interna da cadeia Erlang.
var edge_transition := PackedInt32Array()
## Cache da matriz de próxima geração (estados infectados, V⁻¹); ver R0Ngm.
var ngm_cache: Dictionary = {}


func _init(def: ModelDefinition, parameter_values: Dictionary, density_dependent: bool = false) -> void:
	definition = def
	params = parameter_values.duplicate()
	density = density_dependent
	if def.error != "":
		error = def.error
		return
	error = _build()


## Variáveis para as expressões do modelo (parâmetros + C).
func expression_vars() -> Dictionary:
	var vars := {}
	for p in definition.parameters:
		vars[p.id] = float(params.get(p.id, p.default_value))
	vars["C"] = vars.get("N", 1.0) if density else 1.0
	return vars


func _build() -> String:
	var vars := expression_vars()
	var n_comp := definition.compartments.size()
	var erlang_k := {}
	for t in definition.transitions:
		if t.is_erlang():
			var k: int = int(t.erlang_k) if typeof(t.erlang_k) == TYPE_INT else int(round(vars[t.erlang_k]))
			erlang_k[t.from_id] = maxi(1, k)
	stage_offset.resize(n_comp)
	stage_count.resize(n_comp)
	var offset := 0
	for ci in n_comp:
		var c := definition.compartments[ci]
		var k: int = erlang_k.get(c.id, 1)
		stage_offset[ci] = offset
		stage_count[ci] = k
		var w := 0.0
		if typeof(c.infectivity) == TYPE_STRING:
			w = vars[c.infectivity]
		else:
			w = float(c.infectivity)
		for j in k:
			infectious_weight.append(w)
			alive_mask.append(1.0 if c.alive else 0.0)
			state_compartment.append(ci)
		offset += k
	accumulator_index = offset
	size = offset + 1
	infectious_weight.append(0.0)
	alive_mask.append(0.0)
	state_compartment.append(-1)

	for ti in definition.transitions.size():
		var t := definition.transitions[ti]
		var r := Expr.evaluate(t.rate_expr, vars)
		if is_nan(r) or r < 0.0:
			return "taxa inválida (%s = %s) na transição %s→%s" % [t.rate_expr, str(r), t.from_id, t.to_id]
		var to_state := -1
		if t.to_id != "":
			to_state = stage_offset[definition.compartment_index(t.to_id)]
		match t.type:
			TransitionDef.Type.BIRTH:
				_add_edge(EdgeKind.BIRTH, -1, to_state, r, ti)
			TransitionDef.Type.CONTACT:
				var fi := definition.compartment_index(t.from_id)
				for j in stage_count[fi]:
					_add_edge(EdgeKind.CONTACT, stage_offset[fi] + j, to_state, r, ti)
			_:
				var fi := definition.compartment_index(t.from_id)
				var first := stage_offset[fi]
				var k := stage_count[fi]
				if t.is_erlang():
					for j in k - 1:
						_add_edge(EdgeKind.LINEAR, first + j, first + j + 1, k * r, -1)
					_add_edge(EdgeKind.LINEAR, first + k - 1, to_state, k * r, ti)
				else:
					for j in k:
						_add_edge(EdgeKind.LINEAR, first + j, to_state, r, ti)
	return ""


func _add_edge(kind: EdgeKind, src: int, dst: int, rate: float, transition: int) -> void:
	edge_kind.append(kind)
	edge_src.append(src)
	edge_dst.append(dst)
	edge_rate.append(rate)
	edge_transition.append(transition)


## Estado inicial: I₀ no compartimento-semente, valores do JSON (limitados ao que
## resta de N) e o restante no compartimento `remainder`. Tudo no 1º subestágio.
func initial_state() -> PackedFloat64Array:
	var x := PackedFloat64Array()
	x.resize(size)
	var vars := expression_vars()
	var n := maxf(0.0, vars.get("N", 0.0))
	var seeded := clampf(vars.get("I0", 0.0), 0.0, n)
	var available := n - seeded
	var values: Dictionary = definition.initial.get("values", {})
	var requested := {}
	var requested_total := 0.0
	for cid in values:
		var v := maxf(0.0, Expr.evaluate(str(values[cid]), vars))
		requested[cid] = v
		requested_total += v
	var scale := 1.0
	if requested_total > available and requested_total > 0.0:
		scale = available / requested_total
	var seed_i := definition.compartment_index(definition.initial["seed"])
	var rest_i := definition.compartment_index(definition.initial["remainder"])
	x[stage_offset[seed_i]] += seeded
	var used := seeded
	for cid in requested:
		var v: float = requested[cid] * scale
		x[stage_offset[definition.compartment_index(cid)]] += v
		used += v
	x[stage_offset[rest_i]] += maxf(0.0, n - used)
	return x


func alive_total(x: PackedFloat64Array) -> float:
	var total := 0.0
	for i in accumulator_index:
		total += alive_mask[i] * x[i]
	return total


## Pressão de infecção Σ w_j x_j / N (frequência) ou Σ w_j x_j (densidade).
func infection_pressure(x: PackedFloat64Array) -> float:
	var foi := 0.0
	for i in accumulator_index:
		foi += infectious_weight[i] * x[i]
	if not density:
		var n := alive_total(x)
		foi = foi / n if n > 0.0 else 0.0
	return foi


func _edge_flux(e: int, x: PackedFloat64Array, pressure: float, n_alive: float) -> float:
	match edge_kind[e]:
		EdgeKind.CONTACT:
			return edge_rate[e] * x[edge_src[e]] * pressure
		EdgeKind.BIRTH:
			return edge_rate[e] * n_alive
		_:
			return edge_rate[e] * x[edge_src[e]]


func derivatives(x: PackedFloat64Array) -> PackedFloat64Array:
	var dx := PackedFloat64Array()
	dx.resize(size)
	var pressure := infection_pressure(x)
	var n_alive := alive_total(x)
	for e in edge_kind.size():
		var flux := _edge_flux(e, x, pressure, n_alive)
		if edge_src[e] >= 0:
			dx[edge_src[e]] -= flux
		if edge_dst[e] >= 0:
			dx[edge_dst[e]] += flux
		if edge_kind[e] == EdgeKind.CONTACT:
			dx[accumulator_index] += flux
	return dx


## Fluxo de cada transição da definição (mesma ordem de `definition.transitions`).
func transition_fluxes(x: PackedFloat64Array) -> PackedFloat64Array:
	var out := PackedFloat64Array()
	out.resize(definition.transitions.size())
	var pressure := infection_pressure(x)
	var n_alive := alive_total(x)
	for e in edge_kind.size():
		if edge_transition[e] >= 0:
			out[edge_transition[e]] += _edge_flux(e, x, pressure, n_alive)
	return out


## Incidência instantânea (novas infecções por dia).
func incidence_rate(x: PackedFloat64Array) -> float:
	var pressure := infection_pressure(x)
	var total := 0.0
	for e in edge_kind.size():
		if edge_kind[e] == EdgeKind.CONTACT:
			total += edge_rate[e] * x[edge_src[e]] * pressure
	return total


## Soma dos subestágios por compartimento (ordem de `definition.compartments`).
func compartment_totals(x: PackedFloat64Array) -> PackedFloat64Array:
	var out := PackedFloat64Array()
	out.resize(definition.compartments.size())
	for ci in out.size():
		for j in stage_count[ci]:
			out[ci] += x[stage_offset[ci] + j]
	return out
