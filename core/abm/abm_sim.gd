class_name AbmSim
extends RefCounted
## Simulação baseada em agentes de um modelo compartimental (ver docs/EQUACOES.md,
## seções 6 e 8). Estrutura de arrays, passo fixo Δt, de t a t + Δt:
##   1. meia infecção com a pressão medida em t;
##   2. movimento, pelo `MovementBehavior` do perfil de cada espécie;
##   3. relógios vencidos até t + Δt (tempo sorteado na entrada do compartimento);
##   4. pressão local em t + Δt, por espécie-fonte h: p_{i,h} = Σ_{j∈h} κⱼ·νⱼ·w(dᵢⱼ)
##      (hash espacial);
##   5. meia infecção com essa pressão.
## Meia infecção: P = 1 − exp(−Σ_h Σ_t b_{t,gh}·p_{i,h}·Δt/2) e atribuição do infectante.
## Cada pressão vale para o intervalo centrado no instante em que foi medida, e quem se
## infectou nesse intervalo entra na medida seguinte com peso FRESH_WEIGHT. Com uma só
## infecção por passo, cada geração atrasaria Δt/2 e o pico cairia com as taxas (§6.1).
## Com taxas altas ou Δt grande, o passo é dividido em `substeps` iguais (`sub_dt`), e
## a sequência acima vale para cada um; só o fim do passo é registrado.
## `comp[i]` guarda o slot (espécie g, compartimento c → g·C + c).

## Janela da incidência registrada (novas infecções por dia, média móvel).
const INCIDENCE_WINDOW := 1.0
## Peso de um recém-infectado já infeccioso na sua primeira medida de pressão: o passo
## inteiro mais o meio passo desde a infecção, em que ainda não contava.
const FRESH_WEIGHT := 1.5
## Máximo de (taxa mais rápida)·sub_dt. O erro do esquema é quadrático: com este limite, o pico fica a
## no máximo 0,3% do esperado na varredura da faixa dos controles (§6.1).
const MAX_RATE_STEP := 0.05

## Como terminou uma infecção.
enum CaseEnd { ONGOING, RECOVERED, DEATH, CULLED, DISEASE_DEATH }

var rules: AbmRules
var config: AbmConfig
var dt: float
var t_max: float
## c̄_gh (G×G, por linhas): média de Σ_{j∈h} w(dᵢⱼ) para i da espécie g (calibração).
var c_bar := PackedFloat64Array()
var rng: Rng
var t: float = 0.0
## Tempo (dias) no início do próximo movimento; a hora do dia é a sua parte fracionária.
var move_clock: float = 0.0
var steps_done: int = 0
var substeps: int = 1
## Duração de um subpasso (dias).
var sub_dt: float = 0.0
var _substep_done: int = 0
var total_steps: int = 0
## Sem infectados, não move os agentes (posições deixam de importar). Para réplicas.
var idle_skip: bool = false
## Se > 0, para ao atingir esse número de infecções ou ao extinguir a infecção.
var stop_cumulative: int = 0
var cancel: AbmCancel = null
var recorder: Recorder

var n: int = 0
var px := PackedFloat32Array()
var py := PackedFloat32Array()
var prev_x := PackedFloat32Array()
var prev_y := PackedFloat32Array()
var heading := PackedFloat32Array()
## Comprimento restante do voo de Lévy em curso (tiles).
var flight_left := PackedFloat32Array()
## Espécie de cada agente (fixa) e infecciosidade individual ν (média 1).
var species := PackedInt32Array()
var nu := PackedFloat32Array()
var comp := PackedInt32Array()
var exit_time := PackedFloat64Array()
var exit_dest := PackedInt32Array()
## Identidade do indivíduo (muda quando o agente morre e renasce).
var agent_id := PackedInt32Array()
var next_id: int = 0
var counts := PackedInt32Array()
## Ids dos infectados em t = 0 (casos iniciais; raízes da árvore de transmissão).
var index_ids := PackedInt32Array()

