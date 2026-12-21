class_name AbmRules
extends RefCounted
## Regras do ABM derivadas de um `CompiledModel` (mesmos parâmetros da EDO).
## Por compartimento de origem:
##   - saídas por contato: risco proporcional à pressão local de infecciosos;
##   - saídas por relógio (espontânea, intervenção, morte): tempo sorteado na
##     entrada (exponencial ou Erlang k); vence o menor relógio.
## Morte recicla o agente como novo indivíduo no compartimento de nascimento
## (supõe nascimentos = mortes, como em todos os modelos com μ: N constante).

## Destino especial de um relógio: morte (renasce no compartimento de nascimento).
const DEATH := -2

var error: String = ""
var model: CompiledModel
var n_agents: int = 0
var compartments: int = 0
## Por compartimento: κ (infectividade) e 1 se conta como infectado.
var infectivity := PackedFloat64Array()
var infected := PackedByteArray()
## Por compartimento de origem: destinos e taxas das saídas por contato.
## `contact_unit_rate` é a mesma taxa com os parâmetros de transmissão = 1 (modo livre).
var contact_dest: Array[PackedInt32Array] = []
var contact_rate: Array[PackedFloat64Array] = []
var contact_unit_rate: Array[PackedFloat64Array] = []
## Por compartimento de origem: destinos, taxas e forma k das saídas por relógio.
var clock_dest: Array[PackedInt32Array] = []
var clock_rate: Array[PackedFloat64Array] = []
var clock_k: Array[PackedInt32Array] = []
var birth_compartment: int = -1
var seed_compartment: int = -1
## C = 1 (frequência) ou N (densidade), como nas expressões do modelo.
var c_factor: float = 1.0


func _init(compiled: CompiledModel) -> void:
	model = compiled
	if compiled.error != "":
		error = compiled.error
		return
	error = _build()


func _build() -> String:
	var def := model.definition
	var vars := model.expression_vars()
	var unit_vars := vars.duplicate()
	for p in def.parameters:
		if p.transmission:
			unit_vars[p.id] = 1.0
	c_factor = vars["C"]
	n_agents = int(round(float(vars.get("N", 0.0))))
	if n_agents > AbmConfig.MAX_AGENTS:
		return "N = %d acima do limite do ABM (%d agentes)" % [n_agents, AbmConfig.MAX_AGENTS]
	compartments = def.compartments.size()
	for ci in compartments:
		var c := def.compartments[ci]
		infectivity.append(model.infectious_weight[model.stage_offset[ci]])
		infected.append(1 if c.infected else 0)
		contact_dest.append(PackedInt32Array())
		contact_rate.append(PackedFloat64Array())
		contact_unit_rate.append(PackedFloat64Array())
		clock_dest.append(PackedInt32Array())
		clock_rate.append(PackedFloat64Array())
		clock_k.append(PackedInt32Array())
	seed_compartment = def.compartment_index(def.initial.get("seed", ""))
	var has_death := false
	for t in def.transitions:
		var rate := Expr.evaluate(t.rate_expr, vars)
		var dest := def.compartment_index(t.to_id) if t.to_id != "" else -1
		match t.type:
			TransitionDef.Type.BIRTH:
				birth_compartment = dest
			TransitionDef.Type.CONTACT:
				var fi := def.compartment_index(t.from_id)
				contact_dest[fi].append(dest)
				contact_rate[fi].append(rate)
				contact_unit_rate[fi].append(Expr.evaluate(t.rate_expr, unit_vars))
			_:
				if rate <= 0.0:
					continue
				var fi := def.compartment_index(t.from_id)
				if t.type == TransitionDef.Type.DEATH:
					dest = DEATH
					has_death = true
				clock_dest[fi].append(dest)
				clock_rate[fi].append(rate)
				clock_k[fi].append(model.stage_count[fi] if t.is_erlang() else 1)
	if has_death and birth_compartment < 0:
		return "o ABM requer nascimentos para repor as mortes"
	return ""


## Contagens iniciais inteiras (maiores restos) a partir do estado inicial da EDO.
func initial_counts() -> PackedInt32Array:
	var totals := model.compartment_totals(model.initial_state())
	var counts := PackedInt32Array()
	counts.resize(compartments)
	var used := 0
	var remainders: Array[Vector2] = []
	for ci in compartments:
		counts[ci] = int(floor(totals[ci] + 1e-9))
		used += counts[ci]
		remainders.append(Vector2(totals[ci] - counts[ci], -ci))
	remainders.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a > b)
	for i in mini(n_agents - used, compartments):
		counts[-int(remainders[i].y)] += 1
	return counts


## Verdadeiro se há agentes em algum compartimento infectado.
func has_infection(counts: PackedInt32Array) -> bool:
	for ci in compartments:
		if infected[ci] == 1 and counts[ci] > 0:
			return true
	return false
