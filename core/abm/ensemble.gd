class_name Ensemble
extends RefCounted
## Conjunto de n réplicas do ABM com seeds derivadas da seed base. Roda em paralelo
## (`WorkerThreadPool`) ou em sequência, com resultado idêntico nos dois casos.
## `result` (vazio se cancelado):
##   t; mean/lo/hi: Array[PackedFloat64Array] por slot (espécie × compartimento); inc_mean/inc_lo/inc_hi
##   (incidência); inf_mean/inf_lo/inf_hi (infecciosos); lo/hi = percentis 2,5 e 97,5
##   pontuais; cases (novos casos), deaths (mortos pela doença), peaks e peak_times por réplica (NAN
##   no dia do pico das que se apagaram cedo: não houve epidemia); r0_emergent por réplica; early_extinct; n;
##   runs: cada réplica (t, totals, incidence, cumulative, rt), para a exportação;
##   places (só com mapa): infecções por tipo de lugar, somadas nas réplicas;
##   baseline (se paired): efeito das medidas em cada réplica e custos (_aggregate_pairs);
##   reference (se reference_runs > 0): modelo estocástico sem espaço, com
##   curve_peak (Vector2 tempo/valor do pico da curva média) e peaks por rodada.

## Limiar da extinção precoce: a infecção some antes de EARLY_FRACTION·N casos.
const EARLY_FRACTION := 0.05
const LOW_Q := 0.025
const HIGH_Q := 0.975
const REFERENCE_BATCH := 10

var rules: AbmRules
var config: AbmConfig
var dt: float
var t_max: float
var c_bar: PackedFloat64Array
var n: int
## Se > 0, cada réplica para ao atingir stop_fraction·N casos ou ao extinguir-se
## (só a classificação de extinção precoce fica válida; as curvas não são agregadas).
var stop_fraction: float = 0.0
## Rodadas do modelo de referência sem espaço (MeanFieldReference); 0 = nenhuma.
var reference_runs: int = 0
## Linha do tempo das medidas de `config` (null = nenhuma), para a referência; e se cada
## réplica também roda sem as medidas (mantendo os eventos) e, se houver eventos, também sem
## eles, com a mesma seed (`result["baseline"]`).
var timeline: Timeline = null
var paired: bool = false
var result: Dictionary = {}

var _cancel := AbmCancel.new()
var _mutex := Mutex.new()
var _runs: Array = []
var _reference: Array = []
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
	if _task_count() == 0:
		_aggregate()
		return
	_task_id = WorkerThreadPool.add_group_task(_run_task, _task_count(), -1, false, "ABM ensemble")


func run_blocking() -> void:
	for i in _task_count():
		_run_task(i)
	_aggregate()


## Réplicas do ABM e, depois delas, lotes de rodadas da referência.
func _task_count() -> int:
	var batches := ceili(float(reference_runs) / REFERENCE_BATCH)
	_reference.resize(batches)
	return n + batches


func _run_task(i: int) -> void:
	if i < n:
		_run_replica(i)
	else:
		_run_reference(i - n)


func cancel() -> void:
	_cancel.cancelled = true


func progress() -> float:
	var tasks := n + _reference.size()
	if tasks == 0:
		return 1.0
	_mutex.lock()
	var done := _completed
	_mutex.unlock()
	return float(done) / tasks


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
		"places": AbmMetrics.infections_by_place(sim),
		"cumulative": sim.recorder.cumulative,
		"rt": AbmMetrics.cohort_rt(sim),
	}
	if sim.control != null:
		out["costs"] = PackedFloat64Array([sim.control.doses, sim.control.isolated_days, sim.control.home_days,
			sim.control.culled, sim.control.imported])
	out["cases"] = float(sim.ev_t.size())
	out["deaths"] = float(rules.disease_deaths(sim.counts))
	if paired and stop_fraction <= 0.0:
		var events := Intervention.only_events(config.actions)
		var with_events := Vector2(out["cases"], AbmMetrics.peak(out["infectious"], out["t"]).y)
		if events.size() < config.actions.size():
			with_events = _run_with(i, events)
			out["baseline"] = with_events
		if not events.is_empty():
			out["event_effect"] = with_events - _run_with(i, [])
	_mutex.lock()
	_runs[i] = out
	_completed += 1
	_mutex.unlock()