## Eventos de infecção: tempo, infectado, infectante (ids), local, espécie do
## infectado e espécie-fonte (infectante e fonte −1: caso trazido de fora).
var ev_t := PackedFloat64Array()
var ev_infectee := PackedInt32Array()
var ev_infector := PackedInt32Array()
var ev_x := PackedFloat32Array()
var ev_y := PackedFloat32Array()
var ev_species := PackedInt32Array()
var ev_source_species := PackedInt32Array()
## Uma linha por infecção: os casos iniciais e, depois deles, os eventos, na mesma ordem.
## Indivíduo, tempo, começo da fase infecciosa e fim (NAN = ainda não), linha da infecção de
## quem transmitiu (−1 = inicial ou de fora), zona onde mora (−1 = nenhuma) e posição.
var case_agent := PackedInt32Array()
var case_species := PackedInt32Array()
var case_t := PackedFloat64Array()
var case_onset := PackedFloat64Array()
var case_end := PackedFloat64Array()
var case_reason := PackedByteArray()
var case_source := PackedInt32Array()
var case_home := PackedInt32Array()
var case_x := PackedFloat32Array()
var case_y := PackedFloat32Array()
## Por agente: linha da infecção em curso (−1 = nenhuma).
var _case := PackedInt32Array()

## Por espécie: agentes, movimento e modificador de contato.
var members: Array[PackedInt32Array] = []
var movers: Array[MovementBehavior] = []
var _modifiers: Array[ContactModifier] = []
## Por slot: taxas b [k·G + h]; por slot e espécie-fonte: Σ_k b ([s·G + h]).
var _rate: Array[PackedFloat64Array] = []
var _contact_total := PackedFloat64Array()
## Por slot: 1 se há saída por contato com taxa > 0 (recebe pressão).
var _receives := PackedByteArray()
var _species_count: int = 1
var _hash: SpatialHash
var _pressure := PackedFloat64Array()
## Há infecciosos na última medida de pressão (−1 = ainda não medida).
var _pressure_state: int = -1
## Por agente, na última medida: κ·ν (com FRESH_WEIGHT); e 1 se infectado depois dela.
var _strength := PackedFloat64Array()
var _fresh := PackedByteArray()
## Por espécie-fonte: peso extra dos contatos quando há mortos (vazio = sem correção).
var _thinning := PackedFloat64Array()
## Medidas de controle (null = nenhuma).
var control: AbmControl = null
var _stride: int = 1
var _window_start: int = 0
var _next_clock: float = INF


func _init(abm_rules: AbmRules, abm_config: AbmConfig, step: float, horizon: float, seed: int, contacts: PackedFloat64Array) -> void:
	rules = abm_rules
	config = abm_config
	dt = step
	t_max = horizon
	c_bar = contacts
	rng = Rng.new(seed)
	recorder = Recorder.new(rules.slots)
	if rules.error != "" or dt <= 0.0 or t_max <= 0.0:
		return
	n = rules.n_agents
	_species_count = rules.species
	c_bar.resize(_species_count * _species_count)
	total_steps = int(ceil(t_max / dt - 1e-9))
	_stride = Recorder.stride_for(total_steps, OdeRK4.MAX_POINTS)
	_setup_rates()
	_hash = SpatialHash.new(config.world_w, config.world_h, config.radius)
	for arr in [px, py, heading, flight_left, nu, species, comp, exit_time, exit_dest, agent_id]:
		arr.resize(n)
	_pressure.resize(n * _species_count)
	_strength.resize(n)
	_fresh.resize(n)
	for g in _species_count:
		members.append(PackedInt32Array())
		movers.append(MovementBehavior.for_profile(config.profile(g), config.map))
		_modifiers.append(ContactModifier.for_profile(config.profile(g)))
	substeps = maxi(1, ceili(_fastest_rate() * dt / MAX_RATE_STEP - 1e-9))
	for mover in movers:
		substeps = maxi(substeps, ceili(dt / mover.max_step() - 1e-9))
	sub_dt = dt / substeps
	counts = rules.initial_counts()
	var i := 0
	for s in counts.size():
		for k in counts[s]:
			comp[i] = s
			species[i] = s / rules.compartments
			members[species[i]].append(i)
			i += 1
	for g in _species_count:
		movers[g].barrier = config.barrier
		movers[g].prepare(self, g)
	for a in n:
		px[a] = rng.randf() * config.world_w
		py[a] = rng.randf() * config.world_h
		heading[a] = rng.randf() * TAU
		movers[species[a]].reset_agent(self, a)
		nu[a] = _modifiers[species[a]].sample(rng)
		agent_id[a] = a
		_sample_clock(a, comp[a], 0.0)
		if rules.infected[comp[a]] == 1:
			index_ids.append(a)
	next_id = n
	# Slot extra, depois dos demais: agentes retirados (abate).
	counts.append(0)
	_receives.append(0)
	if not config.actions.is_empty():
		control = AbmControl.new(self)
	_settle()
	_case.resize(n)
	_case.fill(-1)
	for a in index_ids:
		_open_case(a, 0.0, -1)
		if rules.infectivity[comp[a]] > 0.0:
			case_onset[-1] = 0.0
	prev_x = px.duplicate()
	prev_y = py.duplicate()
	_record()


