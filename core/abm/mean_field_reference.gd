class_name MeanFieldReference
extends RefCounted
## Modelo estocástico sem espaço, com os mesmos fluxos da EDO e contagens inteiras,
## simulado evento a evento (Gillespie, 1977; EQUACOES.md §6.6): exato, sem passo de
## tempo. É o que um ABM correto em mistura homogênea deve reproduzir: mostra quanto da
## diferença ABM × EDO vem só do acaso e de N finito. Morte repõe um indivíduo no
## compartimento de nascimento da mesma espécie, como no ABM. Não inclui superespalhadores.

## Intervalo e número de pontos da curva registrada (a mesma grade do ABM).
var dt: float
var steps: int
var _species: int
var _weight := PackedFloat64Array()
var _group := PackedInt32Array()
var _infected := PackedByteArray()
var _initial := PackedInt32Array()
## Por evento possível: origem, destino, taxa e espécie-fonte do contato (−1: sem contato).
var _src := PackedInt32Array()
var _dst := PackedInt32Array()
var _rate := PackedFloat64Array()
var _source := PackedInt32Array()


func _init(rules: AbmRules, step: float, horizon: float) -> void:
	var m := rules.model
	dt = step
	steps = int(ceil(horizon / dt - 1e-9))
	_species = m.species
	for s in m.accumulator_index:
		_weight.append(m.infectious_weight[s])
		_group.append(m.state_group[s])
		_infected.append(1 if m.definition.compartments[m.state_compartment[s]].infected else 0)
	_initial.resize(m.accumulator_index)
	var counts := rules.initial_counts()
	for slot in counts.size():
		_initial[m.stage_offset[slot]] = counts[slot]
	for e in m.edge_kind.size():
		if m.edge_kind[e] == CompiledModel.EdgeKind.BIRTH or m.edge_rate[e] <= 0.0:
			continue
		var src := m.edge_src[e]
		var contact := m.edge_kind[e] == CompiledModel.EdgeKind.CONTACT
		var h := m.edge_group[e]
		_src.append(src)
		_dst.append(m.edge_dst[e] if m.edge_dst[e] >= 0 else m.stage_offset[rules.birth_slot(m.state_group[src])])
		# λ usa Σ w·X_h / N_h (frequência) ou Σ w·X_h (densidade).
		_rate.append(m.edge_rate[e] / (maxf(1.0, rules.species_agents[h]) if contact and not m.density else 1.0))
		_source.append(h if contact else -1)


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


func _run(rng: Rng, curve: PackedFloat64Array, cancel: AbmCancel) -> float:
	var counts := _initial.duplicate()
	var pressure := PackedFloat64Array()
	pressure.resize(_species)
	var infected := 0
	var infectious := 0
	for s in counts.size():
		pressure[_group[s]] += _weight[s] * counts[s]
		infected += counts[s] * _infected[s]
		infectious += counts[s] if _weight[s] > 0.0 else 0
	var events := _rate.size()
	var cumulative := PackedFloat64Array()
	cumulative.resize(events)
	var peak := 0.0
	var time := 0.0
	var k := 0
	# Sem infectados a infecção não volta: o resto da curva é zero.
	while infected > 0 and not (cancel != null and cancel.cancelled):
		var total := 0.0
		for e in events:
			var rate := _rate[e] * counts[_src[e]]
			if _source[e] >= 0:
				rate *= pressure[_source[e]]
			total += rate
			cumulative[e] = total
		time += rng.exponential(total)
		while k <= steps and k * dt < time:
			curve[k] += infectious
			peak = maxf(peak, infectious)
			k += 1
		if k > steps:
			break
		var u := rng.randf() * total
		var chosen := 0
		while chosen < events - 1 and u >= cumulative[chosen]:
			chosen += 1
		var a := _src[chosen]
		var b := _dst[chosen]
		counts[a] -= 1
		counts[b] += 1
		pressure[_group[a]] -= _weight[a]
		pressure[_group[b]] += _weight[b]
		infected += _infected[b] - _infected[a]
		infectious += (1 if _weight[b] > 0.0 else 0) - (1 if _weight[a] > 0.0 else 0)
	return peak
