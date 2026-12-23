class_name R0Ngm
extends RefCounted
## Número reprodutivo pela matriz de próxima geração (van den Driessche &
## Watmough, 2002; Diekmann, Heesterbeek & Britton, 2013).
##
## Estados infectados: subestágios de compartimentos com "infected": true.
##   F[i][j] = ∂(novas infecções em i)/∂x_j = Σ_c r_c · x_origem(c) · w_j / N_h   (frequência; sem /N_h em densidade)
##   (j da espécie-fonte h da aresta c; com uma espécie, N_h = N)
##   V[i][j] = ∂(saída líquida de i)/∂x_j  (saídas na diagonal; −r em V[destino][origem])
##   K = F·V⁻¹;  R = ρ(K)
## Avaliado no equilíbrio livre de doença totalmente suscetível → R₀;
## avaliado nos suscetíveis do estado x(t) → Rₜ.


## R₀: cada espécie inteira (N_g) no seu compartimento suscetível de referência ("remainder").
static func r0(m: CompiledModel) -> float:
	return compute(m, disease_free(m))


## R₀ de uma espécie sozinha: raio espectral do bloco g de K (V não acopla espécies).
## 0 para um hospedeiro terminal; > 1 para um reservatório capaz de manter a doença.
static func r0_within(m: CompiledModel, g: int) -> float:
	var k := next_generation(m, disease_free(m))
	if k.is_empty():
		return INF if not _prepare(m)["infected"].is_empty() else 0.0
	var infected: PackedInt32Array = _prepare(m)["infected"]
	var rows := PackedInt32Array()
	for i in infected.size():
		if m.state_group[infected[i]] == g:
			rows.append(i)
	var sub := Linalg.zeros(rows.size())
	for a in rows.size():
		for b in rows.size():
			sub[a][b] = k[rows[a]][rows[b]]
	return Linalg.spectral_radius_nonneg(sub) if rows.size() > 0 else 0.0


## Estado livre de doença com N_g no "remainder" de cada espécie.
static func disease_free(m: CompiledModel) -> PackedFloat64Array:
	var x := PackedFloat64Array()
	x.resize(m.size)
	var rest := m.definition.compartment_index(m.definition.initial["remainder"])
	for g in m.species:
		x[m.stage_offset[m.slot(g, rest)]] = float(m.group_vars(g).get("N", 0.0))
	m.spread_layers(x)
	return x


## R avaliado no estado `x` (usa os suscetíveis de x). INF se V for singular.
static func compute(m: CompiledModel, x: PackedFloat64Array) -> float:
	if _prepare(m)["infected"].is_empty():
		return 0.0
	var k := next_generation(m, x)
	if k.is_empty():
		return INF
	return Linalg.spectral_radius_nonneg(k)


## K = F·V⁻¹ no estado x (linhas/colunas na ordem dos estados infectados);
## vazio se V for singular.
static func next_generation(m: CompiledModel, x: PackedFloat64Array) -> Array[PackedFloat64Array]:
	var cache := _prepare(m)
	var infected: PackedInt32Array = cache["infected"]
	var position: Dictionary = cache["position"]
	var v_inv: Array[PackedFloat64Array] = cache["v_inv"]
	var n := infected.size()
	if v_inv.is_empty():
		return []
	var denom := PackedFloat64Array()
	denom.resize(m.species)
	denom.fill(1.0)
	if not m.density:
		denom = m.species_alive(x)
	var f := Linalg.zeros(n)
	for e in m.edge_kind.size():
		if m.edge_kind[e] != CompiledModel.EdgeKind.CONTACT or not position.has(m.edge_dst[e]):
			continue
		var pool := m.edge_group[e]
		var h := m.pool_group[pool]
		if denom[h] <= 0.0:
			continue
		var base := m.edge_rate[e] * x[m.edge_src[e]] / denom[h] * m._scale(e)
		for s in infected:
			if m.infectious_weight[s] > 0.0 and m.in_pool(s, pool):
				f[position[m.edge_dst[e]]][position[s]] += base * m.infectious_weight[s]
	return Linalg.matmul(f, v_inv)


## Estados infectados, V e V⁻¹ (constantes para um conjunto de parâmetros), em cache no modelo.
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
	m.ngm_cache = {"infected": infected, "position": position, "v": v, "v_inv": Linalg.inverse(v)}
	return m.ngm_cache