## Acrescenta uma medida com a rodada em curso. Nada é sorteado antes de uma medida começar:
## o resultado é o de uma rodada que já nascesse com ela. Não serve para eventos nem para o
## medo, que dependem do que veio antes.
func add_action(a: Intervention) -> void:
	config.actions.append(a)
	if control == null:
		control = AbmControl.new(self)
	else:
		control.add(self, a)


## Movimento sem infecção antes de t = 0, para comportamentos que levam tempo a se formar.
func _settle() -> void:
	var days := 0
	for mover in movers:
		days = maxi(days, mover.settle_days())
	var step := 0.1
	for k in roundi(days / step):
		move_clock = k * step
		move_agents(step)
	move_clock = 0.0


func _setup_rates() -> void:
	var g_count := _species_count
	var beta_c := -log(1.0 - clampf(config.p_contact, 0.0, 0.999999))
	_contact_total.resize(rules.slots * g_count)
	for s in rules.slots:
		var g := s / rules.compartments
		var rates := PackedFloat64Array()
		for k in rules.contact_dest[s].size():
			for h in g_count:
				var b := 0.0
				if config.calibrated:
					var cb := c_bar[g * g_count + h]
					if cb > 0.0:
						b = rules.contact_rate[s][k * g_count + h] * rules.c_factor[h] / cb
				else:
					b = rules.contact_unit_rate[s][k] * beta_c * rules.contact_shape[s][k * g_count + h]
				rates.append(b)
				_contact_total[s * g_count + h] += b
		_rate.append(rates)
		var receives := 0
		for h in g_count:
			if _contact_total[s * g_count + h] > 0.0:
				receives = 1
		_receives.append(receives)


## Maior taxa média de saída de um slot: relógio (média do período, não a de cada estágio
## Erlang) ou força de infecção com todos infecciosos (β equivalente × κ).
func _fastest_rate() -> float:
	var out := 0.0
	for s in rules.slots:
		for rate in rules.clock_rate[s]:
			out = maxf(out, rate)
		var g := s / rules.compartments
		var force := 0.0
		for source in _species_count:
			var kappa := 0.0
			for c in rules.compartments:
				kappa = maxf(kappa, rules.infectivity[source * rules.compartments + c])
			force += _contact_total[s * _species_count + source] * c_bar[g * _species_count + source] * kappa
		out = maxf(out, force)
	return out


## Maior probabilidade de infecção por um único contato em meio subpasso. Se for alta, o ABM
## não entrega a força de infecção pedida: com 0,2, faltam ~10%; com 0,5, ~28%.
func contact_saturation() -> float:
	var top := 0.0
	for s in rules.slots:
		for source in _species_count:
			var kappa := 0.0
			for c in rules.compartments:
				kappa = maxf(kappa, rules.infectivity[source * rules.compartments + c])
			top = maxf(top, _contact_total[s * _species_count + source] * kappa)
	return 1.0 - exp(-top * 0.5 * sub_dt)


