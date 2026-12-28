class_name AbmRules
extends RefCounted
## Regras do ABM derivadas de um `CompiledModel` (mesmos parâmetros da EDO).
## Estados por slot (espécie g, compartimento c → g·C + c), como na EDO.
## Por slot de origem:
##   - saídas por contato: risco proporcional à pressão local de infecciosos de cada
##     espécie-fonte h, com taxa própria do par (g, h) (WAIFW);
##   - saídas por relógio (espontânea, intervenção, morte): tempo sorteado na
##     entrada (exponencial ou Erlang k); vence o menor relógio.
## Morte recicla o agente como novo indivíduo da mesma espécie no compartimento de
## nascimento (supõe nascimentos = mortes naturais, como em todos os modelos com μ). Quem morre
## da doença vai para um compartimento sem vivos e não é reposto.

## Destino especial de um relógio: morte (renasce no compartimento de nascimento).
const DEATH := -2

var error: String = ""
var model: CompiledModel
var n_agents: int = 0
var compartments: int = 0
var species: int = 1
var slots: int = 0
## Agentes por espécie.
var species_agents := PackedInt32Array()
## Por slot: κ (infectividade) e 1 se conta como infectado.
var infectivity := PackedFloat64Array()
var infected := PackedByteArray()
## Por slot: 0 = mortos pela doença (com uma posição a mais, 1, para os retirados pelo abate).
## `lethal`: há um compartimento desses.
var alive := PackedByteArray()
var lethal: bool = false
## Por slot de origem: destinos (slots) das saídas por contato; taxas por par
## [k·G + h] (k = saída, h = espécie-fonte); `contact_unit_rate[k]` é a taxa com os
## parâmetros de transmissão = 1 e `contact_shape[k·G + h]` = β_gh/β_max (modo livre).
var contact_dest: Array[PackedInt32Array] = []
var contact_rate: Array[PackedFloat64Array] = []
var contact_unit_rate: Array[PackedFloat64Array] = []
var contact_shape: Array[PackedFloat64Array] = []
## Por slot de origem: destinos, taxas e forma k das saídas por relógio.
var clock_dest: Array[PackedInt32Array] = []
var clock_rate: Array[PackedFloat64Array] = []
var clock_k: Array[PackedInt32Array] = []
## Compartimentos (não slots) de nascimento e da semente.
var birth_compartment: int = -1
var seed_compartment: int = -1
## Por espécie-fonte h: C_h = 1 (frequência) ou N_h (densidade).
var c_factor := PackedFloat64Array()


func _init(compiled: CompiledModel) -> void:
	model = compiled
	if compiled.error != "":
		error = compiled.error
		return
	error = _build()


func _build() -> String:
	var def := model.definition
	compartments = def.compartments.size()
	species = model.species
	slots = model.slot_count()
	n_agents = 0
	for g in species:
		var vars := model.group_vars(g)
		var n_g := int(round(float(vars.get("N", 0.0))))
		species_agents.append(n_g)
		n_agents += n_g
		c_factor.append(vars["C"])
	if n_agents > AbmConfig.MAX_AGENTS:
		return TranslationServer.translate("ABM_ERROR_LIMIT") % [n_agents, AbmConfig.MAX_AGENTS]
	var beta_max := model.population.beta_max() if model.population != null else 0.0
	for s in slots:
		infectivity.append(model.infectious_weight[model.stage_offset[s]])
		infected.append(1 if def.compartments[s % compartments].infected else 0)
		alive.append(1 if def.compartments[s % compartments].alive else 0)
		lethal = lethal or alive[s] == 0
		for arr in [contact_dest, clock_dest, clock_k]:
			arr.append(PackedInt32Array())
		for arr in [contact_rate, contact_unit_rate, contact_shape, clock_rate]:
			arr.append(PackedFloat64Array())
	alive.append(1)
	seed_compartment = def.compartment_index(def.initial.get("seed", ""))
	var has_death := false
	for g in species:
		var vars := model.group_vars(g)
		for ti in def.transitions.size():
			var t := def.transitions[ti]
			var rate := Expr.evaluate(t.rate_expr, vars)
			var dest := model.slot(g, def.compartment_index(t.to_id)) if t.to_id != "" else -1
			match t.type:
				TransitionDef.Type.BIRTH:
					birth_compartment = def.compartment_index(t.to_id)
				TransitionDef.Type.CONTACT:
					var fi := model.slot(g, def.compartment_index(t.from_id))
					contact_dest[fi].append(dest)
					contact_unit_rate[fi].append(model.contact_rate(g, ti, 0, true))
					for h in species:
						contact_rate[fi].append(model.contact_rate(g, ti, h))
						var shape := 1.0
						if model.population != null:
							shape = model.population.beta(g, h) / beta_max if beta_max > 0.0 else 0.0
						contact_shape[fi].append(shape)
				_:
					if rate <= 0.0:
						continue
					var fi := model.slot(g, def.compartment_index(t.from_id))
					if t.type == TransitionDef.Type.DEATH:
						dest = DEATH
						has_death = true
					clock_dest[fi].append(dest)
					clock_rate[fi].append(rate)
					clock_k[fi].append(model.stage_count[fi] if t.is_erlang() else 1)
	if has_death and birth_compartment < 0:
		return "o ABM requer nascimentos para repor as mortes"
	return ""


## Quanto cada contato pesa a mais, por espécie-fonte, porque restam menos vivos. Na transmissão
## por frequência, a EDO divide pelos vivos: quem fica mantém o número de contatos. Os abatidos
## não entram aqui (ver EQUACOES.md §6.7).
func thinning(counts: PackedInt32Array) -> PackedFloat64Array:
	var out := PackedFloat64Array()
	for g in species:
		var living := 0
		var dead := 0
		for s in range(g * compartments, (g + 1) * compartments):
			if alive[s] == 1:
				living += counts[s]
			else:
				dead += counts[s]
		out.append(float(living + dead) / living if living > 0 else 1.0)
	return out


## Mortos pela doença até agora.
func disease_deaths(counts: PackedInt32Array) -> int:
	var out := 0
	for s in slots:
		if alive[s] == 0:
			out += counts[s]
	return out


## Id da espécie g ("" sem população).
func species_id(g: int) -> String:
	return model.population.species_ids[g] if model.population != null else ""


## Slot de nascimento da espécie g.
func birth_slot(g: int) -> int:
	return g * compartments + birth_compartment


## Contagens iniciais inteiras por slot (maiores restos dentro de cada espécie) a
## partir do estado inicial da EDO.
func initial_counts() -> PackedInt32Array:
	var totals := model.compartment_totals(model.initial_state())
	var counts := PackedInt32Array()
	counts.resize(slots)
	for g in species:
		var used := 0
		var remainders: Array[Vector2] = []
		for c in compartments:
			var s := g * compartments + c
			counts[s] = int(floor(totals[s] + 1e-9))
			used += counts[s]
			remainders.append(Vector2(totals[s] - counts[s], -s))
		remainders.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a > b)
		for i in mini(species_agents[g] - used, compartments):
			counts[-int(remainders[i].y)] += 1
	return counts


## Verdadeiro se há agentes em algum slot infectado.
func has_infection(counts: PackedInt32Array) -> bool:
	for s in slots:
		if infected[s] == 1 and counts[s] > 0:
			return true
	return false
