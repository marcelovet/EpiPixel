class_name AbmControl
extends RefCounted
## Medidas de controle aplicadas aos indivíduos de um `AbmSim`, a cada subpasso. Não sorteia
## nada antes da primeira medida: até lá, a rodada é idêntica à rodada sem medidas (mesma
## seed), e as duas podem ser comparadas par a par.

## Fator da infecciosidade (máscara, isolamento) e da suscetibilidade (máscara) de cada um.
var source := PackedFloat32Array()
var target := PackedFloat32Array()
## Fator dos contatos de cada espécie (medo).
var caution := PackedFloat64Array()
var isolated := PackedByteArray()
## Custos: doses, pessoas-dia isoladas, pessoas-dia em casa por fechamento, abatidos;
## e casos trazidos de fora.
var doses: int = 0
var isolated_days: float = 0.0
var home_days: float = 0.0
var culled: int = 0
var imported: int = 0
## Pessoas-dia de máscara e dias de barreira.
var mask_days: float = 0.0
var barrier_days: float = 0.0

var _actions: Array[Intervention] = []
var _active := PackedByteArray()
## Por ação: quem adere ou participa (máscara, autoisolamento, aglomeração), eficácia do isolamento de cada um e doses fracionárias.
var _wearing: Array[PackedByteArray] = []
var _isolation := PackedFloat32Array()
var _isolated_count: int = 0
var _credit := PackedFloat64Array()
var _left := PackedInt32Array()
## Medo: prevalência percebida por ação, um valor por subpasso.
var _seen: Array[PackedFloat64Array] = []
var _afraid: bool = false
var _blocked: float = 0.0
## Aglomeração em curso (−1 = nenhuma): área e a posição própria de cada participante.
var _event: int = -1
var _area := Rect2()
var _own_x := PackedFloat32Array()
var _own_y := PackedFloat32Array()
## Ações à espera do gatilho e quantos usam máscara, por ação.
var _waiting: Array[Intervention] = []
var _masked := PackedInt32Array()
var _budget: Dictionary = {}
var _home_spent: bool = false
## Por espécie, `MovementBehavior.site_kinds` (preenchido na primeira vacinação por lugar).
var _sites: Array[PackedInt32Array] = []


func _init(sim: AbmSim) -> void:
	_budget = sim.config.budget
	for arr in [source, target, isolated, _isolation]:
		arr.resize(sim.n)
	source.fill(1.0)
	target.fill(1.0)
	caution.resize(sim.rules.species)
	caution.fill(1.0)
	for a in Intervention.resolve(sim.config.actions, sim.rules.model.population):
		_append(a)


## Acrescenta uma medida com a rodada em curso (ver `AbmSim.add_action`).
func add(sim: AbmSim, a: Intervention) -> void:
	for b in Intervention.resolve([a] as Array[Intervention], sim.rules.model.population):
		_append(b)


func _append(a: Intervention) -> void:
	if a.trigger > 0:
		a = a.copy()
		a.start = INF
		_waiting.append(a)
	_actions.append(a)
	_seen.append(PackedFloat64Array())
	_afraid = _afraid or a.kind == Intervention.Kind.FEAR
	_active.append(0)
	_wearing.append(PackedByteArray())
	_masked.append(0)
	_credit.append(0.0)
	_left.append(a.stock)


## Data as ações cujo gatilho foi atingido. Só no começo de cada passo, como o `Recorder`.
func check_triggers(sim: AbmSim, t: float) -> void:
	for a in _waiting.duplicate():
		if sim.index_ids.size() + sim.ev_t.size() >= a.trigger:
			a.start = t + a.wait
			_waiting.erase(a)


## Limite de uma missão para esse custo; INF se não há.
func _limit(cost: String) -> float:
	return float(_budget.get(cost, INF))