## Taxa por contato b (por dia, por unidade de pressão) da k-ésima saída por contato
## do slot s, com fonte na espécie h.
func per_contact_rate(s: int, k: int, h: int = 0) -> float:
	return _rate[s][k * _species_count + h]


## β equivalente da EDO para o par (g, h): o próprio β_gh no modo calibrado;
## β_c·(β_gh/β_max)·c̄_gh/C_h no modo livre (com uma espécie, β_c·c̄/C).
func implied_beta(g: int = 0, h: int = 0) -> float:
	var model := rules.model
	if config.calibrated:
		if model.population != null:
			return model.population.beta(g, h)
		var beta_id := Population.transmission_parameter(model.definition)
		return float(model.group_vars(g).get(beta_id, 0.0))
	var shape := 1.0
	if model.population != null:
		var top := model.population.beta_max()
		shape = model.population.beta(g, h) / top if top > 0.0 else 0.0
	var beta_c := -log(1.0 - clampf(config.p_contact, 0.0, 0.999999))
	return beta_c * shape * c_bar[g * _species_count + h] / rules.c_factor[h]


func done() -> bool:
	if steps_done >= total_steps:
		return true
	if cancel != null and cancel.cancelled:
		return true
	if stop_cumulative > 0 and (ev_t.size() >= stop_cumulative or not rules.has_infection(counts)):
		return true
	return false


func run() -> void:
	while not done():
		step()


## Um passo de duração dt (todos os subpassos).
func step() -> void:
	if done():
		return
	substep()
	finish_step()


## Completa o passo em curso, se houver: as decisões de uma missão são tomadas entre passos.
func finish_step() -> void:
	while _substep_done > 0:
		substep()


## Um subpasso; o último de cada passo registra.
func substep() -> void:
	if _substep_done == 0 and done():
		return
	var t_next := steps_done * dt + (_substep_done + 1) * sub_dt
	if control != null:
		if _substep_done == 0:
			control.check_triggers(self, t)
		control.update(self, t, sub_dt)
	if _pressure_state < 0:
		_measure_pressure()
	_infect_half_step(t)
	# Cópia explícita: atribuir um Packed*Array só cria outra referência ao mesmo array.
	prev_x = px.duplicate()
	prev_y = py.duplicate()
	if not idle_skip or rules.has_infection(counts):
		move_clock = t_next - sub_dt
		if control != null:
			control.before_move(self)
		move_agents(sub_dt)
		if control != null:
			control.after_move(self)
		if rules.lethal:
			_keep_dead_still()
	if _next_clock < t_next:
		var next_clock := INF
		for i in n:
			while exit_time[i] < t_next:
				_move_to(i, exit_dest[i], exit_time[i])
			if exit_time[i] < next_clock:
				next_clock = exit_time[i]
		_next_clock = next_clock
	_measure_pressure()
	_infect_half_step(t_next)
	_substep_done += 1
	if _substep_done < substeps:
		t = t_next
		return
	_substep_done = 0
	steps_done += 1
	t = steps_done * dt
	if steps_done % _stride == 0 or steps_done == total_steps or done():
		_record()


func move_agents(duration: float) -> void:
	for g in _species_count:
		movers[g].move(self, members[g], duration)
	move_clock += duration


## Quem morreu da doença fica onde estava.
func _keep_dead_still() -> void:
	var xs := px
	var ys := py
	var alive := rules.alive
	var comps := comp
	for i in n:
		if alive[comps[i]] == 0:
			xs[i] = prev_x[i]
			ys[i] = prev_y[i]
	px = xs
	py = ys


func rebuild_hash() -> void:
	_hash.build(px, py)


