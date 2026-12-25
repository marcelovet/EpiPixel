class_name AbmController
extends Node
## Roda o ABM ao vivo (passo fixo, desacoplado do quadro, com orçamento de tempo
## por quadro) e administra a calibração (com cache) e o conjunto de réplicas em
## segundo plano.

signal ensemble_finished

## Orçamento de tempo de simulação por quadro (ms); acima dele o ABM atrasa.
const FRAME_BUDGET_MS := 8.0
## Espera após a última mudança antes de iniciar as réplicas (evita recomeçar a cada
## movimento de slider).
const ENSEMBLE_DELAY := 0.4
## Rodadas do modelo de referência sem espaço, junto com as réplicas.
const REFERENCE_RUNS := 200

var rules: AbmRules
var config: AbmConfig
var sim: AbmSim
var error: String = ""
var dt: float = 0.1
var t_max: float = 0.0
## c̄_gh (matriz G×G) e c̄ médio por agente (Σ_g N_g·Σ_h c̄_gh / N).
var c_bar := PackedFloat64Array()
var contacts_mean: float = 0.0
## Fator β_eq/β de cada par (ContactBasis) e, com mapa, CV² dos contatos por espécie.
var factors := PackedFloat64Array()
var cv2 := PackedFloat64Array()
## Erro-padrão relativo de cada c̄_gh medido (vazio sem mapa).
var contacts_error := PackedFloat64Array()
## Fração [0, 1] do passo atual já decorrida (interpolação do desenho).
var alpha: float = 1.0
## Dias simulados por segundo real no último quadro.
var effective_rate: float = 0.0
var ensemble_result: Dictionary = {}
var ensemble: Ensemble
## Rodar também a referência sem espaço e, com ações, cada réplica sem elas. O Comparador
## dispensa as duas: compara cenários, não ações dentro de um.
var full_report: bool = true
## Linha do tempo das medidas (null = nenhuma) e cache dos contatos com lugares fechados.
var timeline: Timeline = null
var _closure_cache: Dictionary = {}

var _acc: float = 0.0
var _calibration_key: String = ""
var _pending_delay: float = -1.0
var _stale: Array[Ensemble] = []


## Calibra e devolve o modelo com os β que o mapa de fato produz (o próprio `model` sem
## mapa). É esse modelo que a EDO deve integrar e que `restart` deve receber.
func prepare(model: CompiledModel, abm_config: AbmConfig, step: float) -> CompiledModel:
	factors = PackedFloat64Array()
	var r := AbmRules.new(model)
	if r.error != "" or MovementBehavior.problem(abm_config, r) != "":
		return model
	_calibrate(r, abm_config, step)
	factors = ContactBasis.factors(r, abm_config, c_bar)
	return ContactBasis.equivalent_model(model, factors)


## Linha do tempo para `model` (o devolvido por `prepare`). Mede os contatos com cada
## combinação de lugares fechados e barreira, e o que o autoisolamento em casa evita.
func plan(model: CompiledModel, abm_config: AbmConfig, step: float, horizon: float) -> Timeline:
	var r := AbmRules.new(model)
	var usable := r.error == "" and MovementBehavior.problem(abm_config, r) == "" and not c_bar.is_empty()
	var actions := _ode_actions(r, abm_config, step) if usable else abm_config.actions
	return Timeline.build(model, actions, horizon, func(kinds: Array, barrier: float) -> PackedFloat64Array:
		if not usable or not _contacts_change(r, abm_config, kinds):
			return PackedFloat64Array()
		var key := "%s|%s|%.4f" % [_calibration_key, kinds, barrier]
		if not _closure_cache.has(key):
			var closed := abm_config.copy()
			closed.actions.clear()
			closed.closed_kinds = kinds
			closed.barrier = barrier
			var measured := AbmCalibration.measure(r, closed, step, abm_config.seed_for_calibration())
			for k in measured.size():
				measured[k] = measured[k] / c_bar[k] if c_bar[k] > 0.0 else 1.0
			_closure_cache[key] = measured
		return _closure_cache[key])


## Sem lugares fechados nem saídas incomuns, uma barreira não muda os contatos.
static func _contacts_change(r: AbmRules, abm_config: AbmConfig, kinds: Array) -> bool:
	if abm_config.map != null and not kinds.is_empty():
		return true
	for g in r.species:
		var p := abm_config.profile(g)
		if p.movement == AbmConfig.Movement.TERRITORY and p.trip_rate > 0.0 \
				or abm_config.map != null and p.movement == AbmConfig.Movement.ROUTINE and p.deviation > 0.0:
			return true
	return false


## As ações como a EDO as vê: num mapa com rotina, a eficácia do autoisolamento é a parte dos
## contatos que se perde ficando em casa; e a aglomeração tem no máximo todos ao alcance.
func _ode_actions(r: AbmRules, abm_config: AbmConfig, step: float) -> Array[Intervention]:
	var out: Array[Intervention] = []
	for a in Intervention.resolve(abm_config.actions, r.model.population):
		if a.kind == Intervention.Kind.GATHERING:
			var g := maxi(0, a.species)
			var c := a.copy()
			c.rate = minf(a.rate, a.coverage * r.species_agents[g] / maxf(1e-9, c_bar[g * r.species + g]))
			out.append(c)
		elif a.kind == Intervention.Kind.SELF_ISOLATION and abm_config.map != null:
			for g in r.species:
				if a.targets(g):
					var c := a.copy()
					c.species = g if r.species > 1 else a.species
					if abm_config.profile(g).movement == AbmConfig.Movement.ROUTINE:
						c.efficacy = 1.0 - minf(1.0, _home_ratio(r, abm_config, step, g))
					out.append(c)
		else:
			out.append(a)
	return out


