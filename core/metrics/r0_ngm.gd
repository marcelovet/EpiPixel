class_name R0Ngm
extends RefCounted
## Número reprodutivo pela matriz de próxima geração (van den Driessche &
## Watmough, 2002; Diekmann, Heesterbeek & Britton, 2013).
##
## Estados infectados: subestágios de compartimentos com "infected": true.
##   F[i][j] = ∂(novas infecções em i)/∂x_j = Σ_c r_c · x_origem(c) · w_j / N   (frequência; sem /N em densidade)
##   V[i][j] = ∂(saída líquida de i)/∂x_j  (saídas na diagonal; −r em V[destino][origem])
##   K = F·V⁻¹;  R = ρ(K)
## Avaliado no equilíbrio livre de doença totalmente suscetível → R₀;
## avaliado nos suscetíveis do estado x(t) → Rₜ.


## R₀: população inteira (N) no compartimento suscetível de referência ("remainder").
static func r0(m: CompiledModel) -> float:
	var x := PackedFloat64Array()
	x.resize(m.size)
	var rest := m.definition.compartment_index(m.definition.initial["remainder"])
	x[m.stage_offset[rest]] = float(m.expression_vars().get("N", 0.0))
	return compute(m, x)


## R avaliado no estado `x` (usa os suscetíveis de x). INF se V for singular.
static func compute(m: CompiledModel, x: PackedFloat64Array) -> float:
	var cache := _prepare(m)
	var infected: PackedInt32Array = cache["infected"]
	var position: Dictionary = cache["position"]
	var v_inv: Array[PackedFloat64Array] = cache["v_inv"]
	var n := infected.size()
	if n == 0:
		return 0.0
	if v_inv.is_empty():
		return INF
	var denom := 1.0
	if not m.density:
		denom = m.alive_total(x)
		if denom <= 0.0:
			return 0.0
	var f := Linalg.zeros(n)
	for e in m.edge_kind.size():
		if m.edge_kind[e] != CompiledModel.EdgeKind.CONTACT or not position.has(m.edge_dst[e]):
			continue
		var base := m.edge_rate[e] * x[m.edge_src[e]] / denom
		for s in infected:
			if m.infectious_weight[s] > 0.0:
				f[position[m.edge_dst[e]]][position[s]] += base * m.infectious_weight[s]
	return Linalg.spectral_radius_nonneg(Linalg.matmul(f, v_inv))


## Estados infectados e V⁻¹ (constante para um conjunto de parâmetros), em cache no modelo.
static func _prepare(m: CompiledModel) -> Dictionary:
	if not m.ngm_cache.is_empty():
		return m.ngm_cache
	var infected := PackedInt32Array()
	var position := {}
	for s in m.accumulator_index:
		if m.definition.compartments[m.state_compartment[s]].infected:
			position[s] = infected.size()
			infected.append(s)
	var v := Linalg.zeros(infected.size())
	for e in m.edge_kind.size():
		var src := m.edge_src[e]
		if m.edge_kind[e] != CompiledModel.EdgeKind.LINEAR or not position.has(src):
			continue
		v[position[src]][position[src]] += m.edge_rate[e]
		if position.has(m.edge_dst[e]):
			v[position[m.edge_dst[e]]][position[src]] -= m.edge_rate[e]
	m.ngm_cache = {"infected": infected, "position": position, "v_inv": Linalg.inverse(v)}
	return m.ngm_cache
