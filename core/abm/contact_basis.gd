class_name ContactBasis
extends RefCounted
## O que a calibração mantém fixo quando há lugares (EQUACOES.md §9.2). Nos pares em
## "contatos do mapa", o β digitado vale no mapa. Nos pares em "campo aberto", o β digitado
## vale com mistura livre no mundo padrão, e o do mapa é β·c̄(mapa)/c̄(ref).
## O modelo equivalente leva esses β à EDO, ao R₀ e à referência, e o ABM continua
## calibrado do mesmo modo: b = β_eq·C/c̄(mapa) = β·C/c̄(ref).


## P(d ≤ r) (degrau) ou E[(1 − d/r)⁺] (triangular) entre dois pontos ao acaso num
## retângulo w × h, com r ≤ min(w, h).
static func pair_probability(w: float, h: float, r: float, kernel: AbmConfig.Kernel) -> float:
	var area := w * h
	if kernel == AbmConfig.Kernel.STEP:
		return (PI * r * r * area - 4.0 / 3.0 * (w + h) * r ** 3 + 0.5 * r ** 4) / (area * area)
	# (1/r)·∫₀ʳ P(d ≤ s) ds
	return (PI * r * r * area / 3.0 - (w + h) * r ** 3 / 3.0 + 0.1 * r ** 4) / (area * area)


## c̄(ref): contatos médios com mistura livre no mundo e no raio padrão (não os do mapa).
static func open_field(rules: AbmRules, config: AbmConfig) -> PackedFloat64Array:
	var p := pair_probability(AbmConfig.OPEN_WIDTH, AbmConfig.OPEN_HEIGHT, AbmConfig.OPEN_RADIUS, config.kernel)
	var out := PackedFloat64Array()
	for g in rules.species:
		for h in rules.species:
			out.append(maxf(0.0, rules.species_agents[h] - (1.0 if g == h else 0.0)) * p)
	return out


## Fator β_eq/β de cada par, dado o c̄ medido no mapa. Sem mapa, ou no modo livre, 1.
static func factors(rules: AbmRules, config: AbmConfig, measured: PackedFloat64Array) -> PackedFloat64Array:
	var out := PackedFloat64Array()
	out.resize(rules.species * rules.species)
	out.fill(1.0)
	if config.map == null or not config.calibrated or config.contact_rule == AbmConfig.ContactRule.SAME_CONTACTS:
		return out
	var reference := open_field(rules, config)
	for g in rules.species:
		for h in rules.species:
			var k := g * rules.species + h
			if (g != h or config.contact_rule == AbmConfig.ContactRule.SAME_PER_CONTACT) and reference[k] > 0.0:
				out[k] = measured[k] / reference[k]
	return out


## Modelo com β_gh·f_gh (o próprio `model` se todos os fatores forem 1).
static func equivalent_model(model: CompiledModel, f: PackedFloat64Array) -> CompiledModel:
	if f.count(1.0) == f.size():
		return model
	var params := model.params.duplicate()
	var population: Population = null
	if model.population == null:
		var id := Population.transmission_parameter(model.definition)
		params[id] = float(params[id]) * f[0]
	else:
		population = model.population.copy()
		for g in model.species:
			for h in model.species:
				population.set_beta(g, h, population.beta(g, h) * f[g * model.species + h])
	return CompiledModel.new(model.definition, params, model.density, population)
