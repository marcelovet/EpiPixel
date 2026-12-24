class_name CompiledModel
extends RefCounted
## Modelo pronto para integração: taxas avaliadas para um conjunto de
## parâmetros e compartimentos Erlang(k) expandidos em k subestágios
## (truque da cadeia linear). O vetor de estado tem um elemento por
## subestágio e, no fim, um acumulador da incidência acumulada.
##
## Com uma `Population`, há um bloco de compartimentos por espécie: o "slot"
## s = g·C + c identifica espécie g e compartimento c (com uma espécie, slot = c).
##
## Arestas (fluxos elementares), por estado de origem x_s:
##   CONTACT:  r · x_s · Σ_{j∈h} w_j x_j / N_h   (frequência)   ou   sem / N_h (densidade),
##             h = espécie-fonte da aresta, r avaliado com β = β_gh (WAIFW)
##   LINEAR:   r · x_s     (espontânea, intervenção, morte, progressão entre subestágios)
##   BIRTH:    r · N_g (nascimentos na própria espécie)
##   DOSE:     r (doses por dia), enquanto houver ao menos um indivíduo na origem;
##             repartidas entre as camadas da espécie na proporção dos que restam
##   IMPORT:   como DOSE, mas a infecção veio de fora: conta como caso
## Com medidas, cada compartimento pode ter camadas (quem adere) e, se infeccioso, partes
## isoladas: subestágios na ordem camada, parte, estágio.
## Em todos os casos o fluxo sai de `src` (se ≥ 0) e entra em `dst` (se ≥ 0).

enum EdgeKind { CONTACT, LINEAR, BIRTH, DOSE, IMPORT }

var definition: ModelDefinition
var params: Dictionary
var density: bool
var error: String = ""
## Espécies (null = uma espécie, só com `params`).
var population: Population = null
var species: int = 1

## Número de estados (subestágios + acumulador).
var size: int = 0
var accumulator_index: int = 0
## Por slot: índice do primeiro subestágio e número de subestágios.
var stage_offset := PackedInt32Array()
var stage_count := PackedInt32Array()
## Por estado: peso infeccioso w (κ do compartimento), vivo (1/0), compartimento, espécie.
var infectious_weight := PackedFloat64Array()
var alive_mask := PackedFloat64Array()
var state_compartment := PackedInt32Array()
var state_group := PackedInt32Array()
var state_layer := PackedInt32Array()

var edge_kind := PackedInt32Array()
var edge_src := PackedInt32Array()
var edge_dst := PackedInt32Array()
var edge_rate := PackedFloat64Array()
## Transição de origem de cada aresta; -1 para progressão interna da cadeia Erlang.
var edge_transition := PackedInt32Array()
## Espécie da aresta: grupo-fonte (CONTACT; ver `pool_group`), espécie que nasce (BIRTH) ou da origem (LINEAR).
var edge_group := PackedInt32Array()

## Grupos-fonte de contato: primeiro um por espécie; depois, os participantes de cada
## aglomeração (espécie e bit da camada; −1 = a espécie inteira).
var pool_group := PackedInt32Array()
var pool_bit := PackedInt32Array()
## Fator dos contatos de cada espécie que se infecta (medo); vazio = 1. Ver Timeline.
var contact_scale := PackedFloat64Array()

## Medidas ativas (null = nenhuma).
var modifiers: ModelModifiers = null
var _group_vars: Array[Dictionary] = []
## Cache da matriz de próxima geração (estados infectados, V⁻¹); ver R0Ngm.
var ngm_cache: Dictionary = {}


func _init(def: ModelDefinition, parameter_values: Dictionary, density_dependent: bool = false, pop: Population = null,
		mods: ModelModifiers = null) -> void:
	modifiers = mods
	definition = def
	params = parameter_values.duplicate()
	density = density_dependent
	population = pop
	if def.error != "":
		error = def.error
		return
	if pop != null:
		if pop.error != "":
			error = pop.error
			return
		error = pop.validate_for(def)
		if error != "":
			return
		species = pop.count()
	for g in species:
		_group_vars.append(_vars_for(g))
	error = _build()


func _vars_for(g: int) -> Dictionary:
	var base := params if population == null else population.values_for(definition, g, params)
	var vars := {}
	for p in definition.parameters:
		vars[p.id] = float(base.get(p.id, p.default_value))
	vars["C"] = vars.get("N", 1.0) if density else 1.0
	return vars


