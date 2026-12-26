class_name AbmMetrics
extends RefCounted
## Grandezas derivadas de uma rodada do ABM (docs/EQUACOES.md, seção "ABM").

## Largura da coorte do Rₜ de coorte (dias).
const COHORT_DAYS := 1.0


## Casos secundários de cada infecção (linha de `sim.case_*`). Por infecção, e não por
## indivíduo: quem se reinfecta teria, em cada vez, a soma das transmissões de todas.
static func secondary_cases(sim: AbmSim) -> PackedInt32Array:
	var out := PackedInt32Array()
	out.resize(sim.case_source.size())
	for source in sim.case_source:
		if source >= 0:
			out[source] += 1
	return out


## R₀ emergente: média de casos secundários causados pelos casos iniciais (as primeiras linhas).
static func emergent_r0(sim: AbmSim) -> float:
	if sim.index_ids.is_empty():
		return NAN
	var secondary := secondary_cases(sim)
	var sum := 0
	for r in sim.index_ids.size():
		sum += secondary[r]
	return float(sum) / sim.index_ids.size()


## Rₜ de coorte (Fraser, 2007): média de casos secundários das infecções de cada
## dia (os casos iniciais contam no dia 0), na grade do recorder; NAN sem coorte.
## Censurado à direita: os infectados perto do fim ainda não transmitiram tudo.
static func cohort_rt(sim: AbmSim) -> PackedFloat64Array:
	var secondary := secondary_cases(sim)
	var sums := {}
	var sizes := {}
	for r in secondary.size():
		var day := int(floor(sim.case_t[r] / COHORT_DAYS))
		sums[day] = int(sums.get(day, 0)) + secondary[r]
		sizes[day] = int(sizes.get(day, 0)) + 1
	var out := PackedFloat64Array()
	for t in sim.recorder.t:
		var day := int(floor(t / COHORT_DAYS))
		out.append(float(sums[day]) / sizes[day] if sizes.has(day) else NAN)
	return out


## Extinção precoce: a infecção sumiu antes de o total de casos (iniciais +
## novos) atingir `fraction`·N.
static func early_extinct(sim: AbmSim, fraction: float = 0.05) -> bool:
	if sim.rules.has_infection(sim.counts):
		return false
	return sim.index_ids.size() + sim.ev_t.size() < fraction * sim.n


## Prevalência de infecciosos (compartimentos com κ > 0), como em Summary.infectious_series.
static func infectious_series(rules: AbmRules, rec: Recorder) -> PackedFloat64Array:
	var out := PackedFloat64Array()
	out.resize(rec.t.size())
	for s in rules.slots:
		if rules.infectivity[s] > 0.0:
			for i in out.size():
				out[i] += rec.totals[s][i]
	return out


## Pico de uma série: Vector2(tempo, valor) do primeiro máximo.
static func peak(series: PackedFloat64Array, t: PackedFloat64Array) -> Vector2:
	var best := 0
	for i in series.size():
		if series[i] > series[best]:
			best = i
	if series.is_empty():
		return Vector2(0.0, 0.0)
	return Vector2(t[best], series[best])


## Infecções por tipo de lugar (índice = WorldMap.Kind; o último é "fora dos lugares").
## Vazio sem mapa. Onde duas zonas se sobrepõem, vale a primeira do arquivo.
static func infections_by_place(sim: AbmSim) -> PackedFloat64Array:
	var out := PackedFloat64Array()
	var map := sim.config.map
	if map == null:
		return out
	var outside := WorldMap.KIND_IDS.size()
	out.resize(outside + 1)
	for e in sim.ev_t.size():
		var z := map.zone_at(sim.ev_x[e], sim.ev_y[e])
		out[map.kind[z] if z >= 0 else outside] += 1.0
	return out
