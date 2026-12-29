class_name Summary
extends RefCounted
## Grandezas derivadas de uma trajetória (ver docs/EQUACOES.md).
## Chaves de `compute`:
##   r0_ngm, r0_analytic (NAN se a fórmula clássica não se aplica), rv,
##   peak_t, peak_value, final_size_obs, final_size_theory (NAN se não se aplica),
##   hit, critical_coverage, extinction_prob, endemic {id: valor}, endemic_source,
##   exponential (todos os k = 1), infected_initial, r0_species (R₀ dentro de cada espécie),
##   offspring_m (estágios Erlang do único compartimento infeccioso; 0 se não houver um só).
##   fatality e deaths (por espécie; vazios se ninguém morre da doença): probabilidade de um
##   infectado morrer dela e mortos no fim.
## endemic_source: "analytic", "numeric", "failed" (o cálculo numérico não convergiu) ou "".
## index_cases_expected: casos secundários esperados por caso inicial (ver IndexCases).
## extinction_prob = q^I₀, com q da teoria de ramificação para período infeccioso
## Erlang(m) e média R_v, que conta os imunes em t = 0 (m = 1 dá q = 1/R_v).
## Com mortos e k > 1, a duração não é Erlang (quem morre sai antes): extinction_prob é NAN.
## Com várias espécies, as fórmulas de uma espécie (R₀ analítico, tamanho final,
## limiar de rebanho, cobertura crítica, extinção precoce) valem NAN; endemic soma as espécies.


static func compute(m: CompiledModel, rec: Recorder) -> Dictionary:
	var out := {}
	var vars := m.expression_vars()
	var n := float(vars.get("N", 0.0))
	var single := m.species == 1
	var exponential := true
	for k in m.stage_count:
		exponential = exponential and k == 1
	out["exponential"] = exponential
	var r0 := R0Ngm.r0(m)
	out["r0_ngm"] = r0
	var r0_species := PackedFloat64Array()
	for g in m.species:
		r0_species.append(R0Ngm.r0_within(m, g))
	out["r0_species"] = r0_species
	var r0_analytic := NAN
	if single and exponential and m.definition.analytic.has("r0"):
		r0_analytic = Expr.evaluate(m.definition.analytic["r0"], vars)
	out["r0_analytic"] = r0_analytic
	var x0 := m.initial_state()
	out["rv"] = R0Ngm.compute(m, x0)
	out["index_cases_expected"] = IndexCases.expected(m, rec)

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
	out["fatality"] = fatality(m)
	var theory := NAN
	if single and bool(m.definition.analytic.get("final_size", false)) and float(vars.get("mu", 0.0)) == 0.0 and n > 0.0:
		var rest := m.definition.compartment_index(m.definition.initial["remainder"])
		# Por densidade, quem morre só deixa de contar: vale a forma clássica.
		var shrinking: float = 0.0 if m.density or out["fatality"].is_empty() else out["fatality"][0]
		theory = FinalSize.solve(r0, m.compartment_totals(x0)[rest] / n, shrinking)
	out["final_size_theory"] = theory

	var hit := 0.0
	if is_inf(r0):
		hit = 1.0
	elif r0 > 1.0:
		hit = 1.0 - 1.0 / r0
	var efficacy := float(vars.get("epsilon", 1.0))
	var stages := offspring_stages(m)
	out["offspring_m"] = stages
	var extinction := 1.0
	if is_inf(r0):
		extinction = 0.0
	elif float(out["rv"]) > 1.0:
		extinction = pow(Offspring.extinction(out["rv"], 0.0, maxi(1, stages)), seeded)
	out["hit"] = hit if single else NAN
	out["critical_coverage"] = (hit / efficacy if efficacy > 0.0 else INF) if single else NAN
	out["extinction_prob"] = extinction if single and (exponential or out["fatality"].is_empty()) else NAN
	var deaths := PackedFloat64Array()
	for g in out["fatality"].size():
		deaths.append(0.0)
		for c in m.definition.compartments.size():
			if not m.definition.compartments[c].alive:
				deaths[g] += rec.totals[m.slot(g, c)][-1]
	out["deaths"] = deaths

	var endemic := {}
	var source := ""
	var formulas: Variant = m.definition.analytic.get("endemic")
	if typeof(formulas) == TYPE_DICTIONARY and r0 > 1.0 and not is_inf(r0):
		if single and exponential and not (formulas as Dictionary).is_empty():
			var evars := vars.duplicate()
			evars["R0"] = r0_analytic
			for cid in formulas:
				endemic[cid] = Expr.evaluate(str(formulas[cid]), evars)
			source = "analytic"
			# Sem reposição de suscetíveis (μ = 0), as fórmulas dão I* = 0: não há endemia.
			var infectious := 0.0
			for c in m.definition.compartments:
				if c.is_infectious():
					infectious += float(endemic.get(c.id, 0.0))
			if infectious <= 0.0:
				endemic = {}
				source = ""
		else:
			var equilibrium := Equilibrium.find(m)
			if equilibrium["status"] == Equilibrium.Status.FOUND:
				var totals := m.compartment_totals(equilibrium["x"])
				for s in totals.size():
					var cid := m.definition.compartments[s % m.definition.compartments.size()].id
					endemic[cid] = float(endemic.get(cid, 0.0)) + totals[s]
				source = "numeric"
			elif equilibrium["status"] == Equilibrium.Status.FAILED:
				source = "failed"
	out["endemic"] = endemic
	out["endemic_source"] = source
	return out