## Variáveis para as expressões do modelo (parâmetros + C). Com várias espécies,
## N e I₀ são os totais e os demais valores são os da espécie 0 (use `group_vars`).
func expression_vars() -> Dictionary:
	if species == 1:
		return _group_vars[0].duplicate() if not _group_vars.is_empty() else _vars_for(0)
	var vars := _group_vars[0].duplicate()
	vars["N"] = total_n()
	vars["I0"] = 0.0
	for g in species:
		vars["I0"] += _group_vars[g].get("I0", 0.0)
	vars["C"] = vars["N"] if density else 1.0
	return vars


## Variáveis da espécie g (com C = N_g na densidade).
func group_vars(g: int) -> Dictionary:
	return _group_vars[g]


func total_n() -> float:
	var n := 0.0
	for g in species:
		n += maxf(0.0, _group_vars[g].get("N", 0.0))
	return n


## Slot da espécie g e compartimento c.
func slot(g: int, c: int) -> int:
	return g * definition.compartments.size() + c


func slot_count() -> int:
	return species * definition.compartments.size()


func _build() -> String:
	var n_comp := definition.compartments.size()
	stage_offset.resize(slot_count())
	stage_count.resize(slot_count())
	var offset := 0
	for g in species:
		var vars := _group_vars[g]
		var erlang_k := {}
		for t in definition.transitions:
			if t.is_erlang():
				var k: int = int(t.erlang_k) if typeof(t.erlang_k) == TYPE_INT else int(round(vars[t.erlang_k]))
				erlang_k[t.from_id] = maxi(1, k)
		for ci in n_comp:
			var c := definition.compartments[ci]
			var k: int = erlang_k.get(c.id, 1)
			stage_offset[slot(g, ci)] = offset
			var parts := _parts(g, ci)
			stage_count[slot(g, ci)] = k * parts * layer_count(g)
			var w := 0.0
			if typeof(c.infectivity) == TYPE_STRING:
				w = vars[c.infectivity]
			else:
				w = float(c.infectivity)
			for l in layer_count(g):
				var layer_w := w * _layer_factor(g, l)
				for j in k * parts:
					infectious_weight.append(layer_w if j < k else layer_w * (1.0 - modifiers.isolations[g][j / k - 1].efficacy))
					alive_mask.append(1.0 if c.alive else 0.0)
					state_compartment.append(ci)
					state_group.append(g)
					state_layer.append(l)
			offset += k * parts * layer_count(g)
	accumulator_index = offset
	size = offset + 1
	infectious_weight.append(0.0)
	alive_mask.append(0.0)
	state_compartment.append(-1)
	state_group.append(-1)
	state_layer.append(-1)
	for g in species:
		pool_group.append(g)
		pool_bit.append(-1)
	for g in species:
		var err := _build_group(g)
		if err != "":
			return err
	return ""


## Taxa da transição por contato `ti` para a espécie g com fonte h: a expressão da
## transição avaliada com os parâmetros de g e, com várias espécies, β = β_gh.
## `unit` = true avalia com os parâmetros de transmissão = 1 (modo livre do ABM).
func contact_rate(g: int, ti: int, h: int, unit: bool = false) -> float:
	var vars := _group_vars[g].duplicate()
	if unit:
		for p in definition.parameters:
			if p.transmission:
				vars[p.id] = 1.0
	elif population != null:
		vars[Population.transmission_parameter(definition)] = population.beta(g, h)
	return Expr.evaluate(definition.transitions[ti].rate_expr, vars)


## 1 (circulando) + uma parte por ação de isolamento, nos compartimentos infecciosos.
func _parts(g: int, compartment: int) -> int:
	return 1 + modifiers.isolations[g].size() if modifiers != null and definition.compartments[compartment].is_infectious() else 1


## O estado i pertence ao grupo-fonte p?
func in_pool(i: int, p: int) -> bool:
	return state_group[i] == pool_group[p] and (pool_bit[p] < 0 \
		or modifiers.layer_bits[state_group[i]][state_layer[i]] & (1 << pool_bit[p]) != 0)


func layer_count(g: int) -> int:
	return modifiers.layer_share[g].size() if modifiers != null else 1


func _layer_factor(g: int, l: int) -> float:
	return modifiers.layer_factor[g][l] if modifiers != null else 1.0