## Σⱼ w(dᵢⱼ) sobre os outros agentes de cada espécie (contatos ponderados de i; usa
## o hash atual).
func contact_sums(i: int) -> PackedFloat64Array:
	var out := PackedFloat64Array()
	out.resize(_species_count)
	for j in _hash.query(px[i], py[i], config.radius, px, py):
		if j != i:
			out[species[j]] += config.weight(Vector2(px[j] - px[i], py[j] - py[i]).length())
	return out


## Soma a out[i·G + h] os contatos ponderados de cada agente i com a espécie h (usa o hash
## atual). Equivale a `contact_sums` para todos os agentes, num laço só.
func add_contacts(out: PackedFloat64Array) -> void:
	var g_count := _species_count
	var starts := _hash.cell_start
	var items := _hash.cell_items
	var cols := _hash.cols
	var rows := _hash.rows
	var cs := _hash.cell_size
	var r := config.radius
	var r2 := r * r
	var step_kernel := config.kernel == AbmConfig.Kernel.STEP
	var xs := px
	var ys := py
	var kinds := species
	for i in n:
		var x := xs[i]
		var y := ys[i]
		var base := i * g_count
		for cy in range(clampi(int((y - r) / cs), 0, rows - 1), clampi(int((y + r) / cs), 0, rows - 1) + 1):
			for cx in range(clampi(int((x - r) / cs), 0, cols - 1), clampi(int((x + r) / cs), 0, cols - 1) + 1):
				var c := cy * cols + cx
				for k in range(starts[c], starts[c + 1]):
					var j := items[k]
					if j == i:
						continue
					var dx := xs[j] - x
					var dy := ys[j] - y
					var d2 := dx * dx + dy * dy
					if d2 <= r2:
						out[base + kinds[j]] += 1.0 if step_kernel else 1.0 - sqrt(d2) / r


func _measure_pressure() -> void:
	_pressure_state = 0
	for s in rules.slots:
		if rules.infectivity[s] > 0.0 and counts[s] > 0:
			_pressure_state = 1
	if _pressure_state == 1:
		# No modo livre, os contatos são os do mapa; por densidade, menos vivos são menos contatos.
		if rules.lethal and config.calibrated and not rules.model.density:
			_thinning = rules.thinning(counts)
		_compute_pressure()


## Infecções de meio passo com a última pressão medida, datadas em `time` (o instante da
## medida).
func _infect_half_step(time: float) -> void:
	if _pressure_state != 1:
		return
	var g_count := _species_count
	var half := 0.5 * sub_dt
	# Arrays locais no laço por agente: ver MovementBehavior._advance_all.
	var controlled := control != null
	var reach := control.target if controlled else PackedFloat32Array()
	var caution := control.caution if controlled else PackedFloat64Array()
	var native := rng.native
	var receives := _receives
	var totals := _contact_total
	var pressure := _pressure
	var comps := comp
	for i in n:
		if receives[comps[i]] == 0:
			continue
		var hazard := 0.0
		var base := comps[i] * g_count
		var pi := i * g_count
		for h in g_count:
			hazard += totals[base + h] * pressure[pi + h]
		var reduced := hazard
		if controlled:
			reduced *= reach[i] * caution[species[i]]
		if reduced > 0.0 and native.randf() < 1.0 - exp(-reduced * half):
			_infect(i, time, hazard)


