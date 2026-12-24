class_name Timeline
extends RefCounted
## Linha do tempo de medidas, comportamentos e eventos, e o modelo da EDO em cada trecho em
## que as taxas não mudam. A EDO e a referência estocástica usam os mesmos trechos; o ABM
## aplica as ações aos indivíduos. O medo depende do passado: entra como um fator dos
## contatos, atualizado a cada avaliação (`apply_fear`).

const K := Intervention.Kind

## Início de cada trecho e o modelo que vale nele.
var starts := PackedFloat64Array()
var models: Array[CompiledModel] = []
## Falso com abate: a EDO não sabe quem mora com quem, e a linha do tempo é a da epidemia
## sem nenhuma medida (EQUACOES.md §10.2).
var represented: bool = true
## Ações de medo e a prevalência de cada uma na grade da última integração.
var fears: Array[Intervention] = []
var _history: Array[PackedFloat64Array] = []
var _history_dt: float = 0.1


## `contact_factors.call(kinds: Array, barrier: float) -> PackedFloat64Array`: contatos de
## cada par com esses tipos de lugar fechados e essa barreira, divididos pelos contatos sem
## medida (vazio = sem efeito).
static func build(base: CompiledModel, actions: Array[Intervention], t_max: float,
		contact_factors: Callable = Callable()) -> Timeline:
	var out := Timeline.new()
	if actions.any(func(a: Intervention) -> bool: return a.kind == K.CULLING):
		out.represented = false
		actions = []
	actions = Intervention.resolve(actions, base.population)
	var times := {0.0: true}
	for a in actions:
		if a.kind == K.FEAR:
			out.fears.append(a)
		for t: float in [a.begin(), a.end()]:
			if t > 0.0 and t < t_max:
				times[t] = true
	var ordered := times.keys()
	ordered.sort()
	for t: float in ordered:
		out.starts.append(t)
		out.models.append(_model_at(base, actions, t, contact_factors) if not actions.is_empty() else base)
	return out


static func _model_at(base: CompiledModel, actions: Array[Intervention], t: float, contact_factors: Callable) -> CompiledModel:
	var count := base.species
	var mods := ModelModifiers.new(count)
	var closed := []
	var open_share := 1.0
	for a in actions:
		if not a.active(t):
			continue
		if a.kind == K.CLOSURE and not closed.has(a.place):
			closed.append(a.place)
		elif a.kind == K.BARRIER:
			open_share *= 1.0 - a.efficacy
	for g in count:
		_shape_species(mods, base, actions, g, t, open_share)
	var pair := PackedFloat64Array()
	pair.resize(count * count)
	pair.fill(1.0)
	if (not closed.is_empty() or open_share < 1.0) and contact_factors.is_valid():
		closed.sort()
		var factors: PackedFloat64Array = contact_factors.call(closed, 1.0 - open_share)
		for k in factors.size():
			pair[k] *= factors[k]
	var scaled := ContactBasis.equivalent_model(base, pair)
	return CompiledModel.new(scaled.definition, scaled.params, scaled.density, scaled.population, mods)


## Camadas, partes e taxas da espécie g no instante t.
static func _shape_species(mods: ModelModifiers, base: CompiledModel, actions: Array[Intervention], g: int, t: float,
		open_share: float) -> void:
	var share := float(base.group_vars(g)["N"]) / maxf(1.0, base.total_n())
	# Bit de cada ação: −1 = todos aderem; −2 = ninguém.
	var bits := PackedInt32Array()
	for k in actions.size():
		var a := actions[k]
		var bit := -1 if a.targets(g) else -2
		if bit == -1 and a.kind in [K.MASK, K.SELF_ISOLATION, K.GATHERING]:
			if a.coverage <= 0.0:
				bit = -2
			elif a.coverage < 1.0 or (a.kind == K.MASK and a.fatigue > 0.0):
				bit = k
				mods.add_choice(g, k, a.coverage)
		bits.append(bit)
	for k in actions.size():
		var a := actions[k]
		if bits[k] == -2:
			continue
		var on := a.active(t)
		var who := mods.adherent(g, bits[k])
		match a.kind:
			K.VACCINATION:
				if on:
					mods.doses[g] += a.rate * (1.0 if a.species >= 0 else share)
			K.TRAVELLERS:
				if on:
					mods.imports[g] += a.rate * open_share * (1.0 if a.species >= 0 else share)
			K.MASK:
				if on:
					for l in who:
						mods.layer_factor[g][l] *= 1.0 - a.efficacy
						if a.fatigue > 0.0:
							mods.quits[g].append([l, mods.layer_bits[g].find(mods.layer_bits[g][l] ^ (1 << k)), 1.0 / a.fatigue])
			K.ISOLATION, K.SELF_ISOLATION:
				# A parte existe em todos os trechos: quem já está isolado continua.
				var isolation := ModelModifiers.Isolation.new()
				isolation.efficacy = a.efficacy
				isolation.rates.resize(mods.layer_bits[g].size())
				if on:
					for l in who:
						isolation.rates[l] = a.rate
				mods.isolations[g].append(isolation)
			K.GATHERING:
				if on:
					var gathering := ModelModifiers.Gathering.new()
					gathering.bit = bits[k]
					gathering.extra = maxf(0.0, a.rate / a.coverage - 1.0)
					mods.gatherings[g].append(gathering)


