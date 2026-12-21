class_name Ensemble
extends RefCounted
## Conjunto de n réplicas do ABM com seeds derivadas da seed base. Roda em paralelo
## (`WorkerThreadPool`) ou em sequência, com resultado idêntico nos dois casos.
## `result` (vazio se cancelado):
##   t; mean/lo/hi: Array[PackedFloat64Array] por slot (espécie × compartimento); inc_mean/inc_lo/inc_hi
##   (incidência); inf_mean/inf_lo/inf_hi (infecciosos); lo/hi = percentis 2,5 e 97,5
##   pontuais; peaks/peak_times por réplica; r0_emergent por réplica; early_extinct; n.

## Limiar da extinção precoce: a infecção some antes de EARLY_FRACTION·N casos.
const EARLY_FRACTION := 0.05
const LOW_Q := 0.025
const HIGH_Q := 0.975

var rules: AbmRules
var config: AbmConfig
var dt: float
var t_max: float
var c_bar: PackedFloat64Array
var n: int
## Se > 0, cada réplica para ao atingir stop_fraction·N casos ou ao extinguir-se
## (só a classificação de extinção precoce fica válida; as curvas não são agregadas).
var stop_fraction: float = 0.0
var result: Dictionary = {}

var _cancel := AbmCancel.new()
var _mutex := Mutex.new()
var _runs: Array = []
var _completed: int = 0
var _task_id: int = -1


func _init(abm_rules: AbmRules, abm_config: AbmConfig, step: float, horizon: float, contacts: PackedFloat64Array, replicas: int) -> void:
	rules = abm_rules
	config = abm_config
	dt = step
	t_max = horizon
	c_bar = contacts
	n = maxi(0, replicas)
	_runs.resize(n)


static func replica_seed(base: int, i: int) -> int:
	return hash([base, i]) & 0x7fffffff


static func percentile(sorted_values: PackedFloat64Array, q: float) -> float:
	var pos := q * (sorted_values.size() - 1)
	var lo := int(floor(pos))
	var hi := mini(lo + 1, sorted_values.size() - 1)
	return lerpf(sorted_values[lo], sorted_values[hi], pos - lo)


## Inicia as réplicas em threads; acompanhe com `is_done`/`progress` e finalize com `wait`.
func start() -> void:
	if n == 0:
		_aggregate()
		return
	_task_id = WorkerThreadPool.add_group_task(_run_replica, n, -1, false, "ABM ensemble")


func run_blocking() -> void:
	for i in n:
		_run_replica(i)
	_aggregate()


func cancel() -> void:
	_cancel.cancelled = true


func progress() -> float:
	if n == 0:
		return 1.0
	_mutex.lock()
	var done := _completed
	_mutex.unlock()
	return float(done) / n


func is_done() -> bool:
	return _task_id < 0 or WorkerThreadPool.is_group_task_completed(_task_id)


## Espera as threads terminarem e agrega (obrigatório antes de descartar o objeto).
func wait() -> void:
	if _task_id < 0:
		return
	WorkerThreadPool.wait_for_group_task_completion(_task_id)
	_task_id = -1
	_aggregate()


func _run_replica(i: int) -> void:
	if _cancel.cancelled:
		return
	var sim := AbmSim.new(rules, config, dt, t_max, replica_seed(config.seed, i), c_bar)
	sim.idle_skip = true
	sim.cancel = _cancel
	if stop_fraction > 0.0:
		sim.stop_cumulative = maxi(1, int(ceil(stop_fraction * sim.n)) - sim.index_ids.size())
	sim.run()
	var out := {
		"t": sim.recorder.t,
		"totals": sim.recorder.totals,
		"incidence": sim.recorder.incidence,
		"infectious": AbmMetrics.infectious_series(rules, sim.recorder),
		"r0": AbmMetrics.emergent_r0(sim),
		"early": AbmMetrics.early_extinct(sim, EARLY_FRACTION),
	}
	_mutex.lock()
	_runs[i] = out
	_completed += 1
	_mutex.unlock()


func _aggregate() -> void:
	result = {}
	if _cancel.cancelled:
		return
	var early := 0
	var r0s := PackedFloat64Array()
	var peaks := PackedFloat64Array()
	var peak_times := PackedFloat64Array()
	var t := PackedFloat64Array()
	for run: Dictionary in _runs:
		if run["early"]:
			early += 1
		r0s.append(run["r0"])
		var p := AbmMetrics.peak(run["infectious"], run["t"])
		peak_times.append(p.x)
		peaks.append(p.y)
		if run["t"].size() > t.size():
			t = run["t"]
	result = {"t": t, "n": n, "early_extinct": early, "r0_emergent": r0s, "peaks": peaks, "peak_times": peak_times}
	if stop_fraction > 0.0 or n == 0:
		return
	var mean: Array[PackedFloat64Array] = []
	var lo: Array[PackedFloat64Array] = []
	var hi: Array[PackedFloat64Array] = []
	for s in rules.slots:
		var band := _band(func(run: Dictionary) -> PackedFloat64Array: return run["totals"][s], t.size())
		mean.append(band[0])
		lo.append(band[1])
		hi.append(band[2])
	result["mean"] = mean
	result["lo"] = lo
	result["hi"] = hi
	var inc := _band(func(run: Dictionary) -> PackedFloat64Array: return run["incidence"], t.size())
	result["inc_mean"] = inc[0]
	result["inc_lo"] = inc[1]
	result["inc_hi"] = inc[2]
	var inf := _band(func(run: Dictionary) -> PackedFloat64Array: return run["infectious"], t.size())
	result["inf_mean"] = inf[0]
	result["inf_lo"] = inf[1]
	result["inf_hi"] = inf[2]


## Média e percentis pontuais de uma série em todas as réplicas.
func _band(series_of: Callable, size: int) -> Array[PackedFloat64Array]:
	var mean := PackedFloat64Array()
	var lo := PackedFloat64Array()
	var hi := PackedFloat64Array()
	mean.resize(size)
	lo.resize(size)
	hi.resize(size)
	var all: Array[PackedFloat64Array] = []
	for run: Dictionary in _runs:
		all.append(series_of.call(run))
	var column := PackedFloat64Array()
	column.resize(all.size())
	for k in size:
		var total := 0.0
		for r in all.size():
			var s := all[r]
			column[r] = s[mini(k, s.size() - 1)]
			total += column[r]
		column.sort()
		mean[k] = total / all.size()
		lo[k] = percentile(column, LOW_Q)
		hi[k] = percentile(column, HIGH_Q)
	return [mean, lo, hi]