## Primeiro subestágio da camada l no slot s.
func layer_offset(s: int, l: int) -> int:
	return stage_offset[s] + l * (stage_count[s] / layer_count(s / definition.compartments.size()))


## Reparte entre as camadas os indivíduos postos no primeiro subestágio de cada slot.
func spread_layers(x: PackedFloat64Array) -> void:
	for s in slot_count():
		var g := s / definition.compartments.size()
		if layer_count(g) > 1:
			var total := x[stage_offset[s]]
			for l in layer_count(g):
				x[layer_offset(s, l)] = total * modifiers.layer_share[g][l]


## Arestas das medidas ativas na espécie g.
func _build_modifiers(g: int) -> void:
	for ci in definition.compartments.size():
		var parts := _parts(g, ci)
		var k := stage_count[slot(g, ci)] / (parts * layer_count(g))
		for p in parts - 1:
			var isolation: ModelModifiers.Isolation = modifiers.isolations[g][p]
			for l in layer_count(g):
				var first := layer_offset(slot(g, ci), l)
				for j in k:
					if isolation.rates[l] > 0.0:
						_add_edge(EdgeKind.LINEAR, first + j, first + (p + 1) * k + j, isolation.rates[l], -1, g)
		for quit: Array in modifiers.quits[g]:
			for j in k * parts:
				_add_edge(EdgeKind.LINEAR, layer_offset(slot(g, ci), quit[0]) + j, layer_offset(slot(g, ci), quit[1]) + j, quit[2], -1, g)
	var ti := vaccine_transition(definition)
	if ti >= 0 and modifiers.doses[g] > 0.0:
		_add_flow(EdgeKind.DOSE, g, ti, modifiers.doses[g] * vaccine_response(g))
	if modifiers.imports[g] > 0.0:
		# Quem chega toma o lugar de alguém sorteado, e vira caso conforme o risco dele.
		for k in definition.transitions.size():
			var risk := relative_risk(g, k)
			if risk > 0.0:
				_add_flow(EdgeKind.IMPORT, g, k, risk * modifiers.imports[g] / maxf(1.0, float(group_vars(g)["N"])))
	for gathering: ModelModifiers.Gathering in modifiers.gatherings[g]:
		_add_gathering(g, gathering)


## Fluxo em cada camada pelo caminho da transição ti: DOSE em indivíduos por dia, repartidos
## entre as camadas; IMPORT por suscetível, por dia.
func _add_flow(kind: EdgeKind, g: int, ti: int, rate: float) -> void:
	var t := definition.transitions[ti]
	for l in layer_count(g):
		_add_edge(kind, layer_offset(slot(g, definition.compartment_index(t.from_id)), l),
			layer_offset(slot(g, definition.compartment_index(t.to_id)), l), rate, ti, g)


## Contatos extras entre participantes, com o mesmo β do par (g, g).
func _add_gathering(g: int, gathering: ModelModifiers.Gathering) -> void:
	pool_group.append(g)
	pool_bit.append(gathering.bit)
	var pool := pool_group.size() - 1
	for ti in definition.transitions.size():
		var t := definition.transitions[ti]
		if t.type != TransitionDef.Type.CONTACT:
			continue
		var from := slot(g, definition.compartment_index(t.from_id))
		for l in modifiers.adherent(g, gathering.bit):
			for j in stage_count[from] / layer_count(g):
				_add_edge(EdgeKind.CONTACT, layer_offset(from, l) + j, layer_offset(slot(g, definition.compartment_index(t.to_id)), l),
					contact_rate(g, ti, g) * _layer_factor(g, l) * gathering.extra, ti, pool)


## Índice da transição de vacinação do modelo (−1 se não houver).
static func vaccine_transition(def: ModelDefinition) -> int:
	for ti in def.transitions.size():
		if def.transitions[ti].type == TransitionDef.Type.INTERVENTION:
			return ti
	return -1


## Transição pela qual um suscetível se infecta (a primeira por contato que sai do
## compartimento inicial); −1 se não houver.
static func exposure_transition(def: ModelDefinition) -> int:
	for ti in def.transitions.size():
		if def.transitions[ti].type == TransitionDef.Type.CONTACT and def.transitions[ti].from_id == str(def.initial["remainder"]):
			return ti
	return -1