func _home_ratio(r: AbmRules, abm_config: AbmConfig, step: float, g: int) -> float:
	var key := "%s|em casa %d" % [_calibration_key, g]
	if not _closure_cache.has(key):
		var free := abm_config.copy()
		free.actions.clear()
		_closure_cache[key] = AbmCalibration.stay_home_ratio(r, free, step, abm_config.seed_for_calibration(), g)
	return _closure_cache[key]


func _calibrate(r: AbmRules, abm_config: AbmConfig, step: float) -> void:
	var key := "%s|%s|%d|%s|%d|%s" % [r.species_agents, abm_config.radius, abm_config.kernel, step, abm_config.seed_for_calibration(),
		abm_config.map.id if abm_config.map != null else ""]
	for g in r.species:
		key += "|" + r.species_id(g) + abm_config.profile(g).movement_key()
	if key == _calibration_key:
		return
	cv2 = PackedFloat64Array()
	contacts_error = PackedFloat64Array()
	if abm_config.map != null:
		var places := AbmCalibration.measure_places(r, abm_config, step, abm_config.seed_for_calibration())
		c_bar = places["contacts"]
		cv2 = places["cv2"]
		contacts_error = places["relative_error"]
	else:
		c_bar = AbmCalibration.measure(r, abm_config, step, abm_config.seed_for_calibration())
	contacts_mean = _mean_contacts(r, c_bar)
	_calibration_key = key


## Reinicia a rodada visível (mesma seed) e agenda novas réplicas.
func restart(model: CompiledModel, abm_config: AbmConfig, step: float, horizon: float) -> void:
	_cancel_ensemble()
	ensemble_result = {}
	config = abm_config.copy()
	dt = step
	t_max = horizon
	rules = AbmRules.new(model)
	error = rules.error if rules.error != "" else MovementBehavior.problem(config, rules)
	sim = null
	_acc = 0.0
	alpha = 1.0
	if error != "":
		return
	_calibrate(rules, config, dt)
	sim = AbmSim.new(rules, config, dt, t_max, config.seed, c_bar)
	_pending_delay = ENSEMBLE_DELAY if config.replicas > 0 else -1.0


## Só a rodada visível volta ao dia 0 (mesma seed); as réplicas continuam valendo.
func rewind() -> void:
	sim = AbmSim.new(rules, config, dt, t_max, config.seed, c_bar)


static func _mean_contacts(r: AbmRules, matrix: PackedFloat64Array) -> float:
	var total := 0.0
	for g in r.species:
		for h in r.species:
			total += r.species_agents[g] * matrix[g * r.species + h]
	return total / r.n_agents if r.n_agents > 0 else 0.0


## A referência sem espaço usa os β da EDO e indivíduos iguais: não vale no modo livre
## nem com superespalhadores ou abate.
func _reference_applies() -> bool:
	if timeline != null and not timeline.represented:
		return false
	for g in rules.species:
		if config.profile(g).dispersion_k > 0.0:
			return false
	return config.calibrated


## Desliga o ABM (cancela réplicas em andamento).
func stop() -> void:
	_cancel_ensemble()
	ensemble_result = {}
	sim = null
	error = ""


## Avança até `days` dias de simulação, respeitando o orçamento do quadro.
func advance(days: float, real_delta: float) -> void:
	if sim == null:
		return
	_acc += days
	var start := Time.get_ticks_usec()
	var simulated := 0.0
	# Um subpasso por vez, para que um passo muito subdividido não trave o quadro.
	while _acc >= sim.sub_dt and not sim.done():
		sim.substep()
		_acc -= sim.sub_dt
		simulated += sim.sub_dt
		if (Time.get_ticks_usec() - start) / 1000.0 > FRAME_BUDGET_MS:
			_acc = minf(_acc, sim.sub_dt)
			break
	alpha = clampf(_acc / sim.sub_dt, 0.0, 1.0)
	effective_rate = simulated / real_delta if real_delta > 0.0 else 0.0


func step_once() -> void:
	if sim != null and not sim.done():
		sim.step()
		_acc = 0.0
		alpha = 1.0


func ensemble_progress() -> float:
	return ensemble.progress() if ensemble != null else 0.0


func _process(delta: float) -> void:
	for e in _stale.duplicate():
		if e.is_done():
			e.wait()
			_stale.erase(e)
	if _pending_delay >= 0.0:
		_pending_delay -= delta
		if _pending_delay < 0.0 and sim != null:
			ensemble = Ensemble.new(rules, config, dt, t_max, c_bar, config.replicas)
			ensemble.reference_runs = REFERENCE_RUNS if full_report and _reference_applies() else 0
			ensemble.timeline = timeline if not config.actions.is_empty() else null
			ensemble.paired = full_report and not config.actions.is_empty()
			ensemble.start()
	if ensemble != null and ensemble.is_done():
		ensemble.wait()
		ensemble_result = ensemble.result
		ensemble = null
		ensemble_finished.emit()


## Espera as réplicas (usado por testes e ao fechar).
func finish_ensemble_now() -> void:
	if _pending_delay >= 0.0 and sim != null:
		_pending_delay = 0.0
		_process(0.001)
	if ensemble != null:
		ensemble.wait()
		_process(0.0)


func _cancel_ensemble() -> void:
	_pending_delay = -1.0
	if ensemble != null:
		ensemble.cancel()
		_stale.append(ensemble)
		ensemble = null


func _exit_tree() -> void:
	_cancel_ensemble()
	for e in _stale:
		e.wait()
	_stale.clear()
