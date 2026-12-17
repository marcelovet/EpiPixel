class_name Summary
extends RefCounted
## Grandezas derivadas de uma trajetória (ver docs/EQUACOES.md).
## Chaves de `compute`:
##   r0_ngm, r0_analytic (NAN se a fórmula clássica não se aplica), rv,
##   peak_t, peak_value, final_size_obs, final_size_theory (NAN se não se aplica),
##   hit, critical_coverage, extinction_prob, endemic {id: valor}, endemic_source,
##   exponential (todos os k = 1), infected_initial.


static func compute(m: CompiledModel, rec: Recorder) -> Dictionary:
	var out := {}
	var vars := m.expression_vars()
	var n := float(vars.get("N", 0.0))
	var exponential := true
	for k in m.stage_count:
		exponential = exponential and k == 1
	out["exponential"] = exponential
	var r0 := R0Ngm.r0(m)
	out["r0_ngm"] = r0
	var r0_analytic := NAN
	if exponential and m.definition.analytic.has("r0"):
		r0_analytic = Expr.evaluate(m.definition.analytic["r0"], vars)
	out["r0_analytic"] = r0_analytic
	var x0 := m.initial_state()
	out["rv"] = R0Ngm.compute(m, x0)

	var prevalence := infectious_series(m, rec)
	var peak := 0
	for i in prevalence.size():
		if prevalence[i] > prevalence[peak]:
			peak = i
	out["peak_t"] = rec.t[peak] if not rec.t.is_empty() else 0.0
	out["peak_value"] = prevalence[peak] if not prevalence.is_empty() else 0.0

	var seeded := clampf(float(vars.get("I0", 0.0)), 0.0, n)
	out["infected_initial"] = seeded
	var last := rec.t.size() - 1
	out["final_size_obs"] = (rec.cumulative[last] + seeded) / n if last >= 0 and n > 0.0 else NAN
	var theory := NAN
	if bool(m.definition.analytic.get("final_size", false)) and float(vars.get("mu", 0.0)) == 0.0 and n > 0.0:
		var rest := m.definition.compartment_index(m.definition.initial["remainder"])
		theory = FinalSize.solve(r0, m.compartment_totals(x0)[rest] / n)
	out["final_size_theory"] = theory

	var hit := 0.0
	if is_inf(r0):
		hit = 1.0
	elif r0 > 1.0:
		hit = 1.0 - 1.0 / r0
	out["hit"] = hit
	var efficacy := float(vars.get("epsilon", 1.0))
	out["critical_coverage"] = hit / efficacy if efficacy > 0.0 else INF
	var extinction := 1.0
	if is_inf(r0):
		extinction = 0.0
	elif r0 > 1.0:
		extinction = pow(1.0 / r0, seeded)
	out["extinction_prob"] = extinction

	var endemic := {}
	var source := ""
	var formulas: Variant = m.definition.analytic.get("endemic")
	if typeof(formulas) == TYPE_DICTIONARY and r0 > 1.0 and not is_inf(r0):
		if exponential and not (formulas as Dictionary).is_empty():
			var evars := vars.duplicate()
			evars["R0"] = r0_analytic
			for cid in formulas:
				endemic[cid] = Expr.evaluate(str(formulas[cid]), evars)
			source = "analytic"
		else:
			var start := rec.states[last] if last >= 0 else x0
			var totals := m.compartment_totals(Equilibrium.find(m, start))
			for ci in m.definition.compartments.size():
				endemic[m.definition.compartments[ci].id] = totals[ci]
			source = "numeric"
		var infectious := 0.0
		for ci in m.definition.compartments.size():
			var c := m.definition.compartments[ci]
			if c.is_infectious():
				infectious += float(endemic.get(c.id, 0.0))
		if infectious <= 1e-6 * n:
			endemic = {}
			source = ""
	out["endemic"] = endemic
	out["endemic_source"] = source
	return out


## Prevalência de infecciosos (soma dos compartimentos com κ > 0).
static func infectious_series(m: CompiledModel, rec: Recorder) -> PackedFloat64Array:
	var out := PackedFloat64Array()
	out.resize(rec.t.size())
	for ci in m.definition.compartments.size():
		if m.definition.compartments[ci].is_infectious():
			for i in out.size():
				out[i] += rec.totals[ci][i]
	return out


## Preenche `rec.rt` com Rₜ = ρ(K(x(t))) em cada ponto registrado.
static func fill_rt(m: CompiledModel, rec: Recorder) -> void:
	rec.rt.resize(rec.states.size())
	for i in rec.states.size():
		rec.rt[i] = R0Ngm.compute(m, rec.states[i])
