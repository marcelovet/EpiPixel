class_name Timeline
extends RefCounted
## Linha do tempo de medidas e o modelo da EDO em cada trecho em que elas não mudam. A EDO e
## a referência estocástica usam os mesmos trechos; o ABM aplica as medidas aos indivíduos.

## Início de cada trecho e o modelo que vale nele.
var starts := PackedFloat64Array()
var models: Array[CompiledModel] = []
## Falso com abate: a EDO não sabe quem mora com quem, e a linha do tempo é a da epidemia
## sem nenhuma medida (EQUACOES.md §10.2).
var represented: bool = true


## `closure_factors.call(kinds: Array) -> PackedFloat64Array`: contatos de cada par com esses
## tipos de lugar fechados, divididos pelos contatos sem medida (vazio = sem efeito).
static func build(base: CompiledModel, actions: Array[Intervention], t_max: float,
		closure_factors: Callable = Callable()) -> Timeline:
	var out := Timeline.new()
	if actions.any(func(a: Intervention) -> bool: return a.kind == Intervention.Kind.CULLING):
		out.represented = false
		actions = []
	var times := {0.0: true}
	for a in actions:
		for t: float in [a.begin(), a.end()]:
			if t > 0.0 and t < t_max:
				times[t] = true
	var ordered := times.keys()
	ordered.sort()
	for t: float in ordered:
		out.starts.append(t)
		out.models.append(_model_at(base, actions, t, closure_factors) if not actions.is_empty() else base)
	return out


static func _model_at(base: CompiledModel, actions: Array[Intervention], t: float, closure_factors: Callable) -> CompiledModel:
	var count := base.species
	var mods := ModelModifiers.new(count)
	var pair := PackedFloat64Array()
	pair.resize(count * count)
	pair.fill(1.0)
	var closed := []
	var total := base.total_n()
	for a in actions:
		mods.split = mods.split or a.kind == Intervention.Kind.ISOLATION
		if a.kind == Intervention.Kind.MASK:
			for g in count:
				if a.targets(g):
					mods.add_mask(g, a.coverage, 1.0 - a.efficacy if a.active(t) else 1.0)
		if not a.active(t):
			continue
		if a.kind == Intervention.Kind.CLOSURE and not closed.has(a.place):
			closed.append(a.place)
		for g in count:
			if not a.targets(g):
				continue
			match a.kind:
				Intervention.Kind.VACCINATION:
					var share := 1.0 if a.species >= 0 else float(base.group_vars(g)["N"]) / total
					mods.doses[g] += a.rate * share
				Intervention.Kind.ISOLATION:
					mods.detection[g] += a.rate
					mods.isolation_efficacy[g] = a.efficacy
	# A eficácia do isolamento continua valendo para quem já está isolado.
	for a in actions:
		if a.kind == Intervention.Kind.ISOLATION and a.begin() <= t + 1e-9:
			for g in count:
				if a.targets(g) and mods.isolation_efficacy[g] == 0.0:
					mods.isolation_efficacy[g] = a.efficacy
	if not closed.is_empty() and closure_factors.is_valid():
		closed.sort()
		var factors: PackedFloat64Array = closure_factors.call(closed)
		for k in factors.size():
			pair[k] *= factors[k]
	var scaled := ContactBasis.equivalent_model(base, pair)
	return CompiledModel.new(scaled.definition, scaled.params, scaled.density, scaled.population, mods)


func at(t: float) -> CompiledModel:
	var k := starts.bsearch(t + 1e-9) - 1
	return models[clampi(k, 0, models.size() - 1)]


## Integra trecho a trecho, na mesma grade de `OdeRK4.integrate`; um passo que contém uma
## mudança é dividido nela.
func integrate(t_max: float, dt: float) -> Recorder:
	if models.size() == 1:
		return OdeRK4.integrate(models[0], t_max, dt)
	var rec := Recorder.new(models[0].slot_count())
	var steps := int(ceil(t_max / dt - 1e-9))
	var stride := Recorder.stride_for(steps, OdeRK4.MAX_POINTS)
	var x := models[0].initial_state()
	rec.record(0.0, models[0], x)
	var k := 0
	for s in range(1, steps + 1):
		var t := (s - 1) * dt
		var goal := s * dt
		while t < goal - 1e-9:
			while k + 1 < starts.size() and starts[k + 1] <= t + 1e-9:
				k += 1
			var next := minf(goal, starts[k + 1]) if k + 1 < starts.size() else goal
			x = OdeRK4.step(models[k], x, next - t)
			for i in x.size():
				if x[i] < 0.0:
					rec.clipped = rec.clipped or x[i] < -1e-6
					x[i] = 0.0
			t = next
		if s % stride == 0 or s == steps:
			rec.record(goal, models[k], x)
	return rec