## Casos e pico da réplica i só com essas ações.
func _run_with(i: int, actions: Array[Intervention]) -> Vector2:
	var other := config.copy()
	other.actions = actions
	var sim := AbmSim.new(rules, other, dt, t_max, replica_seed(config.seed, i), c_bar)
	sim.idle_skip = true
	sim.cancel = _cancel
	sim.run()
	return Vector2(sim.ev_t.size(), AbmMetrics.peak(AbmMetrics.infectious_series(rules, sim.recorder), sim.recorder.t).y)


func _run_reference(batch: int) -> void:
	var reference := MeanFieldReference.new(rules, dt, t_max, timeline)
	var first := batch * REFERENCE_BATCH
	var out := reference.run_batch(hash([config.seed, "referência", batch]), mini(REFERENCE_BATCH, reference_runs - first), _cancel)
	_mutex.lock()
	_reference[batch] = out
	_completed += 1
	_mutex.unlock()


func _aggregate_reference() -> Dictionary:
	var peaks := PackedFloat64Array()
	var curve := PackedFloat64Array()
	for batch: Dictionary in _reference:
		peaks.append_array(batch["peaks"])
		var part: PackedFloat64Array = batch["curve"]
		if curve.is_empty():
			curve = part.duplicate()
			continue
		for k in part.size():
			curve[k] += part[k]
	var best := 0
	for k in curve.size():
		if curve[k] > curve[best]:
			best = k
	return {"peaks": peaks, "curve_peak": Vector2(best * dt, curve[best] / peaks.size())}


## Réplica a réplica: efeito das medidas (cases e peaks sem elas, averted e peak_reduction; só
## se houver medidas), o que os eventos acrescentam (event_cases e event_peak; só se houver
## eventos) e custos médios.
func _aggregate_pairs() -> Dictionary:
	var out := {}
	if _runs[0].has("baseline"):
		for key: String in ["cases", "averted", "peaks", "peak_reduction"]:
			out[key] = PackedFloat64Array()
	if _runs[0].has("event_effect"):
		for key: String in ["event_cases", "event_peak"]:
			out[key] = PackedFloat64Array()
	var costs := PackedFloat64Array([0.0, 0.0, 0.0, 0.0, 0.0])
	for run: Dictionary in _runs:
		if run.has("baseline"):
			var base: Vector2 = run["baseline"]
			out["cases"].append(base.x)
			out["averted"].append(base.x - run["cases"])
			out["peaks"].append(base.y)
			out["peak_reduction"].append(base.y - AbmMetrics.peak(run["infectious"], run["t"]).y)
		if run.has("event_effect"):
			out["event_cases"].append(run["event_effect"].x)
			out["event_peak"].append(run["event_effect"].y)
		for k in costs.size():
			costs[k] += run["costs"][k] / n
	out["costs"] = costs
	return out


func _aggregate() -> void:
	result = {}
	if _cancel.cancelled:
		return
	var early := 0
	var r0s := PackedFloat64Array()
	var cases := PackedFloat64Array()
	var deaths := PackedFloat64Array()
	var peaks := PackedFloat64Array()
	var peak_times := PackedFloat64Array()
	var t := PackedFloat64Array()
	for run: Dictionary in _runs:
		if run["early"]:
			early += 1
		r0s.append(run["r0"])
		cases.append(run["cases"])
		deaths.append(run["deaths"])
		var p := AbmMetrics.peak(run["infectious"], run["t"])
		peak_times.append(NAN if run["early"] else p.x)
		peaks.append(p.y)
		if run["t"].size() > t.size():
			t = run["t"]
	result = {"t": t, "n": n, "early_extinct": early, "r0_emergent": r0s, "cases": cases, "deaths": deaths, "peaks": peaks, "peak_times": peak_times}
	if n > 0 and config.map != null:
		var places := PackedFloat64Array()
		places.resize(WorldMap.KIND_IDS.size() + 1)
		for run: Dictionary in _runs:
			for k in places.size():
				places[k] += run["places"][k]
		result["places"] = places
	if paired and n > 0 and (_runs[0].has("baseline") or _runs[0].has("event_effect")):
		result["baseline"] = _aggregate_pairs()
	if not _reference.is_empty():
		result["reference"] = _aggregate_reference()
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
	result["runs"] = _runs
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
