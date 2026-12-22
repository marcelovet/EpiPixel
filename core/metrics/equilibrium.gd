class_name Equilibrium
extends RefCounted
## Equilíbrio endêmico numérico (EQUACOES.md §4.4). Com a pressão de infecção p_h de
## cada espécie fixa, o sistema é linear no estado e tem um só regime estacionário
## x(p); o equilíbrio endêmico é o maior ponto fixo de p = pressão(x(p)).
## Parte-se de cima (todos infecciosos), com algumas iterações diretas e depois Newton
## em p (uma variável por espécie). O resultado não depende da trajetória nem de t_max,
## e só é devolvido se o resíduo das EDOs for desprezível.
## Hipótese sobre o modelo: a prevalência estacionária cresce com p, e a razão
## prevalência/p decresce. Então o ponto fixo com infecção é único. Vale para todos os
## modelos atuais; um modelo com bifurcação para trás (ex.: reinfecção mais fácil que a
## primeira infecção) teria vários equilíbrios, e este seria só o maior deles.

enum Status {
	FOUND,  ## "x" é um equilíbrio com infecção
	NONE,  ## só existe o equilíbrio sem doença
	FAILED,  ## não convergiu: não exibir número algum
}

const DIRECT_STEPS := 10
const MAX_NEWTON := 100
## Tolerâncias relativas: mudança de p; pressão considerada nula; resíduo |dx/dt|/N.
const TOLERANCE := 1e-13
const EXTINCT := 1e-12
const MAX_RESIDUAL := 1e-10


## {"status": Status, "x": estado completo (vazio se não for FOUND)}.
static func find(m: CompiledModel) -> Dictionary:
	if not _is_conservative(m):
		return _outcome(Status.FAILED)
	var p := PackedFloat64Array()
	p.resize(m.species)
	for i in m.accumulator_index:
		var g := m.state_group[i]
		p[g] = maxf(p[g], m.infectious_weight[i] * (m.group_vars(g)["N"] if m.density else 1.0))
	var top := _max(p)
	for it in DIRECT_STEPS + MAX_NEWTON:
		if _max(p) <= EXTINCT * top:
			return _outcome(Status.NONE)
		var x := _steady_state(m, p)
		if x.is_empty():
			return _outcome(Status.FAILED)
		var next := m.infection_pressure(x)
		var change := 0.0
		for g in m.species:
			change = maxf(change, absf(next[g] - p[g]))
		if change <= TOLERANCE * _max(p):
			return _outcome(Status.FOUND, x) if _residual(m, x) <= MAX_RESIDUAL * maxf(1.0, m.total_n()) \
				else _outcome(Status.FAILED)
		if it >= DIRECT_STEPS:
			next = _newton_step(m, p, next)
		p = next
	return _outcome(Status.FAILED)


static func _outcome(status: Status, x: PackedFloat64Array = PackedFloat64Array()) -> Dictionary:
	return {"status": status, "x": x}


## Regime estacionário com a pressão p fixa: A(p)·x = b, em que uma linha por espécie
## (a do compartimento de referência) é trocada por Σ x_vivos(g) = N_g, pois o sistema
## conserva N_g. Vazio se for singular.
static func _steady_state(m: CompiledModel, p: PackedFloat64Array) -> PackedFloat64Array:
	var n := m.accumulator_index
	var a := Linalg.zeros(n)
	for e in m.edge_kind.size():
		var src := m.edge_src[e]
		var dst := m.edge_dst[e]
		var rate := m.edge_rate[e]
		if m.edge_kind[e] == CompiledModel.EdgeKind.BIRTH:
			for j in n:
				if m.state_group[j] == m.edge_group[e]:
					a[dst][j] += rate * m.alive_mask[j]
			continue
		if m.edge_kind[e] == CompiledModel.EdgeKind.CONTACT:
			rate *= p[m.edge_group[e]]
		a[src][src] -= rate
		if dst >= 0:
			a[dst][src] += rate
	var rest := m.definition.compartment_index(m.definition.initial["remainder"])
	for g in m.species:
		var row := m.stage_offset[m.slot(g, rest)]
		for j in n:
			a[row][j] = m.alive_mask[j] if m.state_group[j] == g else 0.0
	var inv := Linalg.inverse(a)
	var x := PackedFloat64Array()
	if inv.is_empty():
		return x
	x.resize(m.size)
	for g in m.species:
		var row := m.stage_offset[m.slot(g, rest)]
		var n_g := float(m.group_vars(g)["N"])
		for i in n:
			x[i] += inv[i][row] * n_g
	for i in n:
		x[i] = maxf(0.0, x[i])
	return x


## Passo de Newton para F(p) − p = 0, com F(p) = `value` e Jacobiana por diferenças.
## Volta à iteração direta se o passo sair do domínio.
static func _newton_step(m: CompiledModel, p: PackedFloat64Array, value: PackedFloat64Array) -> PackedFloat64Array:
	var g_count := m.species
	var jac := Linalg.zeros(g_count)
	for h in g_count:
		var shifted := p.duplicate()
		var step := 1e-6 * maxf(p[h], 1e-6 * _max(p))
		shifted[h] += step
		var x := _steady_state(m, shifted)
		if x.is_empty():
			return value
		var moved := m.infection_pressure(x)
		for g in g_count:
			jac[g][h] = (moved[g] - value[g]) / step - (1.0 if g == h else 0.0)
	var inv := Linalg.inverse(jac)
	if inv.is_empty():
		return value
	var out := p.duplicate()
	for g in g_count:
		for h in g_count:
			out[g] -= inv[g][h] * (value[h] - p[h])
		if out[g] < 0.0 or (out[g] == 0.0 and value[g] > 0.0):
			return value
	return out


static func _residual(m: CompiledModel, x: PackedFloat64Array) -> float:
	var d := m.derivatives(x)
	var worst := 0.0
	for i in m.accumulator_index:
		worst = maxf(worst, absf(d[i]))
	return worst


## Verdadeiro se a população de cada espécie é constante (nascimentos = mortes) em
## qualquer estado: cada estado vivo ganha por nascimento o que perde por morte.
static func _is_conservative(m: CompiledModel) -> bool:
	var balance := PackedFloat64Array()
	balance.resize(m.accumulator_index)
	for e in m.edge_kind.size():
		if m.edge_kind[e] == CompiledModel.EdgeKind.BIRTH:
			for j in m.accumulator_index:
				if m.state_group[j] == m.edge_group[e]:
					balance[j] += m.edge_rate[e] * m.alive_mask[j]
		elif m.edge_dst[e] < 0 or m.alive_mask[m.edge_dst[e]] == 0.0:
			balance[m.edge_src[e]] -= m.edge_rate[e] * m.alive_mask[m.edge_src[e]]
	for v in balance:
		if absf(v) > 1e-12:
			return false
	return true


static func _max(values: PackedFloat64Array) -> float:
	var out := 0.0
	for v in values:
		out = maxf(out, v)
	return out
