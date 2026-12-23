extends TestCase
## Linha do tempo de medidas na EDO e na referência (Fase 3c, critérios 1, 3, 4 e 6).

const K := Intervention.Kind


func _model(id: String = "sir", over: Dictionary = {}, pop: Population = null) -> CompiledModel:
	var def := ModelLoader.load_model("res://models/%s.json" % id)
	var p := def.param_defaults()
	p.merge(over, true)
	return CompiledModel.new(def, p, false, pop)


func _act(kind: Intervention.Kind, d: Dictionary = {}) -> Intervention:
	var a := Intervention.new(kind)
	for key: String in d:
		a.set(key, d[key])
	return a


func _run(m: CompiledModel, actions: Array[Intervention], t_max: float = 200.0) -> Recorder:
	return Timeline.build(m, actions, t_max).integrate(t_max, 0.1)


func test_no_actions_is_identical() -> void:
	var m := _model("seir", {"k_I": 3})
	var a := OdeRK4.integrate(m, 200.0, 0.1)
	var b := _run(m, [])
	assert_eq(a.totals, b.totals, "sem ações, mesma trajetória")
	var idle: Array[Intervention] = [_act(K.ISOLATION, {"rate": 0.0}), _act(K.MASK, {"coverage": 0.0, "start": 33.33})]
	var c := _run(m, idle)
	for k in [500, 1000, 2000]:
		assert_near(c.totals[2][k], a.totals[2][k], 1e-6, "ações sem efeito")


## Critério 4: com máscara desde o início, R = R₀(1 − e·a)².
func test_mask_reduces_r() -> void:
	var actions: Array[Intervention] = [_act(K.MASK, {"start": 0.0, "coverage": 0.6, "efficacy": 0.5})]
	assert_near(R0Ngm.r0(Timeline.build(_model(), actions, 10.0).models[0]), 3.0 * 0.49, 1e-9)
	var pop := Population.load_file("res://data/populacoes/bovinos_humanos.json")
	var only: Array[Intervention] = [_act(K.MASK, {"start": 0.0, "coverage": 1.0, "efficacy": 0.5, "species": 1})]
	var m := Timeline.build(_model("sir", {}, pop), only, 10.0).models[0]
	assert_near(m.population.beta(0, 0), 0.25, 1e-12, "bovinos: igual")
	assert_near(m.population.beta(1, 0), 0.015, 1e-12, "só quem se infecta usa")
	assert_near(m.population.beta(1, 1), 0.0125, 1e-12, "os dois usam")


## Isolamento à taxa δ com eficácia 1: período infeccioso efetivo 1/(γ + δ).
func test_isolation_shortens_the_infectious_period() -> void:
	var actions: Array[Intervention] = [_act(K.ISOLATION, {"start": 0.0, "rate": 0.2, "efficacy": 1.0})]
	assert_near(R0Ngm.r0(Timeline.build(_model(), actions, 10.0).models[0]), 1.0, 1e-9, "β/(γ + δ)")
	actions[0].efficacy = 0.5
	assert_near(R0Ngm.r0(Timeline.build(_model(), actions, 10.0).models[0]), 0.3 / 0.3 + 0.5 * 0.3 * 0.2 / 0.3 / 0.1, 1e-9)
	var rec := _run(_model("seir", {"k_I": 3}), actions)
	var total := 0.0
	for s in rec.totals.size():
		total += rec.totals[s][1500]
	assert_near(total, 1000.0, 1e-6, "conserva N")


## Critérios 3 e 6: doses aplicadas = estoque; vacinar cedo equivale a p₀.
func test_vaccination_uses_the_stock() -> void:
	var m := _model("sirv_leaky", {"I0": 0, "nu": 0.0, "p0": 0.0})
	var actions: Array[Intervention] = [_act(K.VACCINATION, {"start": 5.0, "delay": 2.0, "rate": 40.0, "stock": 300})]
	var rec := _run(m, actions, 60.0)
	var v := m.definition.compartment_index("V")
	assert_near(rec.totals[v][69], 0.0, 1e-9, "nada antes do dia 7")
	assert_near(rec.totals[v][100], 120.0, 1e-6, "40 por dia")
	assert_near(rec.totals[v][600], 300.0, 1e-6, "para no estoque")
	var aon := _model("sirv_aon", {"I0": 0, "nu": 0.0, "p0": 0.0, "epsilon": 0.8})
	assert_near(_run(aon, actions, 60.0).totals[v][600], 240.0, 1e-6, "tudo-ou-nada: ε por dose")


func test_culling_removes_groups() -> void:
	var m := _model()
	m.cull_group_size = 10.0
	var actions: Array[Intervention] = [_act(K.CULLING, {"start": 0.0, "rate": 0.5})]
	var t := Timeline.build(m, actions, 200.0)
	var d := t.models[0].derivatives(t.models[0].initial_state())
	assert_near(d[0] + d[1] + d[2], -0.5 * 5.0 * 10.0, 0.5, "10 por caso detectado, no início")
	var rec := t.integrate(200.0, 0.1)
	assert_true(rec.totals[0][2000] > 700.0, "epidemia interrompida")


## A referência exata com as mesmas medidas: média de infecciosos ≈ EDO com N grande.
func test_reference_follows_the_timeline() -> void:
	var m := _model("sirv_leaky", {"N": 5000, "I0": 200, "nu": 0.0})
	var actions: Array[Intervention] = [_act(K.MASK, {"start": 8.0, "coverage": 0.8}),
		_act(K.ISOLATION, {"start": 12.0, "rate": 0.1, "efficacy": 0.7, "duration": 20.0}),
		_act(K.VACCINATION, {"start": 5.0, "rate": 100.0, "stock": 1500})]
	var plan := Timeline.build(m, actions, 60.0)
	var ode := plan.integrate(60.0, 0.1)
	var i := m.definition.compartment_index("I")
	var reference := MeanFieldReference.new(AbmRules.new(m), 0.1, 60.0, plan)
	var curves: Array[PackedFloat64Array] = []
	curves.resize(400)
	var task := WorkerThreadPool.add_group_task(func(r: int) -> void:
		curves[r] = reference.run_batch(1000 + r, 1)["curve"], curves.size())
	WorkerThreadPool.wait_for_group_task_completion(task)
	for k in [50, 100, 200, 400, 600]:
		var values := PackedFloat64Array()
		for c in curves:
			values.append(c[k])
		var ci := IndicatorsPanel._mean_ci(values)
		print("    dia %d: %.1f ± %.1f; EDO %.1f" % [k / 10, ci.x, (ci.z - ci.x) / 1.96, ode.totals[i][k]])
		assert_near(ci.x, ode.totals[i][k], 3.0 * (ci.z - ci.x) / 1.96 + 0.01 * ode.totals[i][k], "infecciosos no dia %d" % (k / 10))
