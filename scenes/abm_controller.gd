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

var rules: AbmRules
var config: AbmConfig
var sim: AbmSim
var error: String = ""
var dt: float = 0.1
var t_max: float = 0.0
var contacts_mean: float = 0.0
## Fração [0, 1] do passo atual já decorrida (interpolação do desenho).
var alpha: float = 1.0
## Dias simulados por segundo real no último quadro.
var effective_rate: float = 0.0
var ensemble_result: Dictionary = {}
var ensemble: Ensemble

var _acc: float = 0.0
var _calibration_key: String = ""
var _pending_delay: float = -1.0
var _stale: Array[Ensemble] = []


## Reinicia a rodada visível (mesma seed) e agenda novas réplicas.
func restart(model: CompiledModel, abm_config: AbmConfig, step: float, horizon: float) -> void:
	_cancel_ensemble()
	ensemble_result = {}
	config = abm_config.copy()
	dt = step
	t_max = horizon
	rules = AbmRules.new(model)
	error = rules.error
	sim = null
	_acc = 0.0
	alpha = 1.0
	if error != "":
		return
	var key := "%d|%s|%s|%s|%d|%d|%s|%d" % [rules.n_agents, config.radius, config.speed, config.turn_sd,
		config.movement, config.kernel, dt, config.seed]
	if key != _calibration_key:
		contacts_mean = AbmCalibration.measure(rules, config, dt, config.seed)
		_calibration_key = key
	sim = AbmSim.new(rules, config, dt, t_max, config.seed, contacts_mean)
	_pending_delay = ENSEMBLE_DELAY if config.replicas > 0 else -1.0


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
	while _acc >= dt and not sim.done():
		sim.step()
		_acc -= dt
		simulated += dt
		if (Time.get_ticks_usec() - start) / 1000.0 > FRAME_BUDGET_MS:
			_acc = minf(_acc, dt)
			break
	alpha = clampf(_acc / dt, 0.0, 1.0)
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
			ensemble = Ensemble.new(rules, config, dt, t_max, contacts_mean, config.replicas)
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
