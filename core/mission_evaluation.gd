class_name MissionEvaluation
extends RefCounted
## Repete o plano do jogador em `Mission.REPLICAS` rodadas com outras seeds. Elas dependem só
## da missão: o mesmo plano recebe sempre a mesma nota, e o sucesso de não agir nas mesmas
## rodadas (`Mission.idle_successes`) vem pronto no arquivo, conferido por um teste.
## `result` (vazio se cancelado): n; successes; rate; values (a grandeza da meta em cada
## réplica); cost (médio); stars.

var mission: Mission
var result: Dictionary = {}

var _rules: AbmRules
var _config: AbmConfig
var _dt: float
var _t_max: float
var _c_bar: PackedFloat64Array
var _n: int
var _cancel := AbmCancel.new()
var _mutex := Mutex.new()
var _runs: Array = []
var _completed: int = 0
var _task_id: int = -1


## `config.actions`: os eventos da missão e as decisões, já com gatilho.
func _init(m: Mission, rules: AbmRules, config: AbmConfig, dt: float, t_max: float, contacts: PackedFloat64Array,
		replicas: int = Mission.REPLICAS) -> void:
	mission = m
	_rules = rules
	_config = config.copy()
	_dt = dt
	_t_max = t_max
	_c_bar = contacts
	_n = replicas
	_runs.resize(_n)


func start() -> void:
	_task_id = WorkerThreadPool.add_group_task(_run_replica, _n, -1, false, "avaliação da missão")


func run_blocking() -> void:
	for i in _n:
		_run_replica(i)
	_aggregate()


func cancel() -> void:
	_cancel.cancelled = true


func progress() -> float:
	_mutex.lock()
	var done := _completed
	_mutex.unlock()
	return float(done) / _n


func is_done() -> bool:
	return _task_id < 0 or WorkerThreadPool.is_group_task_completed(_task_id)


## Espera as threads e agrega (obrigatório antes de descartar o objeto).
func wait() -> void:
	if _task_id < 0:
		return
	WorkerThreadPool.wait_for_group_task_completion(_task_id)
	_task_id = -1
	_aggregate()


func replica_seed(i: int) -> int:
	return Ensemble.replica_seed(hash(mission.id), i)


func _run_replica(i: int) -> void:
	if _cancel.cancelled:
		return
	var sim := AbmSim.new(_rules, _config, _dt, _t_max, replica_seed(i), _c_bar)
	sim.idle_skip = true
	sim.cancel = _cancel
	sim.run()
	var run := Vector2(mission.value(sim), Mission.spent(sim, mission.cost))
	_mutex.lock()
	_runs[i] = run
	_completed += 1
	_mutex.unlock()


func _aggregate() -> void:
	result = {}
	if _cancel.cancelled:
		return
	var values := PackedFloat64Array()
	var costs := PackedFloat64Array()
	var seeds := PackedInt64Array()
	var met := PackedByteArray()
	var successes := 0
	var cost := 0.0
	for run: Vector2 in _runs:
		values.append(run.x)
		costs.append(run.y)
		seeds.append(replica_seed(seeds.size()))
		met.append(1 if mission.success(run.x) else 0)
		successes += met[-1]
		cost += run.y / _n
	var rate := float(successes) / _n
	result = {"n": _n, "successes": successes, "rate": rate, "values": values, "costs": costs, "seeds": seeds, "met": met, "cost": cost, "stars": mission.stars(rate, cost)}


## Intervalo de 95% de Wilson para k sucessos em n: Vector2(mínimo, máximo).
static func wilson(k: int, n: int) -> Vector2:
	var z := 1.96
	var p := float(k) / n
	var center := (p + z * z / (2.0 * n)) / (1.0 + z * z / n)
	var half := z / (1.0 + z * z / n) * sqrt(p * (1.0 - p) / n + z * z / (4.0 * n * n))
	return Vector2(center - half, center + half)
