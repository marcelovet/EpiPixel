class_name AbmSim
extends RefCounted
## Simulação baseada em agentes de um modelo compartimental (ver docs/EQUACOES.md,
## seção "ABM"). Estrutura de arrays, passo fixo Δt:
##   1. movimento (passeio aleatório correlacionado ou mistura homogênea);
##   2. pressão local pᵢ = Σⱼ κⱼ·w(dᵢⱼ) sobre os vizinhos de cada infeccioso (hash espacial);
##   3. relógios vencidos (tempo sorteado na entrada do compartimento);
##   4. infecção com P = 1 − exp(−Σ_t b_t·pᵢ·Δt) e atribuição do infectante.
## O passo 2 usa o estado do início do passo (atualização síncrona).

## Janela da incidência registrada (novas infecções por dia, média móvel).
const INCIDENCE_WINDOW := 1.0

var rules: AbmRules
var config: AbmConfig
var dt: float
var t_max: float
## c̄: média de Σⱼ w(dᵢⱼ) por agente, medida na calibração.
var contacts_mean: float
var rng: Rng
var t: float = 0.0
var steps_done: int = 0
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
var comp := PackedInt32Array()
var exit_time := PackedFloat64Array()
var exit_dest := PackedInt32Array()
## Identidade do indivíduo (muda quando o agente morre e renasce).
var agent_id := PackedInt32Array()
var next_id: int = 0
var counts := PackedInt32Array()
## Ids dos infectados em t = 0 (casos iniciais; raízes da árvore de transmissão).
var index_ids := PackedInt32Array()

## Eventos de infecção: tempo, infectado, infectante (ids) e local.
var ev_t := PackedFloat64Array()
var ev_infectee := PackedInt32Array()
var ev_infector := PackedInt32Array()
var ev_x := PackedFloat32Array()
var ev_y := PackedFloat32Array()

var _rate: Array[PackedFloat64Array] = []
var _contact_total := PackedFloat64Array()
var _hash: SpatialHash
var _pressure := PackedFloat64Array()
var _comp_start := PackedInt32Array()
var _id_start := PackedInt32Array()
var _stride: int = 1
var _window_start: int = 0
var _next_clock: float = INF


func _init(abm_rules: AbmRules, abm_config: AbmConfig, step: float, horizon: float, seed: int, c_bar: float) -> void:
	rules = abm_rules
	config = abm_config
	dt = step
	t_max = horizon
	contacts_mean = c_bar
	rng = Rng.new(seed)
	recorder = Recorder.new(rules.compartments)
	if rules.error != "" or dt <= 0.0 or t_max <= 0.0:
		return
	n = rules.n_agents
	total_steps = int(ceil(t_max / dt - 1e-9))
	_stride = Recorder.stride_for(total_steps, OdeRK4.MAX_POINTS)
	_setup_rates()
	_hash = SpatialHash.new(config.world_w, config.world_h, config.radius)
	for arr in [px, py, heading, comp, exit_time, exit_dest, agent_id, _pressure]:
		arr.resize(n)
	counts = rules.initial_counts()
	var i := 0
	for ci in counts.size():
		for k in counts[ci]:
			comp[i] = ci
			i += 1
	for a in n:
		px[a] = rng.randf() * config.world_w
		py[a] = rng.randf() * config.world_h
		heading[a] = rng.randf() * TAU
		agent_id[a] = a
		_sample_clock(a, comp[a], 0.0)
		if rules.infected[comp[a]] == 1:
			index_ids.append(a)
	next_id = n
	prev_x = px
	prev_y = py
	_record()


func _setup_rates() -> void:
	var beta_c := -log(1.0 - clampf(config.p_contact, 0.0, 0.999999))
	_contact_total.resize(rules.compartments)
	for ci in rules.compartments:
		var rates := PackedFloat64Array()
		var total := 0.0
		for k in rules.contact_dest[ci].size():
			var b := 0.0
			if config.calibrated:
				if contacts_mean > 0.0:
					b = rules.contact_rate[ci][k] * rules.c_factor / contacts_mean
			else:
				b = rules.contact_unit_rate[ci][k] * beta_c
			rates.append(b)
			total += b
		_rate.append(rates)
		_contact_total[ci] = total


## Taxa por contato b (por dia, por unidade de pressão) da k-ésima saída por contato de `ci`.
func per_contact_rate(ci: int, k: int) -> float:
	return _rate[ci][k]


## β equivalente da EDO: o próprio β no modo calibrado; β_c·c̄/C no modo livre.
func implied_beta() -> float:
	if config.calibrated:
		for p in rules.model.definition.parameters:
			if p.transmission:
				return float(rules.model.expression_vars()[p.id])
		return 0.0
	return -log(1.0 - clampf(config.p_contact, 0.0, 0.999999)) * contacts_mean / rules.c_factor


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