## Aplica o que vale no subpasso que começa em t e dura `step`.
func update(sim: AbmSim, t: float, step: float) -> void:
	var masks_changed := false
	var closing := false
	var moving := false
	for k in _actions.size():
		var a := _actions[k]
		var on := a.active(t)
		if on != (_active[k] == 1):
			_active[k] = 1 if on else 0
			match a.kind:
				Intervention.Kind.MASK:
					masks_changed = true
					_wearing[k] = _draw_adherence(sim, a) if on else PackedByteArray()
				Intervention.Kind.SELF_ISOLATION:
					_wearing[k] = _draw_adherence(sim, a) if on else PackedByteArray()
				Intervention.Kind.GATHERING:
					if on:
						_wearing[k] = _draw_adherence(sim, a)
						_set_event(sim, k)
					elif _event == k:
						_set_event(sim, -1)
				Intervention.Kind.CLOSURE:
					closing = true
				Intervention.Kind.BARRIER, Intervention.Kind.TRANSIT:
					moving = true
		if not on:
			continue
		match a.kind:
			Intervention.Kind.VACCINATION:
				_vaccinate(sim, k, a, t, step)
			Intervention.Kind.ISOLATION, Intervention.Kind.SELF_ISOLATION, Intervention.Kind.CULLING:
				_detect(sim, k, a, step)
			Intervention.Kind.MASK:
				if a.fatigue > 0.0 and not masks_changed:
					_tire(sim, k, a, step)
	# Reabrir só vale no movimento seguinte: guarda o gasto máximo de dois passos, e o limite
	# nunca é passado.
	if not _home_spent and home_days + 2.0 * sim.n * step > _limit("home_days"):
		_home_spent = true
		closing = true
	if closing:
		_close_places(sim)
	if moving:
		_set_mobility(sim)
	_import(sim, t, step)
	if _afraid:
		_perceive(sim, t, step)
	if masks_changed:
		_apply_masks(sim)
	isolated_days += _isolated_count * step
	for count in _masked:
		mask_days += count * step
	if _blocked > 0.0:
		barrier_days += step
	for mover in sim.movers:
		home_days += mover.kept_home * step


func _draw_adherence(sim: AbmSim, a: Intervention) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(sim.n)
	for i in sim.n:
		if a.targets(sim.species[i]) and sim.rng.randf() < a.coverage and sim.rules.alive[sim.comp[i]] == 1:
			out[i] = 1
	return out


## Cansaço: cada um desiste da máscara à taxa 1/τ.
func _tire(sim: AbmSim, k: int, a: Intervention, step: float) -> void:
	var p := 1.0 - exp(-step / a.fatigue)
	var wearing := _wearing[k]
	var rng := sim.rng.native
	var gave_up := false
	for i in wearing.size():
		if wearing[i] == 1 and rng.randf() < p:
			wearing[i] = 0
			gave_up = true
	_wearing[k] = wearing
	if gave_up:
		_apply_masks(sim)


## Barreira e trânsito em vigor, para os comportamentos.
func _set_mobility(sim: AbmSim) -> void:
	var open_share := 1.0
	for k in _actions.size():
		if _active[k] == 1 and _actions[k].kind == Intervention.Kind.BARRIER:
			open_share *= 1.0 - _actions[k].efficacy
	_blocked = 1.0 - open_share
	for g in sim.movers.size():
		sim.movers[g].barrier = _blocked
		sim.movers[g].transit = 0.0
		for k in _actions.size():
			if _active[k] == 1 and _actions[k].kind == Intervention.Kind.TRANSIT and _actions[k].targets(g):
				sim.movers[g].transit += _actions[k].rate