## Risco de infecção pela transição ti, em relação ao de um suscetível: 1 para S, 1 − ε para
## o vacinado leaky, 0 se ti não é uma infecção.
func relative_risk(g: int, ti: int) -> float:
	var reference := exposure_transition(definition)
	if reference < 0 or definition.transitions[ti].type != TransitionDef.Type.CONTACT:
		return 0.0
	return contact_rate(g, ti, 0, true) / contact_rate(g, reference, 0, true)


## Fração das doses que protege: a taxa de vacinação do modelo com ν = 1 (ε na
## tudo-ou-nada; 1 na leaky, em que todo vacinado muda de compartimento).
func vaccine_response(g: int) -> float:
	var vars := _group_vars[g].duplicate()
	vars["nu"] = 1.0
	return Expr.evaluate(definition.transitions[vaccine_transition(definition)].rate_expr, vars)


func _build_group(g: int) -> String:
	var vars := _group_vars[g]
	for ti in definition.transitions.size():
		var t := definition.transitions[ti]
		var r := Expr.evaluate(t.rate_expr, vars)
		if is_nan(r) or r < 0.0:
			return "taxa inválida (%s = %s) na transição %s→%s" % [t.rate_expr, str(r), t.from_id, t.to_id]
		for l in layer_count(g):
			var to_state := -1
			if t.to_id != "":
				to_state = layer_offset(slot(g, definition.compartment_index(t.to_id)), l)
			match t.type:
				TransitionDef.Type.BIRTH:
					_add_edge(EdgeKind.BIRTH, -1, to_state, r, ti, g)
				TransitionDef.Type.CONTACT:
					var fi := slot(g, definition.compartment_index(t.from_id))
					for h in species:
						var rh := r if population == null else contact_rate(g, ti, h)
						if is_nan(rh) or rh < 0.0:
							return "taxa inválida (%s) na transição %s→%s" % [t.rate_expr, t.from_id, t.to_id]
						for j in stage_count[fi] / layer_count(g):
							_add_edge(EdgeKind.CONTACT, layer_offset(fi, l) + j, to_state, rh * _layer_factor(g, l), ti, h)
				_:
					var fi := slot(g, definition.compartment_index(t.from_id))
					var first := layer_offset(fi, l)
					var parts := _parts(g, definition.compartment_index(t.from_id))
					var k := stage_count[fi] / (parts * layer_count(g))
					for part in parts:
						if t.is_erlang():
							for j in k - 1:
								_add_edge(EdgeKind.LINEAR, first + j, first + j + 1, k * r, -1, g)
							_add_edge(EdgeKind.LINEAR, first + k - 1, to_state, k * r, ti, g)
						else:
							for j in k:
								_add_edge(EdgeKind.LINEAR, first + j, to_state, r, ti, g)
						first += k
	if modifiers != null:
		_build_modifiers(g)
	return ""


func _add_edge(kind: EdgeKind, src: int, dst: int, rate: float, transition: int, group: int) -> void:
	edge_kind.append(kind)
	edge_src.append(src)
	edge_dst.append(dst)
	edge_rate.append(rate)
	edge_transition.append(transition)
	edge_group.append(group)


## Estado inicial (por espécie): I₀ no compartimento-semente, valores do JSON
## (limitados ao que resta de N) e o restante no compartimento `remainder`.
## Tudo no 1º subestágio.
func initial_state() -> PackedFloat64Array:
	var x := PackedFloat64Array()
	x.resize(size)
	for g in species:
		_fill_initial(x, g)
	spread_layers(x)
	return x


func _fill_initial(x: PackedFloat64Array, g: int) -> void:
	var vars := _group_vars[g]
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
	var seed_i := slot(g, definition.compartment_index(definition.initial["seed"]))
	var rest_i := slot(g, definition.compartment_index(definition.initial["remainder"]))
	x[stage_offset[seed_i]] += seeded
	var used := seeded
	for cid in requested:
		var v: float = requested[cid] * scale
		x[stage_offset[slot(g, definition.compartment_index(cid))]] += v
		used += v
	x[stage_offset[rest_i]] += maxf(0.0, n - used)


func alive_total(x: PackedFloat64Array) -> float:
	var total := 0.0
	for i in accumulator_index:
		total += alive_mask[i] * x[i]
	return total


## População viva de cada espécie.
func species_alive(x: PackedFloat64Array) -> PackedFloat64Array:
	var out := PackedFloat64Array()
	out.resize(species)
	for i in accumulator_index:
		out[state_group[i]] += alive_mask[i] * x[i]
	return out


