class_name AbmControl
extends RefCounted
## Medidas de controle aplicadas aos indivíduos de um `AbmSim`, a cada subpasso. Não sorteia
## nada antes da primeira medida: até lá, a rodada é idêntica à rodada sem medidas (mesma
## seed), e as duas podem ser comparadas par a par.

## Fator da infecciosidade (máscara, isolamento) e da suscetibilidade (máscara) de cada um.
var source := PackedFloat32Array()
var target := PackedFloat32Array()
var isolated := PackedByteArray()
## Custos: doses, pessoas-dia isoladas, pessoas-dia em casa por fechamento, abatidos.
var doses: int = 0
var isolated_days: float = 0.0
var home_days: float = 0.0
var culled: int = 0

var _actions: Array[Intervention] = []
var _active := PackedByteArray()
## Por ação: quem adere (máscara), eficácia do isolamento de cada um e doses fracionárias.
var _wearing: Array[PackedByteArray] = []
var _isolation := PackedFloat32Array()
var _isolated_count: int = 0
var _credit := PackedFloat64Array()
var _left := PackedInt32Array()


func _init(sim: AbmSim) -> void:
	_actions = sim.config.actions
	for arr in [source, target, isolated, _isolation]:
		arr.resize(sim.n)
	source.fill(1.0)
	target.fill(1.0)
	for a in _actions:
		_active.append(0)
		_wearing.append(PackedByteArray())
		_credit.append(0.0)
		_left.append(a.stock)


## Aplica o que vale no subpasso que começa em t e dura `step`.
func update(sim: AbmSim, t: float, step: float) -> void:
	var masks_changed := false
	var closing := false
	for k in _actions.size():
		var a := _actions[k]
		var on := a.active(t)
		if on != (_active[k] == 1):
			_active[k] = 1 if on else 0
			if a.kind == Intervention.Kind.MASK:
				masks_changed = true
				_wearing[k] = _draw_adherence(sim, a) if on else PackedByteArray()
			elif a.kind == Intervention.Kind.CLOSURE:
				closing = true
		if not on:
			continue
		match a.kind:
			Intervention.Kind.VACCINATION:
				_vaccinate(sim, k, a, t, step)
			Intervention.Kind.ISOLATION:
				_detect(sim, a, step, false)
			Intervention.Kind.CULLING:
				_detect(sim, a, step, true)
	if closing:
		_close_places(sim)
	if masks_changed:
		_apply_masks(sim)
	isolated_days += _isolated_count * step
	for mover in sim.movers:
		home_days += mover.kept_home * step


func _draw_adherence(sim: AbmSim, a: Intervention) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(sim.n)
	for i in sim.n:
		if a.targets(sim.species[i]) and sim.rng.randf() < a.coverage:
			out[i] = 1
	return out


func _apply_masks(sim: AbmSim) -> void:
	target.fill(1.0)
	for k in _actions.size():
		for i in _wearing[k].size():
			if _wearing[k][i] == 1:
				target[i] *= 1.0 - _actions[k].efficacy
	for i in sim.n:
		source[i] = target[i] * (1.0 - _isolation[i])


func _close_places(sim: AbmSim) -> void:
	var closed := PackedByteArray()
	closed.resize(WorldMap.KIND_IDS.size())
	for k in _actions.size():
		if _active[k] == 1 and _actions[k].kind == Intervention.Kind.CLOSURE:
			closed[_actions[k].place] = 1
	for mover in sim.movers:
		mover.closed = closed


## Doses para suscetíveis sorteados. Na tudo-ou-nada, cada uma protege com probabilidade ε.
func _vaccinate(sim: AbmSim, k: int, a: Intervention, t: float, step: float) -> void:
	var model := sim.rules.model
	var ti := CompiledModel.vaccine_transition(model.definition)
	if ti < 0:
		return
	_credit[k] += a.rate * minf(step, a.end() - t)
	var available := mini(int(_credit[k] + 1e-6), _left[k])
	if available <= 0:
		return
	var from := model.definition.compartment_index(model.definition.transitions[ti].from_id)
	var to := model.definition.compartment_index(model.definition.transitions[ti].to_id)
	var candidates := PackedInt32Array()
	var comps := sim.comp
	for g in sim.rules.species:
		if a.targets(g):
			var slot := model.slot(g, from)
			for i in sim.members[g]:
				if comps[i] == slot:
					candidates.append(i)
	for d in available:
		if candidates.is_empty():
			break
		var pick := sim.rng.randi_range(0, candidates.size() - 1)
		var i := candidates[pick]
		_credit[k] -= 1.0
		_left[k] -= 1
		doses += 1
		if sim.rng.randf() < model.vaccine_response(sim.species[i]):
			candidates[pick] = candidates[candidates.size() - 1]
			candidates.resize(candidates.size() - 1)
			sim._move_to(i, model.slot(sim.species[i], to), t)


func _detect(sim: AbmSim, a: Intervention, step: float, cull: bool) -> void:
	var p := 1.0 - exp(-a.rate * step)
	# Arrays locais no laço por agente: ver MovementBehavior._advance_all.
	var kappa := sim.rules.infectivity.duplicate()
	kappa.append(0.0)
	var comps := sim.comp
	var kinds := sim.species
	var held := isolated
	var allowed := PackedByteArray()
	for g in sim.rules.species:
		var pop := sim.rules.model.population
		allowed.append(1 if a.targets(g) and (not cull or pop == null or pop.cullable[g] == 1) else 0)
	var rng := sim.rng
	var found := PackedInt32Array()
	for i in comps.size():
		if kappa[comps[i]] <= 0.0 or allowed[kinds[i]] == 0 or (not cull and held[i] == 1):
			continue
		if rng.randf() < p:
			found.append(i)
	for i in found:
		if cull and sim.comp[i] >= sim.rules.slots:
			continue  # já abatido com o grupo de outro caso
		if cull:
			_cull_group(sim, i)
		else:
			isolated[i] = 1
			_isolated_count += 1
			_isolation[i] = a.efficacy
			source[i] = target[i] * (1.0 - a.efficacy)


## Abate quem mora com o caso i (baia, pasto); sem moradia, quem está ao alcance dele.
func _cull_group(sim: AbmSim, i: int) -> void:
	var g := sim.species[i]
	var homes := sim.movers[g].residences()
	var r2 := sim.config.radius * sim.config.radius
	for j in sim.members[g]:
		if sim.comp[j] >= sim.rules.slots:
			continue
		var near := homes[j] == homes[i] if not homes.is_empty() \
			else (sim.px[j] - sim.px[i]) ** 2 + (sim.py[j] - sim.py[i]) ** 2 <= r2
		if near:
			sim.remove_agent(j)
			culled += 1


## Chamado quando o agente i muda de compartimento.
func on_move(sim: AbmSim, i: int) -> void:
	if isolated[i] == 1 and (sim.comp[i] >= sim.rules.slots or sim.rules.infectivity[sim.comp[i]] <= 0.0):
		isolated[i] = 0
		_isolated_count -= 1
		_isolation[i] = 0.0
		source[i] = target[i]
