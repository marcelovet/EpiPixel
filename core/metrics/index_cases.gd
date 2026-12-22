class_name IndexCases
extends RefCounted
## Casos secundários esperados dos casos iniciais, segundo a EDO (EQUACOES.md §4.7).
## É a referência certa para o R₀ emergente do ABM: enquanto os casos iniciais ainda
## transmitem, a epidemia já esgota suscetíveis em toda a população, então o valor fica
## abaixo de R₀ mesmo sem nenhum efeito espacial.


## Média por caso inicial até o fim de `rec`; NAN sem casos iniciais ou se `rec` não
## tiver os estados. y(t) = distribuição de um caso inicial pelos estados infectados,
## y' = −V·y (regra do trapézio); casos = ∫ Σ_j c_h(j)(t)·w_j·y_j dt, com c_h(t) = soma
## das taxas de infecção por unidade de infectividade da espécie h, nos suscetíveis de t.
static func expected(m: CompiledModel, rec: Recorder) -> float:
	var cache := R0Ngm._prepare(m)
	var infected: PackedInt32Array = cache["infected"]
	var v: Array[PackedFloat64Array] = cache["v"]
	var n := infected.size()
	var x0 := m.initial_state()
	var y := PackedFloat64Array()
	var total := 0.0
	for s in infected:
		y.append(x0[s])
		total += x0[s]
	if total <= 0.0 or rec.states.size() != rec.t.size() or rec.t.is_empty():
		return NAN
	for i in n:
		y[i] /= total
	var out := 0.0
	var rate := _transmission_rate(m, rec.states[0], infected, y)
	var step := -1.0
	var propagator: Array[PackedFloat64Array] = []
	for k in range(1, rec.t.size()):
		var dt := rec.t[k] - rec.t[k - 1]
		if absf(dt - step) > 1e-9:
			step = dt
			propagator = _propagator(v, dt)
		var next := PackedFloat64Array()
		next.resize(n)
		for i in n:
			for j in n:
				next[i] += propagator[i][j] * y[j]
		y = next
		var next_rate := _transmission_rate(m, rec.states[k], infected, y)
		out += 0.5 * dt * (rate + next_rate)
		rate = next_rate
	return out


## (I + V·dt/2)⁻¹·(I − V·dt/2)
static func _propagator(v: Array[PackedFloat64Array], dt: float) -> Array[PackedFloat64Array]:
	var n := v.size()
	var left := Linalg.zeros(n)
	var right := Linalg.zeros(n)
	for i in n:
		for j in n:
			var identity := 1.0 if i == j else 0.0
			left[i][j] = identity + 0.5 * dt * v[i][j]
			right[i][j] = identity - 0.5 * dt * v[i][j]
	return Linalg.matmul(Linalg.inverse(left), right)


static func _transmission_rate(m: CompiledModel, x: PackedFloat64Array, infected: PackedInt32Array,
		y: PackedFloat64Array) -> float:
	var alive := m.species_alive(x)
	var per_source := PackedFloat64Array()
	per_source.resize(m.species)
	for e in m.edge_kind.size():
		if m.edge_kind[e] == CompiledModel.EdgeKind.CONTACT:
			var h := m.edge_group[e]
			var denom := 1.0 if m.density else alive[h]
			if denom > 0.0:
				per_source[h] += m.edge_rate[e] * x[m.edge_src[e]] / denom
	var out := 0.0
	for i in infected.size():
		out += per_source[m.state_group[infected[i]]] * m.infectious_weight[infected[i]] * y[i]
	return out