## Pressão de infecção de cada grupo-fonte (espécies e, depois, aglomerações) h: Σ_{j∈h} w_j x_j / N_h (frequência)
## ou Σ_{j∈h} w_j x_j (densidade).
func infection_pressure(x: PackedFloat64Array) -> PackedFloat64Array:
	var foi := PackedFloat64Array()
	foi.resize(species)
	for i in accumulator_index:
		foi[state_group[i]] += infectious_weight[i] * x[i]
	if not density:
		var n := species_alive(x)
		for h in species:
			foi[h] = foi[h] / n[h] if n[h] > 0.0 else 0.0
		for p in range(species, pool_group.size()):
			foi.append(_pool_sum(p, x) / n[pool_group[p]] if n[pool_group[p]] > 0.0 else 0.0)
	else:
		for p in range(species, pool_group.size()):
			foi.append(_pool_sum(p, x))
	return foi


func _pool_sum(p: int, x: PackedFloat64Array) -> float:
	var total := 0.0
	for i in accumulator_index:
		if in_pool(i, p):
			total += infectious_weight[i] * x[i]
	return total


func _scale(e: int) -> float:
	return contact_scale[state_group[edge_src[e]]] if not contact_scale.is_empty() else 1.0


func _edge_flux(e: int, x: PackedFloat64Array, pressure: PackedFloat64Array, n_alive: PackedFloat64Array) -> float:
	match edge_kind[e]:
		EdgeKind.CONTACT:
			return edge_rate[e] * x[edge_src[e]] * pressure[edge_group[e]] * _scale(e)
		EdgeKind.BIRTH:
			if edge_rate[e] == 0.0 or layer_count(edge_group[e]) == 1:
				return edge_rate[e] * n_alive[edge_group[e]]
			# Quem nasce repõe um indivíduo da mesma camada, como no ABM.
			var alive := 0.0
			for i in accumulator_index:
				if state_group[i] == edge_group[e] and state_layer[i] == state_layer[edge_dst[e]]:
					alive += alive_mask[i] * x[i]
			return edge_rate[e] * alive
		EdgeKind.DOSE:
			var pool := 0.0
			for l in layer_count(edge_group[e]):
				pool += x[layer_offset(slot(edge_group[e], state_compartment[edge_src[e]]), l)]
			return edge_rate[e] * minf(1.0, pool) * x[edge_src[e]] / pool if pool > 0.0 else 0.0
		_:
			return edge_rate[e] * x[edge_src[e]]


func derivatives(x: PackedFloat64Array) -> PackedFloat64Array:
	var dx := PackedFloat64Array()
	dx.resize(size)
	var pressure := infection_pressure(x)
	var n_alive := species_alive(x)
	for e in edge_kind.size():
		var flux := _edge_flux(e, x, pressure, n_alive)
		if edge_src[e] >= 0:
			dx[edge_src[e]] -= flux
		if edge_dst[e] >= 0:
			dx[edge_dst[e]] += flux
		if edge_kind[e] == EdgeKind.CONTACT or edge_kind[e] == EdgeKind.IMPORT:
			dx[accumulator_index] += flux
	return dx


## Fluxo de cada transição da definição (mesma ordem de `definition.transitions`).
func transition_fluxes(x: PackedFloat64Array) -> PackedFloat64Array:
	var out := PackedFloat64Array()
	out.resize(definition.transitions.size())
	var pressure := infection_pressure(x)
	var n_alive := species_alive(x)
	for e in edge_kind.size():
		if edge_transition[e] >= 0:
			out[edge_transition[e]] += _edge_flux(e, x, pressure, n_alive)
	return out


## Incidência instantânea (novas infecções por dia).
func incidence_rate(x: PackedFloat64Array) -> float:
	var pressure := infection_pressure(x)
	var total := 0.0
	for e in edge_kind.size():
		if edge_kind[e] == EdgeKind.CONTACT or edge_kind[e] == EdgeKind.IMPORT:
			total += _edge_flux(e, x, pressure, PackedFloat64Array())
	return total


## Soma dos subestágios por slot (espécie g, compartimento c → g·C + c).
func compartment_totals(x: PackedFloat64Array) -> PackedFloat64Array:
	var out := PackedFloat64Array()
	out.resize(slot_count())
	for ci in out.size():
		for j in stage_count[ci]:
			out[ci] += x[stage_offset[ci] + j]
	return out
