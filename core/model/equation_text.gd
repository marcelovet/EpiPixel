class_name EquationText
extends RefCounted
## Gera, a partir da definição, os rótulos dos fluxos (ex.: "β·S·I/N") e o
## sistema de EDOs em texto Unicode. Transições com taxa nula são omitidas.


## Rótulo do fluxo de uma transição. `density` remove o /N da transmissão.
static func flux_label(def: ModelDefinition, t: TransitionDef, density: bool) -> String:
	var rate := rate_symbol(def, t)
	match t.type:
		TransitionDef.Type.CONTACT:
			var label := "%s·%s·%s" % [rate, t.from_id, infection_term(def)]
			return label if density else label + "/N"
		TransitionDef.Type.BIRTH:
			return rate + "·N"
		_:
			return "%s·%s" % [rate, t.from_id]


## Símbolo da taxa: símbolo do parâmetro ou o `label` declarado no JSON.
static func rate_symbol(def: ModelDefinition, t: TransitionDef) -> String:
	var p := def.parameter(t.rate_expr)
	return p.symbol if p != null else t.label


## Σ κⱼ·Xⱼ dos compartimentos infecciosos, ex.: "I" ou "(E + κ·A)".
static func infection_term(def: ModelDefinition) -> String:
	var terms := PackedStringArray()
	for c in def.compartments:
		if not c.is_infectious():
			continue
		if typeof(c.infectivity) == TYPE_STRING:
			terms.append("%s·%s" % [def.parameter(c.infectivity).symbol, c.id])
		elif is_equal_approx(float(c.infectivity), 1.0):
			terms.append(c.id)
		else:
			terms.append("%s·%s" % [str(c.infectivity), c.id])
	if terms.size() == 1:
		return terms[0]
	return "(" + " + ".join(terms) + ")"


## Verdadeiro se a taxa da transição é positiva com os parâmetros dados.
static func is_active(def: ModelDefinition, t: TransitionDef, params: Dictionary) -> bool:
	var vars := {}
	for p in def.parameters:
		vars[p.id] = float(params.get(p.id, p.default_value))
	vars["C"] = 1.0
	return Expr.evaluate(t.rate_expr, vars) > 0.0


## Uma linha "dX/dt = ..." por compartimento (entradas primeiro, depois saídas).
static func equations(def: ModelDefinition, params: Dictionary, density: bool) -> PackedStringArray:
	var out := PackedStringArray()
	for c in def.compartments:
		var gains := PackedStringArray()
		var losses := PackedStringArray()
		for t in def.transitions:
			if not is_active(def, t, params):
				continue
			if t.to_id == c.id:
				gains.append(flux_label(def, t, density))
			if t.from_id == c.id and t.type != TransitionDef.Type.BIRTH:
				losses.append(flux_label(def, t, density))
		var rhs := " + ".join(gains)
		for l in losses:
			rhs = ("−" + l) if rhs == "" else rhs + " − " + l
		out.append("d%s/dt = %s" % [c.id, rhs if rhs != "" else "0"])
	return out
