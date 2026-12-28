class_name MeanFieldReference
extends RefCounted
## Modelo estocástico sem espaço, com os mesmos fluxos da EDO e contagens inteiras,
## simulado evento a evento (Gillespie, 1977; EQUACOES.md §6.6): exato, sem passo de
## tempo. É o que um ABM correto em mistura homogênea deve reproduzir: mostra quanto da
## diferença ABM × EDO vem só do acaso e de N finito. Morte repõe um indivíduo no
## compartimento de nascimento da mesma espécie, como no ABM. Não inclui superespalhadores.

## Fluxos possíveis num trecho da linha do tempo em que as medidas não mudam.
class Segment:
	var start: float = 0.0
	var weight := PackedFloat64Array()
	## Por evento: origem, destino (−1: sai da população), taxa, grupo-fonte do contato
	## (−1: sem contato), espécie que se infecta e, nos fluxos fixos (doses)
	## repartidos entre as camadas, a origem da primeira camada (−1: não é fluxo fixo).
	var src := PackedInt32Array()
	var dst := PackedInt32Array()
	var rate := PackedFloat64Array()
	var source := PackedInt32Array()
	var pool := PackedInt32Array()
	var target := PackedInt32Array()
	## Grupos-fonte de cada estado e número de grupos.
	var pools: Array[PackedInt32Array] = []
	var pool_count: int = 1
	var pool_species := PackedInt32Array()
	var imports: bool = false


## Intervalo e número de pontos da curva registrada (a mesma grade do ABM).
var dt: float
var steps: int
var _species: int
var _group := PackedInt32Array()
var _infected := PackedByteArray()
## Conta na curva de infecciosos (também os isolados com eficácia 1, de peso zero).
var _infectious := PackedByteArray()
var _alive := PackedByteArray()
## Por frequência e com mortos, cada contato pesa mais conforme restam menos vivos.
var _thins: bool = false
var _initial := PackedInt32Array()
## Modelo do primeiro trecho: dá as camadas (uso de máscara) sorteadas em cada rodada.
var _model: CompiledModel
var _segments: Array[Segment] = []
## Ações de medo: a taxa de contato é atualizada na grade, com a prevalência da própria rodada.
var _fears: Array[Intervention] = []


## `timeline`: medidas (null = nenhuma).
func _init(rules: AbmRules, step: float, horizon: float, timeline: Timeline = null) -> void:
	var first := timeline.models[0] if timeline != null else rules.model
	_model = first
	dt = step
	steps = int(ceil(horizon / dt - 1e-9))
	_species = first.species
	for s in first.accumulator_index:
		_group.append(first.state_group[s])
		var c := first.definition.compartments[first.state_compartment[s]]
		_infected.append(1 if c.infected else 0)
		_infectious.append(1 if c.is_infectious() else 0)
		_alive.append(1 if c.alive else 0)
		_thins = _thins or not c.alive and not first.density
	_initial.resize(first.accumulator_index)
	var counts := rules.initial_counts()
	for slot in counts.size():
		_initial[first.stage_offset[slot]] = counts[slot]
	if timeline == null:
		_segments.append(_segment(first, rules, 0.0))
		return
	_fears = timeline.fears
	for k in timeline.models.size():
		_segments.append(_segment(timeline.models[k], rules, timeline.starts[k]))


static func _segment(m: CompiledModel, rules: AbmRules, start: float) -> Segment:
	var out := Segment.new()
	out.start = start
	out.weight = m.infectious_weight.slice(0, m.accumulator_index)
	out.pool_count = m.pool_group.size()
	out.pool_species = m.pool_group
	for s in m.accumulator_index:
		var member := PackedInt32Array()
		for p in out.pool_count:
			if m.in_pool(s, p):
				member.append(p)
		out.pools.append(member)
	for e in m.edge_kind.size():
		var kind := m.edge_kind[e]
		if kind == CompiledModel.EdgeKind.BIRTH or m.edge_rate[e] <= 0.0:
			continue
		var from := m.edge_src[e]
		var contact := kind == CompiledModel.EdgeKind.CONTACT
		var h := m.edge_group[e]
		out.src.append(from)
		out.dst.append(m.edge_dst[e] if m.edge_dst[e] >= 0 else m.layer_offset(rules.birth_slot(m.state_group[from]), m.state_layer[from]))
		# λ usa Σ w·X_h / N_h (frequência) ou Σ w·X_h (densidade).
		out.rate.append(m.edge_rate[e] / (maxf(1.0, rules.species_agents[m.pool_group[h]]) if contact and not m.density else 1.0))
		out.source.append(h if contact else -1)
		out.target.append(m.state_group[from])
		var fixed := kind == CompiledModel.EdgeKind.DOSE
		out.imports = out.imports or kind == CompiledModel.EdgeKind.IMPORT
		out.pool.append(m.stage_offset[m.slot(h, m.state_compartment[from])] if fixed else -1)
	return out


## `runs` rodadas: {"peaks": pico de infecciosos de cada uma na grade, "curve": soma das
## curvas de infecciosos (um ponto a cada dt)}.
func run_batch(seed: int, runs: int, cancel: AbmCancel = null) -> Dictionary:
	var rng := Rng.new(seed)
	var curve := PackedFloat64Array()
	curve.resize(steps + 1)
	var peaks := PackedFloat64Array()
	for r in runs:
		if cancel != null and cancel.cancelled:
			break
		peaks.append(_run(rng, curve, cancel))
	return {"peaks": peaks, "curve": curve}


