extends SceneTree
## Harness da revisão da Fase 3c: medidas no jogo contra oraculo_medidas.py.
## Adaptado pela equipe depois do parecer 12: sem o caso rt e sem o abate na EDO, que saíram do
## jogo (13-resposta-fase-3c.md). A versão original roda no commit 316404a.
## CASO=mascara|bordas|exemplos|lugares|abate [REPS=100] [ADESAO=0.5 EFICACIA=1] godot --headless --path . -s docs/revisao/harness_medidas.gd

const K := Intervention.Kind
## Réplicas por caso (REPS no ambiente).
var REPS := int(OS.get_environment("REPS")) if OS.has_environment("REPS") else 100


func _model(id := "sir", over := {}, pop: Population = null) -> CompiledModel:
	var def := ModelLoader.load_model("res://models/%s.json" % id)
	var p := def.param_defaults()
	p.merge(over, true)
	return CompiledModel.new(def, p, false, pop)


func _act(kind: Intervention.Kind, d := {}) -> Intervention:
	var a := Intervention.new(kind)
	for key: String in d:
		a.set(key, d[key])
	return a


func _stat(x: PackedFloat64Array) -> Vector2:
	var m := 0.0
	for v in x:
		m += v / x.size()
	var s := 0.0
	for v in x:
		s += (v - m) ** 2
	return Vector2(m, sqrt(s / (x.size() - 1.0) / x.size()))


func _scenario(id: String) -> Array[Intervention]:
	var out: Array[Intervention] = []
	for a: Dictionary in JSON.parse_string(FileAccess.get_file_as_string("res://data/cenarios/%s.json" % id))["actions"]:
		out.append(Intervention.from_dict(a))
	return out


func _run(label: String, m: CompiledModel, acts: Array[Intervention], map := "", move := AbmConfig.Movement.WELL_MIXED,
		t_max := 200.0, reps := 0) -> void:
	var c := AbmConfig.new()
	c.seed = 77
	if map != "":
		c.set_map(WorldMap.load_file("res://data/mapas/%s.json" % map))
	c.movement = move
	c.actions = acts
	var ctl := AbmController.new()
	var eq := ctl.prepare(m, c, 0.1)
	var tl := ctl.plan(eq, c, 0.1, t_max)
	var free := OdeRK4.integrate(eq, t_max, 0.1)
	var rec := tl.integrate(t_max, 0.1)
	var last := rec.cumulative.size() - 1
	var e := Ensemble.new(AbmRules.new(eq), c, 0.1, t_max, ctl.c_bar, reps if reps > 0 else REPS)
	e.paired = true
	e.timeline = tl
	e.start()
	e.wait()
	var b: Dictionary = e.result["baseline"]
	var av := _stat(b["averted"])
	var fc := _stat(b["cases"])
	# IC do quociente pelo método delta, com a covariância entre réplicas.
	var ratio := av.x / fc.x
	var resid := PackedFloat64Array()
	for i in b["averted"].size():
		resid.append((b["averted"][i] - ratio * b["cases"][i]) / fc.x)
	var pk := _stat(e.result["peaks"])
	var ip := Summary.infectious_series(eq, rec)
	print("%s | casos livres EDO %.0f ABM %.0f±%.0f | casos com medida EDO %.0f ABM %.0f±%.0f | evitados EDO %.1f%% ABM %.1f%% (EP tela %.1f, delta %.1f) | pico EDO %.1f ABM %.1f±%.1f | custos %s " % [
		label, free.cumulative[last], fc.x, fc.y, rec.cumulative[last], fc.x - av.x, _diff_se(b), 100.0 * (1.0 - rec.cumulative[last] / free.cumulative[last]),
		100.0 * ratio, 100.0 * av.y / fc.x, 100.0 * _stat(resid).y, AbmMetrics.peak(ip, rec.t).y, pk.x, pk.y, b["costs"]])
	ctl.free()


func _diff_se(b: Dictionary) -> float:
	var x := PackedFloat64Array()
	for i in b["cases"].size():
		x.append(b["cases"][i] - b["averted"][i])
	return _stat(x).y


func _init() -> void:
	match OS.get_environment("CASO"):
		"mascara":
			# Só as rodadas com máscara: a EDO de um tipo prevê 14 casos; a de dois tipos, 292.
			var a := OS.get_environment("ADESAO").to_float()
			var ef := OS.get_environment("EFICACIA").to_float()
			var c := AbmConfig.new()
			c.seed = 77
			c.movement = AbmConfig.Movement.WELL_MIXED
			c.actions = [_act(K.MASK, {"start": 0.0, "coverage": a, "efficacy": ef})] as Array[Intervention]
			var m := _model()
			var e := Ensemble.new(AbmRules.new(m), c, 0.1, 200.0, PackedFloat64Array([20.213]), REPS)
			e.timeline = Timeline.build(m, c.actions, 200.0)
			e.reference_runs = 400
			e.start()
			e.wait()
			var pk := _stat(e.result["peaks"])
			var rf := _stat(e.result["reference"]["peaks"])
			var cs := PackedFloat64Array()
			for r: Dictionary in e._runs:
				cs.append(r["cases"])
			var n := _stat(cs)
			print("a=%.1f e=%.1f: ABM casos %.0f ± %.0f, pico %.1f ± %.1f | referência do jogo: pico %.1f ± %.1f" % [a, ef, n.x, n.y, pk.x, pk.y, rf.x, rf.y])
		"bordas":
			# Isolamento desde o dia 0 com eficácia 1: a referência conta os isolados?
			for st: float in [0.0, 1.0]:
				for ef: float in [0.95, 1.0]:
					var m := _model("sir", {"I0": 100})
					var acts: Array[Intervention] = [_act(K.ISOLATION, {"start": st, "rate": 0.2, "efficacy": ef})]
					var tl := Timeline.build(m, acts, 60.0)
					var rec := tl.integrate(60.0, 0.1)
					var ref := MeanFieldReference.new(AbmRules.new(m), 0.1, 60.0, tl).run_batch(3, 400)
					print("isolamento início %.0f e=%.2f: I no dia 10 EDO %.1f, referência %.1f" % [st, ef, rec.totals[1][100], ref["curve"][100] / 400.0])
		"exemplos":
			_run("exemplo máscara/isolamento", _model(), _scenario("mascara_isolamento"))
			var late := _scenario("mascara_isolamento")
			for a in late:
				a.start += 15.0
			_run("idem +15 dias", _model(), late)
			for st: Array in [[0.0, 0.0], [15.0, 10.0]]:
				var v := _scenario("vacina_tardia")
				v[0].start = st[0]
				v[0].delay = st[1]
				_run("vacina decisão %.0f atraso %.0f" % st, _model("sirv_leaky", {"nu": 0.0}), v)
		"lugares":
			_run("vila trabalho fechado", _model(), [_act(K.CLOSURE, {"start": 15.0, "place": WorldMap.Kind.WORK})], "vila", AbmConfig.Movement.ROUTINE)
		"abate":
			_run("granja abate", _model(), _scenario("abate"), "granja", AbmConfig.Movement.CONFINED)
			_run("mistura abate", _model(), _scenario("abate"))
	quit()