## Viajantes: chegadas de Poisson, menos as que a barreira impede. Cada uma toma o lugar de
## um indivíduo sorteado e vira caso conforme o risco dele: 1 se suscetível, 1 − ε se vacinado
## (leaky), 0 se imune.
func _import(sim: AbmSim, t: float, step: float) -> void:
	var model := sim.rules.model
	for k in _actions.size():
		var a := _actions[k]
		if _active[k] == 0 or a.kind != Intervention.Kind.TRAVELLERS:
			continue
		var rate := a.rate * (1.0 - _blocked)
		var at := sim.rng.exponential(rate)
		while at < step:
			var i := sim.rng.randi_range(0, sim.n - 1)
			if a.species >= 0:
				i = sim.members[a.species][sim.rng.randi_range(0, sim.members[a.species].size() - 1)]
			var g := sim.species[i]
			for ti in model.definition.transitions.size():
				var way := model.definition.transitions[ti]
				var risk := model.relative_risk(g, ti)
				if risk <= 0.0 or sim.comp[i] != model.slot(g, model.definition.compartment_index(way.from_id)):
					continue
				if risk >= 1.0 or sim.rng.randf() < risk:
					imported += 1
					sim.import_case(i, model.slot(g, model.definition.compartment_index(way.to_id)), t)
				break
			at += sim.rng.exponential(rate)


## Medo: registra a prevalência e aplica a de `lag` dias atrás aos contatos.
func _perceive(sim: AbmSim, t: float, step: float) -> void:
	caution.fill(1.0)
	var rules := sim.rules
	for k in _actions.size():
		var a := _actions[k]
		if a.kind != Intervention.Kind.FEAR:
			continue
		var infectious := 0.0
		var alive := 0.0
		for s in rules.slots:
			var c := rules.model.definition.compartments[s % rules.compartments]
			if a.targets(s / rules.compartments):
				alive += sim.counts[s] if c.alive else 0
				infectious += sim.counts[s] if c.is_infectious() else 0
		_seen[k].append(infectious / alive if alive > 0.0 else 0.0)
		var past := _seen[k].size() - 1 - roundi(a.lag / step)
		if past >= 0 and a.active(t):
			for g in rules.species:
				if a.targets(g):
					caution[g] *= a.fear_factor(_seen[k][past])


func _set_event(sim: AbmSim, k: int) -> void:
	before_move(sim)
	_event = k
	if k < 0:
		return
	var a := _actions[k]
	var g := maxi(0, a.species)
	var size := maxf(1.0, a.coverage * sim.rules.species_agents[g])
	var side := GatheringArea.side_for(sim.config, a.rate * sim.c_bar[g * sim.rules.species + g] / size)
	_area = Rect2(GatheringArea.center(sim.config, a.place, side) - Vector2(side, side) / 2.0, Vector2(side, side))
	_own_x = sim.px.duplicate()
	_own_y = sim.py.duplicate()


## Fora da aglomeração, cada participante continua de onde estaria.
func before_move(sim: AbmSim) -> void:
	if _event < 0:
		return
	var went := _wearing[_event]
	var xs := sim.px
	var ys := sim.py
	for i in went.size():
		if went[i] == 1:
			xs[i] = _own_x[i]
			ys[i] = _own_y[i]
	sim.px = xs
	sim.py = ys


func after_move(sim: AbmSim) -> void:
	if _event < 0:
		return
	var went := _wearing[_event]
	_own_x = sim.px.duplicate()
	_own_y = sim.py.duplicate()
	var xs := sim.px
	var ys := sim.py
	var rng := sim.rng.native
	for i in went.size():
		if went[i] == 1:
			xs[i] = _area.position.x + rng.randf() * _area.size.x
			ys[i] = _area.position.y + rng.randf() * _area.size.y
	sim.px = xs
	sim.py = ys


func _apply_masks(sim: AbmSim) -> void:
	target.fill(1.0)
	for k in _actions.size():
		if _actions[k].kind != Intervention.Kind.MASK:
			continue
		_masked[k] = _wearing[k].count(1)
		for i in _wearing[k].size():
			if _wearing[k][i] == 1:
				target[i] *= 1.0 - _actions[k].efficacy
	for i in sim.n:
		source[i] = target[i] * (1.0 - _isolation[i])