func _compute_pressure() -> void:
	_hash.build(px, py)
	_pressure.fill(0.0)
	var g_count := _species_count
	var starts := _hash.cell_start
	var items := _hash.cell_items
	var cols := _hash.cols
	var rows := _hash.rows
	var cs := _hash.cell_size
	var r := config.radius
	var r2 := r * r
	var step_kernel := config.kernel == AbmConfig.Kernel.STEP
	var kappa := rules.infectivity.duplicate()
	kappa.append(0.0)
	var factors := control.source if control != null else PackedFloat32Array()
	var xs := px
	var ys := py
	# Arrays locais no laço por agente: ver MovementBehavior._advance_all.
	var comps := comp
	var kinds := species
	var own := nu
	var fresh := _fresh
	var strength := _strength
	var pressure := _pressure
	var receives := _receives
	var controlled := control != null
	var thinning := _thinning
	var thinned := not thinning.is_empty()
	for j in n:
		var kj := kappa[comps[j]] * own[j]
		if thinned:
			kj *= thinning[kinds[j]]
		if controlled:
			kj *= factors[j]
		if fresh[j] == 1:
			kj *= FRESH_WEIGHT
			fresh[j] = 0
		strength[j] = kj
		if kj <= 0.0:
			continue
		var hj := kinds[j]
		var x := xs[j]
		var y := ys[j]
		var cx0 := clampi(int((x - r) / cs), 0, cols - 1)
		var cx1 := clampi(int((x + r) / cs), 0, cols - 1)
		var cy0 := clampi(int((y - r) / cs), 0, rows - 1)
		var cy1 := clampi(int((y + r) / cs), 0, rows - 1)
		for cy in range(cy0, cy1 + 1):
			for cx in range(cx0, cx1 + 1):
				var c := cy * cols + cx
				for k in range(starts[c], starts[c + 1]):
					var i := items[k]
					if i == j or receives[comps[i]] == 0:
						continue
					var dx := xs[i] - x
					var dy := ys[i] - y
					var d2 := dx * dx + dy * dy
					if d2 > r2:
						continue
					pressure[i * g_count + hj] += kj if step_kernel else kj * (1.0 - sqrt(d2) / r)
	_fresh = fresh
	_strength = strength
	_pressure = pressure


## Infecção de i: saída por contato k e espécie-fonte h sorteadas com probabilidade
## proporcional a b_{k,gh}·p_{i,h} (`hazard` = soma de todas).
func _infect(i: int, time: float, hazard: float) -> void:
	var s := comp[i]
	var rates := _rate[s]
	var g_count := _species_count
	var pick := 0
	if rates.size() > 1:
		var u := rng.randf() * hazard
		while pick < rates.size() - 1:
			var part := rates[pick] * _pressure[i * g_count + pick % g_count]
			if u < part:
				break
			u -= part
			pick += 1
		while pick > 0 and rates[pick] * _pressure[i * g_count + pick % g_count] <= 0.0:
			pick -= 1
	var h := pick % g_count
	var source := _pick_infector(i, h)
	ev_t.append(time)
	ev_infectee.append(agent_id[i])
	ev_infector.append(agent_id[source] if source >= 0 else -1)
	ev_x.append(px[i])
	ev_y.append(py[i])
	ev_species.append(species[i])
	ev_source_species.append(h)
	_open_case(i, time, _case[source] if source >= 0 else -1)
	_move_to(i, rules.contact_dest[s][pick / g_count], time)
	_fresh[i] = 1 if rules.infectivity[comp[i]] > 0.0 else 0


## Infecção trazida de fora (viajante): um caso sem infectante local.
func import_case(i: int, dest: int, time: float) -> void:
	ev_t.append(time)
	ev_infectee.append(agent_id[i])
	ev_infector.append(-1)
	ev_x.append(px[i])
	ev_y.append(py[i])
	ev_species.append(species[i])
	ev_source_species.append(-1)
	_open_case(i, time, -1)
	_move_to(i, dest, time)
	_fresh[i] = 1 if rules.infectivity[comp[i]] > 0.0 else 0


## Sorteia o infectante entre os vizinhos infecciosos da espécie h na última medida de
## pressão, com probabilidade proporcional à contribuição de cada um. Ninguém se move,
## sai do compartimento por relógio ou morre entre a medida e o sorteio.
func _pick_infector(i: int, h: int) -> int:
	var near := _hash.query(px[i], py[i], config.radius, px, py)
	var weights := PackedFloat64Array()
	var total := 0.0
	for j in near:
		var w := 0.0
		if j != i and species[j] == h and _strength[j] > 0.0:
			var d := Vector2(px[j] - px[i], py[j] - py[i]).length()
			w = _strength[j] * config.weight(d)
		weights.append(w)
		total += w
	if total <= 0.0:
		return -1
	var u := rng.randf() * total
	for k in near.size():
		u -= weights[k]
		if u < 0.0 and weights[k] > 0.0:
			return near[k]
	for k in range(near.size() - 1, -1, -1):
		if weights[k] > 0.0:
			return near[k]
	return -1


