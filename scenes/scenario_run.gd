class_name ScenarioRun
extends RefCounted
## A parte determinística de um cenário: modelo calibrado, EDO com e sem as ações, resumo e
## avisos. O Laboratório e o Comparador usam este mesmo cálculo.

## Limite de passos de integração (custo por recálculo); Δt é aumentado se preciso.
const MAX_STEPS := 50000

var model: CompiledModel
var recorder: Recorder
## Trajetória da EDO sem as medidas de controle (null = não há medidas).
var free_recorder: Recorder = null
var timeline: Timeline
var summary: Dictionary = {}
var effective_dt: float = 0.1
## Valores usados, com os β do mapa.
var params: Dictionary = {}
var flux_scale: float = 0.0
var warnings := PackedStringArray()
## Modelo inválido: só `warnings` vale.
var failed: bool = false

var _config: AbmConfig
var _abm: AbmController


## `scenario.config.actions` já deve ter só as ações com efeito. `abm` calibra e guarda as
## medidas de contato.
func compute(scenario: Scenario, abm: AbmController) -> void:
	_config = scenario.config
	_abm = abm
	var p := scenario.model_values()
	var t_max := float(p["t_max"])
	effective_dt = float(p["dt"])
	if t_max / effective_dt > MAX_STEPS:
		effective_dt = t_max / MAX_STEPS
		warnings.append(tr("WARN_STEPS") % [Fmt.num(effective_dt, 3), str(MAX_STEPS)])
	model = CompiledModel.new(scenario.definition, p, scenario.density, scenario.population)
	if model.error != "":
		warnings.append(tr("WARN_MODEL_ERROR") % model.error)
		failed = true
		return
	if scenario.abm_enabled:
		model = abm.prepare(model, _config, effective_dt)
		p.merge(model.params, true)
	params = p
	timeline = abm.plan(model, _config, effective_dt, t_max)
	abm.timeline = timeline
	recorder = OdeRK4.integrate(model, t_max, effective_dt)
	summary = Summary.compute(model, recorder)
	if Intervention.resolve(_config.actions, scenario.population).size() < _config.actions.size():
		warnings.append(tr("WARN_GATHERINGS"))
	if scenario.available_actions()[Intervention.Kind.CLOSURE] and scenario.effective_actions().any(
			func(a: Intervention) -> bool: return a.kind == Intervention.Kind.VACCINATION and a.site >= 0):
		warnings.append(tr("WARN_VACCINE_SITE"))
	if not timeline.represented:
		warnings.append(tr("WARN_CULLING"))
		summary["averted"] = NAN
		_integrate_events(t_max)
	elif not _config.actions.is_empty():
		_integrate_actions(t_max)
	recorder.rt.resize(recorder.t.size())
	for i in recorder.t.size():
		var current := timeline.model_for(recorder.t[i], recorder.states[i])
		recorder.rt[i] = R0Ngm.compute(current, recorder.states[i])
		for f in current.transition_fluxes(recorder.states[i]):
			flux_scale = maxf(flux_scale, f)
	_warn(scenario)


func _warn(scenario: Scenario) -> void:
	var r0: float = summary["r0_ngm"]
	if r0 < 1.0:
		warnings.append(tr("WARN_R0_BELOW_1"))
	elif summary["rv"] < 1.0:
		warnings.append(tr("WARN_RV_BELOW_1"))
	if scenario.population == null and float(params["I0"]) > float(params["N"]):
		warnings.append(tr("WARN_I0_GT_N"))
	if recorder.clipped:
		warnings.append(tr("WARN_CLIPPED"))
	if scenario.density:
		warnings.append(tr("WARN_DENSITY"))
	if scenario.definition.has_parameter("epsilon") and summary["critical_coverage"] > 1.0:
		warnings.append(tr("WARN_PC_UNREACHABLE"))


## Integra a EDO com as ações. `free_recorder` é a mesma epidemia sem as medidas, com os
## eventos; só com eventos, sem eles. Em `summary`, pico e casos são os com as ações; as demais
## grandezas (R₀, tamanho final teórico...) são as da epidemia sem elas.
func _integrate_actions(t_max: float) -> void:
	var actions := _config.actions
	var measures := Intervention.only_events(actions).size() < actions.size()
	free_recorder = recorder
	var with_events := _integrate_events(t_max)
	if measures:
		free_recorder = with_events
		summary["free_peak"] = _infectious_peak(free_recorder).y
		summary["free_cases"] = free_recorder.cumulative[-1]
		recorder = timeline.integrate(t_max, effective_dt)
		summary["averted"] = summary["free_cases"] - recorder.cumulative[-1]
	else:
		recorder = with_events
	var peak := _infectious_peak(recorder)
	summary["peak_t"] = peak.x
	summary["peak_value"] = peak.y
	summary["final_size_obs"] = (recorder.cumulative[-1] + summary["infected_initial"]) / float(model.expression_vars()["N"])


## A epidemia só com os eventos (sem nenhum: a de `recorder`, sem ações), e o que eles
## acrescentam, em `summary`.
func _integrate_events(t_max: float) -> Recorder:
	var events := Intervention.only_events(_config.actions)
	if events.is_empty():
		return recorder
	var event_config := _config.copy()
	event_config.actions = events
	var out := _abm.plan(model, event_config, effective_dt, t_max).integrate(t_max, effective_dt)
	summary["event_cases"] = out.cumulative[-1] - recorder.cumulative[-1]
	summary["event_peak"] = _infectious_peak(out).y - _infectious_peak(recorder).y
	return out


func _infectious_peak(rec: Recorder) -> Vector2:
	return AbmMetrics.peak(Summary.infectious_series(model, rec), rec.t)