func step() -> void:
	if done():
		return
	var t_next := t + dt
	prev_x = px
	prev_y = py
	if not idle_skip or rules.has_infection(counts):
		move_agents()
	var infectious := false
	for ci in rules.compartments:
		infectious = infectious or (rules.infectivity[ci] > 0.0 and counts[ci] > 0)
	if infectious:
		_compute_pressure()
	if infectious or _next_clock < t_next:
		var t_mid := t + 0.5 * dt
		var next_clock := INF
		for i in n:
			if exit_time[i] < t_next:
				while exit_time[i] < t_next:
					_move_to(i, exit_dest[i], exit_time[i])
			elif infectious and _pressure[i] > 0.0:
				var total := _contact_total[comp[i]]
				if total > 0.0 and rng.randf() < 1.0 - exp(-total * _pressure[i] * dt):
					_infect(i, t_mid)
			if exit_time[i] < next_clock:
				next_clock = exit_time[i]
		_next_clock = next_clock
	steps_done += 1
	t = steps_done * dt
	if steps_done % _stride == 0 or steps_done == total_steps or done():
		_record()


func move_agents() -> void:
	var w := config.world_w
	var h := config.world_h
	if config.movement == AbmConfig.Movement.WELL_MIXED:
		for i in n:
			px[i] = rng.randf() * w
			py[i] = rng.randf() * h
		return
	var dist := config.speed * dt
	var sd := config.turn_sd * sqrt(dt)
	for i in n:
		var a := heading[i] + sd * rng.randfn()
		var x := px[i] + cos(a) * dist
		var y := py[i] + sin(a) * dist
		if x < 0.0:
			x = -x
			a = PI - a
		elif x > w:
			x = 2.0 * w - x
			a = PI - a
		if y < 0.0:
			y = -y
			a = -a
		elif y > h:
			y = 2.0 * h - y
			a = -a
		px[i] = clampf(x, 0.0, w)
		py[i] = clampf(y, 0.0, h)
		heading[i] = fposmod(a, TAU)


func rebuild_hash() -> void:
	_hash.build(px, py)


## Σⱼ w(dᵢⱼ) sobre os outros agentes (contatos ponderados de i; usa o hash atual).
func contact_sum(i: int) -> float:
	var total := 0.0
	for j in _hash.query(px[i], py[i], config.radius, px, py):
		if j != i:
			total += config.weight(Vector2(px[j] - px[i], py[j] - py[i]).length())
	return total


func _compute_pressure() -> void:
	_comp_start = comp
	_id_start = agent_id
	_hash.build(px, py)
	_pressure.fill(0.0)
	var starts := _hash.cell_start
	var items := _hash.cell_items
	var cols := _hash.cols
	var rows := _hash.rows
	var cs := _hash.cell_size
	var r := config.radius
	var r2 := r * r
	var step_kernel := config.kernel == AbmConfig.Kernel.STEP
	var kappa := rules.infectivity
	var xs := px
	var ys := py
	for j in n:
		var kj := kappa[comp[j]]
		if kj <= 0.0:
			continue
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
					if i == j or _contact_total[comp[i]] <= 0.0:
						continue
					var dx := xs[i] - x
					var dy := ys[i] - y
					var d2 := dx * dx + dy * dy
					if d2 > r2:
						continue
					_pressure[i] += kj if step_kernel else kj * (1.0 - sqrt(d2) / r)


func _infect(i: int, time: float) -> void:
	var c := comp[i]
	var rates := _rate[c]
	var k := 0
	if rates.size() > 1:
		var u := rng.randf() * _contact_total[c]
		while k < rates.size() - 1 and u >= rates[k]:
			u -= rates[k]
			k += 1
	var source := _pick_infector(i)
	ev_t.append(time)
	ev_infectee.append(agent_id[i])
	ev_infector.append(_id_start[source] if source >= 0 else -1)
	ev_x.append(px[i])
	ev_y.append(py[i])
	_move_to(i, rules.contact_dest[c][k], time)


## Sorteia o infectante entre os vizinhos infecciosos (no início do passo),
## com probabilidade proporcional à contribuição κⱼ·w(dᵢⱼ).
func _pick_infector(i: int) -> int:
	var near := _hash.query(px[i], py[i], config.radius, px, py)
	var weights := PackedFloat64Array()
	var total := 0.0
	for j in near:
		var w := 0.0
		if j != i and agent_id[j] == _id_start[j]:
			var d := Vector2(px[j] - px[i], py[j] - py[i]).length()
			w = rules.infectivity[_comp_start[j]] * config.weight(d)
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


func _move_to(i: int, dest: int, time: float) -> void:
	counts[comp[i]] -= 1
	if dest == AbmRules.DEATH:
		dest = rules.birth_compartment
		agent_id[i] = next_id
		next_id += 1
		px[i] = rng.randf() * config.world_w
		py[i] = rng.randf() * config.world_h
		prev_x[i] = px[i]
		prev_y[i] = py[i]
		heading[i] = rng.randf() * TAU
	comp[i] = dest
	counts[dest] += 1
	_sample_clock(i, dest, time)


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
	for c in counts:
		totals.append(c)
	var cutoff := t - INCIDENCE_WINDOW
	while _window_start < ev_t.size() and ev_t[_window_start] <= cutoff:
		_window_start += 1
	var span := minf(INCIDENCE_WINDOW, t)
	var incidence := float(ev_t.size() - _window_start) / span if span > 0.0 else 0.0
	recorder.record_values(t, totals, incidence, float(ev_t.size()))