func at(t: float) -> CompiledModel:
	var k := starts.bsearch(t + 1e-9) - 1
	return models[clampi(k, 0, models.size() - 1)]


## Modelo que vale em t com o estado x, com o medo daquele instante (depois de `integrate`).
func model_for(t: float, x: PackedFloat64Array) -> CompiledModel:
	var m := at(t)
	apply_fear(m, t, x)
	return m


## Fator dos contatos de cada espécie em t, no estado x: a prevalência é a de t − atraso (zero
## antes do início).
func apply_fear(m: CompiledModel, t: float, x: PackedFloat64Array) -> void:
	if fears.is_empty():
		return
	var scale := PackedFloat64Array()
	scale.resize(m.species)
	scale.fill(1.0)
	for k in fears.size():
		var a := fears[k]
		if not a.active(t):
			continue
		var perceived := _prevalence(m, a, x) if a.lag <= 0.0 else _past(k, t - a.lag)
		for g in m.species:
			if a.targets(g):
				scale[g] *= a.fear_factor(perceived)
	m.contact_scale = scale


## Fração infecciosa das espécies que a ação atinge.
static func _prevalence(m: CompiledModel, a: Intervention, x: PackedFloat64Array) -> float:
	var infectious := 0.0
	var alive := 0.0
	for i in m.accumulator_index:
		if a.targets(m.state_group[i]):
			alive += m.alive_mask[i] * x[i]
			if m.definition.compartments[m.state_compartment[i]].is_infectious():
				infectious += x[i]
	return infectious / alive if alive > 0.0 else 0.0


func _past(k: int, t: float) -> float:
	var h := _history[k]
	if t < -1e-9 or h.is_empty():
		return 0.0
	var pos := t / _history_dt
	var i := clampi(int(floor(pos + 1e-9)), 0, h.size() - 1)
	return lerpf(h[i], h[mini(i + 1, h.size() - 1)], clampf(pos - i, 0.0, 1.0))


## Integra trecho a trecho, na mesma grade de `OdeRK4.integrate`; um passo que contém uma
## mudança é dividido nela. O atraso do medo deve ser zero ou ao menos dt.
func integrate(t_max: float, dt: float) -> Recorder:
	if models.size() == 1 and fears.is_empty():
		return OdeRK4.integrate(models[0], t_max, dt)
	var rec := Recorder.new(models[0].slot_count())
	var steps := int(ceil(t_max / dt - 1e-9))
	var stride := Recorder.stride_for(steps, OdeRK4.MAX_POINTS)
	var x := models[0].initial_state()
	_history_dt = dt
	_history.clear()
	for a in fears:
		_history.append(PackedFloat64Array([_prevalence(models[0], a, x)]))
	apply_fear(models[0], 0.0, x)
	rec.record(0.0, models[0], x)
	var k := 0
	for s in range(1, steps + 1):
		var t := (s - 1) * dt
		var goal := s * dt
		while t < goal - 1e-9:
			while k + 1 < starts.size() and starts[k + 1] <= t + 1e-9:
				k += 1
			var next := minf(goal, starts[k + 1]) if k + 1 < starts.size() else goal
			var m := models[k]
			var from := t
			var before := Callable() if fears.is_empty() else func(state: PackedFloat64Array, offset: float) -> void:
				apply_fear(m, minf(from + offset, next - 1e-6), state)
			x = OdeRK4.step(m, x, next - t, before)
			for i in x.size():
				if x[i] < 0.0:
					rec.clipped = rec.clipped or x[i] < -1e-6
					x[i] = 0.0
			t = next
		for f in fears.size():
			_history[f].append(_prevalence(models[k], fears[f], x))
		if s % stride == 0 or s == steps:
			apply_fear(models[k], goal, x)
			rec.record(goal, models[k], x)
	return rec