func _open_case(i: int, time: float, source: int) -> void:
	_case[i] = case_agent.size()
	case_agent.append(agent_id[i])
	case_species.append(species[i])
	case_t.append(time)
	case_onset.append(NAN)
	case_end.append(NAN)
	case_reason.append(CaseEnd.ONGOING)
	case_source.append(source)
	var homes := movers[species[i]].residences()
	case_home.append(homes[i] if not homes.is_empty() else -1)
	case_x.append(px[i])
	case_y.append(py[i])


## Atualiza a infecção em curso de i, que passa ao slot `dest` (ou morre).
func _follow_case(i: int, dest: int, time: float) -> void:
	var row := _case[i]
	if row < 0:
		return
	if dest == AbmRules.DEATH:
		_close_case(i, time, CaseEnd.DEATH)
	elif rules.infected[dest] == 0:
		_close_case(i, time, CaseEnd.RECOVERED if rules.alive[dest] == 1 else CaseEnd.DISEASE_DEATH)
	elif is_nan(case_onset[row]) and rules.infectivity[dest] > 0.0:
		case_onset[row] = time


func _close_case(i: int, time: float, reason: CaseEnd) -> void:
	case_end[_case[i]] = time
	case_reason[_case[i]] = reason
	# O abatido ainda pode ser sorteado como infectante, pela última medida de pressão.
	if reason != CaseEnd.CULLED:
		_case[i] = -1


func _move_to(i: int, dest: int, time: float) -> void:
	_follow_case(i, dest, time)
	counts[comp[i]] -= 1
	if dest == AbmRules.DEATH:
		dest = rules.birth_slot(species[i])
		agent_id[i] = next_id
		next_id += 1
		px[i] = rng.randf() * config.world_w
		py[i] = rng.randf() * config.world_h
		heading[i] = rng.randf() * TAU
		movers[species[i]].reset_agent(self, i)
		prev_x[i] = px[i]
		prev_y[i] = py[i]
		nu[i] = _modifiers[species[i]].sample(rng)
	comp[i] = dest
	counts[dest] += 1
	_sample_clock(i, dest, time)
	if control != null:
		control.on_move(self, i)


## Retira o agente da população (abate): não se infecta, não transmite e não é reposto.
func remove_agent(i: int) -> void:
	counts[comp[i]] -= 1
	comp[i] = rules.slots
	counts[rules.slots] += 1
	exit_time[i] = INF
	if _case[i] >= 0:
		_close_case(i, t, CaseEnd.CULLED)
	if control != null:
		control.on_move(self, i)


## Relógio de saída sorteado na entrada: o menor entre as saídas espontâneas
## (exponencial ou Erlang k), equivalente à cadeia linear da EDO.
func _sample_clock(i: int, ci: int, time: float) -> void:
	var best := INF
	var dest := -1
	var dests := rules.clock_dest[ci]
	for k in dests.size():
		var kk := rules.clock_k[ci][k]
		var rate := rules.clock_rate[ci][k]
		var tau := rng.exponential(rate) if kk == 1 else rng.erlang(rate, kk)
		if tau < best:
			best = tau
			dest = dests[k]
	exit_time[i] = time + best
	exit_dest[i] = dest
	if exit_time[i] < _next_clock:
		_next_clock = exit_time[i]


func _record() -> void:
	var totals := PackedFloat64Array()
	for s in rules.slots:
		totals.append(counts[s])
	var cutoff := t - INCIDENCE_WINDOW
	while _window_start < ev_t.size() and ev_t[_window_start] <= cutoff:
		_window_start += 1
	var span := minf(INCIDENCE_WINDOW, t)
	var incidence := float(ev_t.size() - _window_start) / span if span > 0.0 else 0.0
	recorder.record_values(t, totals, incidence, float(ev_t.size()))
