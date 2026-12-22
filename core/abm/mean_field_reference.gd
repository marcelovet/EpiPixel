class_name MeanFieldReference
extends RefCounted
## Modelo estocástico sem espaço, com os mesmos fluxos da EDO e contagens inteiras
## (cadeia binomial; EQUACOES.md §6.6). É o que um ABM correto em mistura homogênea
## deve reproduzir: mostra quanto da diferença ABM × EDO vem só do acaso e de N finito.
## Em cada subpasso h, quem está no estado s sai com P = Σ taxas·h (assim a permanência
## média é exatamente 1/taxa; com 1 − exp(−taxa·h) cada subestágio Erlang duraria h/2 a
## mais), e as saídas se repartem em proporção às taxas. h é curto: ver MAX_SUBSTEP. Morte repõe um indivíduo no compartimento de
## nascimento da mesma espécie, como no ABM. Não inclui superespalhadores.

## Abaixo deste valor de n·p, a binomial é sorteada por inversão exata; acima, pela
## aproximação normal.
const EXACT_MEAN := 20.0
## Subpasso máximo (dias) e probabilidade máxima de saída por subpasso.
const MAX_SUBSTEP := 0.1
const MAX_EXIT := 0.1

var dt: float
var steps: int
var substeps: int = 1
var _species: int
var _weight := PackedFloat64Array()
var _group := PackedInt32Array()
var _initial := PackedInt32Array()
## 1/N_h (frequência) ou 1 (densidade).
var _scale := PackedFloat64Array()
## Por estado: destino de cada saída, taxa fixa e taxas por contato [saída·G + h].
var _dest: Array[PackedInt32Array] = []
var _fixed: Array[PackedFloat64Array] = []
var _contact: Array[PackedFloat64Array] = []


func _init(rules: AbmRules, step: float, horizon: float) -> void:
	var m := rules.model
	dt = step
	steps = int(ceil(horizon / dt - 1e-9))
	_species = m.species
	for s in m.accumulator_index:
		_weight.append(m.infectious_weight[s])
		_group.append(m.state_group[s])
		_dest.append(PackedInt32Array())
		_fixed.append(PackedFloat64Array())
		_contact.append(PackedFloat64Array())
	for h in _species:
		_scale.append(1.0 if m.density else 1.0 / maxf(1.0, rules.species_agents[h]))
	_initial.resize(m.accumulator_index)
	var counts := rules.initial_counts()
	for slot in counts.size():
		_initial[m.stage_offset[slot]] = counts[slot]
	for e in m.edge_kind.size():
		if m.edge_kind[e] == CompiledModel.EdgeKind.BIRTH or m.edge_rate[e] <= 0.0:
			continue
		var src := m.edge_src[e]
		var dst := m.edge_dst[e]
		if dst < 0:
			dst = m.stage_offset[rules.birth_slot(m.state_group[src])]
		_dest[src].append(dst)
		var by_source := PackedFloat64Array()
		by_source.resize(_species)
		if m.edge_kind[e] == CompiledModel.EdgeKind.CONTACT:
			by_source[m.edge_group[e]] = m.edge_rate[e]
			_fixed[src].append(0.0)
		else:
			_fixed[src].append(m.edge_rate[e])
		_contact[src].append_array(by_source)
	substeps = maxi(1, ceili(maxf(dt / MAX_SUBSTEP, _highest_rate(rules) * dt / MAX_EXIT) - 1e-9))


## Maior taxa total de saída de um estado, com todos os indivíduos infecciosos.
func _highest_rate(rules: AbmRules) -> float:
	var top := PackedFloat64Array()
	top.resize(_species)
	for s in _weight.size():
		var h := _group[s]
		top[h] = maxf(top[h], _weight[s] * rules.species_agents[h] * _scale[h])
	var out := 0.0
	for s in _dest.size():
		var total := 0.0
		for e in _dest[s].size():
			total += _fixed[s][e]
			for h in _species:
				total += _contact[s][e * _species + h] * top[h]
		out = maxf(out, total)
	return out


## `runs` rodadas: {"peaks": pico de infecciosos de cada uma, "curve": soma das curvas de
## infecciosos (um ponto por passo)}.
func run_batch(seed: int, runs: int, cancel: AbmCancel = null) -> Dictionary:
	var rng := Rng.new(seed)
	var curve := PackedFloat64Array()
	curve.resize(steps + 1)
	var peaks := PackedFloat64Array()
	for r in runs:
		if cancel != null and cancel.cancelled:
			break
		peaks.append(_run(rng, curve))
	return {"peaks": peaks, "curve": curve}


func _run(rng: Rng, curve: PackedFloat64Array) -> float:
	var counts := _initial.duplicate()
	var states := counts.size()
	var pressure := PackedFloat64Array()
	pressure.resize(_species)
	var hazards := PackedFloat64Array()
	var peak := 0.0
	var h_step := dt / substeps
	for k in steps * substeps + 1:
		pressure.fill(0.0)
		var infectious := 0
		for s in states:
			if _weight[s] > 0.0:
				infectious += counts[s]
				pressure[_group[s]] += _weight[s] * counts[s] * _scale[_group[s]]
		if k % substeps == 0:
			curve[k / substeps] += infectious
		peak = maxf(peak, infectious)
		if k == steps * substeps:
			break
		var next := counts.duplicate()
		for s in states:
			if counts[s] == 0:
				continue
			var dests := _dest[s]
			var fixed := _fixed[s]
			var contact := _contact[s]
			hazards.resize(dests.size())
			var total := 0.0
			for e in dests.size():
				var rate := fixed[e]
				for h in _species:
					rate += contact[e * _species + h] * pressure[h]
				hazards[e] = rate
				total += rate
			if total <= 0.0:
				continue
			var leaving := binomial(rng, counts[s], minf(1.0, total * h_step))
			next[s] -= leaving
			for e in dests.size():
				if leaving == 0:
					break
				var taken := leaving if e == dests.size() - 1 or total <= hazards[e] \
					else binomial(rng, leaving, hazards[e] / total)
				next[dests[e]] += taken
				leaving -= taken
				total -= hazards[e]
		counts = next
	return peak


## Sorteio de Binomial(n, p).
static func binomial(rng: Rng, n: int, p: float) -> int:
	if n <= 0 or p <= 0.0:
		return 0
	if p >= 1.0:
		return n
	if p > 0.5:
		return n - binomial(rng, n, 1.0 - p)
	var mean := n * p
	if mean > EXACT_MEAN:
		return clampi(roundi(mean + sqrt(mean * (1.0 - p)) * rng.randfn()), 0, n)
	var ratio := p / (1.0 - p)
	var term := pow(1.0 - p, n)
	var u := rng.randf()
	var k := 0
	while u > term and k < n:
		u -= term
		k += 1
		term *= ratio * (n - k + 1) / k
	return k