func _close_places(sim: AbmSim) -> void:
	var closed := PackedByteArray()
	closed.resize(WorldMap.KIND_IDS.size())
	for k in _actions.size():
		if _active[k] == 1 and _actions[k].kind == Intervention.Kind.CLOSURE and not _home_spent:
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
	if _budget.has("doses"):
		available = mini(available, int(_budget["doses"]) - doses)
	if available <= 0:
		return
	var from := model.definition.compartment_index(model.definition.transitions[ti].from_id)
	var to := model.definition.compartment_index(model.definition.transitions[ti].to_id)
	var candidates := PackedInt32Array()
	var comps := sim.comp
	if a.site >= 0 and _sites.is_empty():
		for mover in sim.movers:
			_sites.append(mover.site_kinds(sim))
	# Onde ninguém tem rotina, não há lugar a escolher.
	var by_site := a.site >= 0 and _sites.any(func(s: PackedInt32Array) -> bool: return not s.is_empty())
	for g in sim.rules.species:
		if a.targets(g):
			if by_site and _sites[g].is_empty():
				continue
			var slot := model.slot(g, from)
			for i in sim.members[g]:
				if comps[i] == slot and (not by_site or _sites[g][i] == a.site):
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


func _detect(sim: AbmSim, action: int, a: Intervention, step: float) -> void:
	var cull := a.kind == Intervention.Kind.CULLING
	var willing := _wearing[action]
	var p := 1.0 - exp(-a.rate * step)
	# Arrays locais no laço por agente: ver MovementBehavior._advance_all.
	var kappa := sim.rules.infectivity.duplicate()
	kappa.append(0.0)
	var comps := sim.comp
	var kinds := sim.species
	var held := isolated
	var allowed := PackedByteArray()
	for g in sim.rules.species:
		allowed.append(1 if a.targets(g) else 0)
	var rng := sim.rng.native
	var found := PackedInt32Array()
	for i in comps.size():
		if kappa[comps[i]] <= 0.0 or allowed[kinds[i]] == 0 or (not cull and held[i] == 1) \
				or (not willing.is_empty() and willing[i] == 0):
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
			var mover := sim.movers[sim.species[i]]
			var at_home := a.kind == Intervention.Kind.SELF_ISOLATION and mover.can_stay_home()
			if at_home:
				if mover.held.is_empty():
					mover.held.resize(sim.n)
				mover.held[i] = 1
			_isolation[i] = 0.0 if at_home else a.efficacy
			source[i] = target[i] * (1.0 - _isolation[i])


## Abate quem mora com o caso i (baia, pasto); sem moradia, quem está ao alcance dele.
func _cull_group(sim: AbmSim, i: int) -> void:
	var g := sim.species[i]
	var homes := sim.movers[g].residences()
	var r2 := sim.config.radius * sim.config.radius
	for j in sim.members[g]:
		if sim.comp[j] >= sim.rules.slots or sim.rules.alive[sim.comp[j]] == 0:
			continue
		var near := homes[j] == homes[i] if not homes.is_empty() \
			else (sim.px[j] - sim.px[i]) ** 2 + (sim.py[j] - sim.py[i]) ** 2 <= r2
		if near and culled < _limit("culled"):
			sim.remove_agent(j)
			culled += 1


## Chamado quando o agente i muda de compartimento.
func on_move(sim: AbmSim, i: int) -> void:
	if sim.rules.alive[sim.comp[i]] == 0:
		for k in _masked.size():
			if _actions[k].kind == Intervention.Kind.MASK and not _wearing[k].is_empty() and _wearing[k][i] == 1:
				_wearing[k][i] = 0
				_masked[k] -= 1
	if isolated[i] == 1 and (sim.comp[i] >= sim.rules.slots or sim.rules.infectivity[sim.comp[i]] <= 0.0):
		isolated[i] = 0
		_isolated_count -= 1
		_isolation[i] = 0.0
		if not sim.movers[sim.species[i]].held.is_empty():
			sim.movers[sim.species[i]].held[i] = 0
		source[i] = target[i]