## Contagens iniciais, com o uso de máscara de cada indivíduo sorteado como no ABM.
func _draw_initial(rng: Rng) -> PackedInt32Array:
	var counts := _initial.duplicate()
	for s in _model.slot_count():
		var g := s / _model.definition.compartments.size()
		var first := _model.stage_offset[s]
		if _model.layer_count(g) == 1:
			continue
		var share := _model.modifiers.layer_share[g]
		for i in _initial[first]:
			var u := rng.randf()
			var l := 0
			while l < share.size() - 1 and u >= share[l]:
				u -= share[l]
				l += 1
			counts[first] -= 1
			counts[_model.layer_offset(s, l)] += 1
	return counts


func _run(rng: Rng, curve: PackedFloat64Array, cancel: AbmCancel) -> float:
	var counts := _draw_initial(rng)
	var infected := 0
	for s in counts.size():
		infected += counts[s] * _infected[s]
	var peak := 0.0
	var time := 0.0
	var k := 0
	var scale := PackedFloat64Array()
	scale.resize(_species)
	scale.fill(1.0)
	var living := PackedInt32Array()
	living.resize(_species)
	for s in counts.size():
		living[_group[s]] += counts[s] * _alive[s]
	var everyone := living.duplicate()
	var history: Array[PackedFloat64Array] = []
	for f in _fears:
		history.append(PackedFloat64Array())
	for index in _segments.size():
		var part := _segments[index]
		var stop: float = _segments[index + 1].start if index + 1 < _segments.size() else INF
		var weight := part.weight
		var src := part.src
		var dst := part.dst
		var rates := part.rate
		var source := part.source
		var fixed := part.pool
		var target := part.target
		var pressure := PackedFloat64Array()
		pressure.resize(part.pool_count)
		var infectious := 0
		for s in counts.size():
			for p in part.pools[s]:
				pressure[p] += weight[s] * counts[s]
			infectious += counts[s] * _infectious[s]
		var events := rates.size()
		var cumulative := PackedFloat64Array()
		cumulative.resize(events)
		# Sem infectados e sem viajantes, nada acontece até a próxima mudança.
		while (infected > 0 or part.imports) and not (cancel != null and cancel.cancelled):
			if not _fears.is_empty():
				_perceive(history, scale, counts, k)
			var total := 0.0
			for e in events:
				var rate := rates[e] * counts[src[e]]
				if fixed[e] >= 0 and rate > 0.0:
					var pool := 0
					for l in _model.layer_count(_group[src[e]]):
						pool += counts[fixed[e] + l]
					rate /= pool
				if source[e] >= 0:
					rate *= maxf(0.0, pressure[source[e]]) * scale[target[e]]
					if _thins:
						var h := part.pool_species[source[e]]
						rate *= float(everyone[h]) / maxi(1, living[h])
				total += rate
				cumulative[e] = total
			var next := time + rng.exponential(total)
			# O processo não tem memória: numa mudança de taxas, basta recomeçar o sorteio nela.
			var until := minf(next, stop)
			if not _fears.is_empty():
				until = minf(until, k * dt + 1e-9)
			while k <= steps and k * dt < until:
				curve[k] += infectious
				peak = maxf(peak, infectious)
				k += 1
			time = until
			if k > steps or until >= stop:
				break
			if next > until:
				continue
			var u := rng.randf() * total
			var chosen := 0
			while chosen < events - 1 and u >= cumulative[chosen]:
				chosen += 1
			var a := src[chosen]
			var b := dst[chosen]
			counts[a] -= 1
			counts[b] += 1
			for p in part.pools[a]:
				pressure[p] -= weight[a]
			for p in part.pools[b]:
				pressure[p] += weight[b]
			living[_group[a]] += _alive[b] - _alive[a]
			infected += _infected[b] - _infected[a]
			infectious += _infectious[b] - _infectious[a]
		if k > steps:
			break
		if infected <= 0:
			# Quem ainda pode trazer a infecção está num trecho futuro.
			time = stop
			if is_inf(stop):
				break
			while k <= steps and k * dt < stop:
				k += 1
	return peak


## Entre os pontos k − 1 e k da grade: registra a prevalência do início e atualiza o fator dos contatos com medo.
func _perceive(history: Array[PackedFloat64Array], scale: PackedFloat64Array, counts: PackedInt32Array, k: int) -> void:
	var fresh := false
	for f in _fears.size():
		while history[f].size() <= k:
			var infectious := 0.0
			var alive := 0.0
			for s in counts.size():
				if _fears[f].targets(_group[s]):
					infectious += counts[s] * _infectious[s]
					alive += counts[s] * _alive[s]
			history[f].append(infectious / alive if alive > 0.0 else 0.0)
			fresh = true
	if not fresh:
		return
	scale.fill(1.0)
	for f in _fears.size():
		var a := _fears[f]
		var past := k - roundi(a.lag / dt)
		if past >= 0 and a.active(maxf(0.0, (k - 1) * dt)):
			for g in _species:
				if a.targets(g):
					scale[g] *= a.fear_factor(history[f][past])
