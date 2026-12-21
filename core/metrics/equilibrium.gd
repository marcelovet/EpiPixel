class_name Equilibrium
extends RefCounted
## Equilíbrio numérico do sistema de EDOs: integra até perto do regime
## estacionário e refina por Newton (Jacobiana por diferenças centrais).
## Em modelos conservativos (nascimentos = mortes), uma equação por espécie é trocada
## pela restrição Σ x_vivos(g) = N_g, pois a Jacobiana do sistema é singular.
## Converge para o equilíbrio atraído a partir de `x0`, não necessariamente o endêmico.

const RELAX_DAYS := 3000.0
const MAX_NEWTON := 50


static func find(m: CompiledModel, x0: PackedFloat64Array, tol: float = 1e-10) -> PackedFloat64Array:
	var max_rate := 0.0
	for r in m.edge_rate:
		max_rate = maxf(max_rate, r)
	var dt := minf(0.5, 0.5 / maxf(max_rate, 1e-9))
	var x := x0.duplicate()
	var steps := int(RELAX_DAYS / dt)
	for s in steps:
		x = OdeRK4.step(m, x, dt)
		for i in x.size():
			x[i] = maxf(0.0, x[i])
	var relaxed := x.duplicate()
	var n := m.accumulator_index
	var target := m.species_alive(x)
	var conservative := _is_conservative(m, x)
	var rest := m.definition.compartment_index(m.definition.initial["remainder"])
	var rows := PackedInt32Array()
	for sp in m.species:
		rows.append(m.stage_offset[m.slot(sp, rest)] if conservative else -1)
	var scale := maxf(1.0, m.alive_total(x))
	for it in MAX_NEWTON:
		var g := _residual(m, x, rows, target)
		var norm := 0.0
		for v in g:
			norm = maxf(norm, absf(v))
		if norm < tol * scale:
			return x if _non_negative(x, n) else relaxed
		var jac := Linalg.zeros(n)
		for j in n:
			var h := 1e-6 * maxf(1.0, absf(x[j]))
			var xp := x.duplicate()
			var xm := x.duplicate()
			xp[j] += h
			xm[j] -= h
			var gp := _residual(m, xp, rows, target)
			var gm := _residual(m, xm, rows, target)
			for i in n:
				jac[i][j] = (gp[i] - gm[i]) / (2.0 * h)
		var inv := Linalg.inverse(jac)
		if inv.is_empty():
			return relaxed
		for i in n:
			var delta := 0.0
			for j in n:
				delta += inv[i][j] * g[j]
			x[i] -= delta
	return relaxed


## rows[g] ≥ 0: linha trocada pela restrição de população da espécie g.
static func _residual(m: CompiledModel, x: PackedFloat64Array, rows: PackedInt32Array, target: PackedFloat64Array) -> PackedFloat64Array:
	var d := m.derivatives(x)
	d.resize(m.accumulator_index)
	var alive := m.species_alive(x)
	for g in rows.size():
		if rows[g] >= 0:
			d[rows[g]] = alive[g] - target[g]
	return d


## Verdadeiro se a população de cada espécie é constante (nascimentos = mortes).
static func _is_conservative(m: CompiledModel, x: PackedFloat64Array) -> bool:
	var d := m.derivatives(x)
	var s := PackedFloat64Array()
	s.resize(m.species)
	for i in m.accumulator_index:
		s[m.state_group[i]] += m.alive_mask[i] * d[i]
	for g in m.species:
		if absf(s[g]) >= 1e-9 * maxf(1.0, m.alive_total(x)):
			return false
	return true


static func _non_negative(x: PackedFloat64Array, n: int) -> bool:
	for i in n:
		if x[i] < -1e-9:
			return false
	return true