## Letalidade de cada espécie: Σᵢ (taxa de i para os mortos)·(V⁻¹)ᵢⱼ, com j = onde entra o
## recém-infectado (V⁻¹ᵢⱼ é o tempo esperado em i de quem começa em j). Vazia se não há mortos.
static func fatality(m: CompiledModel) -> PackedFloat64Array:
	var out := PackedFloat64Array()
	if not m.definition.lethal():
		return out
	var cache := R0Ngm._prepare(m)
	var v_inv: Array[PackedFloat64Array] = cache["v_inv"]
	var position: Dictionary = cache["position"]
	var entry := m.definition.transitions[CompiledModel.exposure_transition(m.definition)].to_id
	for g in m.species:
		var start: int = position[m.stage_offset[m.slot(g, m.definition.compartment_index(entry))]]
		var p := 0.0
		for e in m.edge_kind.size():
			if m.edge_dst[e] >= 0 and m.alive_mask[m.edge_dst[e]] == 0.0 and position.has(m.edge_src[e]) and not v_inv.is_empty():
				p += m.edge_rate[e] * v_inv[position[m.edge_src[e]]][start]
		out.append(p)
	return out


## Estágios Erlang do compartimento infeccioso, se houver exatamente um (espécie 0);
## 0 caso contrário.
static func offspring_stages(m: CompiledModel) -> int:
	var found := -1
	for ci in m.definition.compartments.size():
		if m.definition.compartments[ci].is_infectious():
			if found >= 0:
				return 0
			found = ci
	return m.stage_count[found] if found >= 0 else 0


## Prevalência de infecciosos (soma dos compartimentos com κ > 0) da espécie `g`; −1 = todas.
static func infectious_series(m: CompiledModel, rec: Recorder, g: int = -1) -> PackedFloat64Array:
	var out := PackedFloat64Array()
	out.resize(rec.t.size())
	var n_comp := m.definition.compartments.size()
	for s in rec.totals.size():
		if m.definition.compartments[s % n_comp].is_infectious() and (g < 0 or s / n_comp == g):
			for i in out.size():
				out[i] += rec.totals[s][i]
	return out


## Quantos da espécie g já se infectaram no fim: todos menos suscetíveis e vacinados. Só vale
## onde ninguém volta a ser suscetível.
static func ever_infected(m: CompiledModel, rec: Recorder, g: int) -> float:
	var def := m.definition
	var n_comp := def.compartments.size()
	var never := [def.compartment_index(def.initial["remainder"])]
	var vaccine := CompiledModel.vaccine_transition(def)
	if vaccine >= 0:
		never.append(def.compartment_index(def.transitions[vaccine].to_id))
	var out := 0.0
	for c in n_comp:
		if not never.has(c):
			out += rec.totals[g * n_comp + c][-1]
	return out


## Preenche `rec.rt` com Rₜ = ρ(K(x(t))) em cada ponto registrado.
static func fill_rt(m: CompiledModel, rec: Recorder) -> void:
	rec.rt.resize(rec.states.size())
	for i in rec.states.size():
		rec.rt[i] = R0Ngm.compute(m, rec.states[i])
