extends SceneTree
## Harness da revisão: afirmações do ABM com espaço, voos de Lévy, superespalhadores e SEIR
## (docs/EQUACOES.md §6.5, §8). Uso: GODOT --headless --path . -s res://docs/revisao/harness_espacial.gd

const RW := AbmConfig.Movement.RANDOM_WALK
const WM := AbmConfig.Movement.WELL_MIXED
const LV := AbmConfig.Movement.LEVY


func _initialize() -> void:
	var reps := int(OS.get_environment("REPS")) if OS.get_environment("REPS") != "" else 100
	print("-- SIR padrão (EDO: pico 302,1 em 30,2; R0 = 3); 'travel' = v·D usado pelo quadro 'Por que diferem?'")
	_run("sir", {}, WM, 0.0, 2.0, 0.0, reps)
	for v in [1.0, 5.0, 20.0]:
		_run("sir", {}, RW, v, 2.0, 0.0, reps)
	for v in [1.0, 5.0]:
		_run("sir", {}, LV, v, 2.0, 0.0, reps)
	_run("sir", {}, LV, 5.0, 1.6, 0.0, reps)
	print("-- Superespalhadores k = 0,5 (mistura homogênea)")
	_run("sir", {}, WM, 0.0, 2.0, 0.5, 3 * reps)
	print("-- SEIR padrão (EDO: pico 197,5 em 58,1)")
	_run("seir", {}, WM, 0.0, 2.0, 0.0, 2 * reps)
	quit()


func _mean(v: Array) -> float:
	var s := 0.0
	for x in v:
		s += x
	return s / maxf(1.0, v.size())


func _sd(v: Array) -> float:
	var m := _mean(v)
	var s := 0.0
	for x in v:
		s += (x - m) * (x - m)
	return sqrt(s / maxf(1.0, v.size() - 1))


func _run(id: String, over: Dictionary, mv: AbmConfig.Movement, speed: float, alpha: float, k: float, reps: int) -> void:
	var def := ModelLoader.load_model("res://models/%s.json" % id)
	var p := def.param_defaults()
	p.merge(over, true)
	var model := CompiledModel.new(def, p, false)
	var rules := AbmRules.new(model)
	var c := AbmConfig.new()
	c.movement = mv
	if speed > 0.0:
		c.speed = speed
	c.levy_alpha = alpha
	c.dispersion_k = k
	c.seed = 9000 + int(speed * 10) + int(alpha * 100) + int(k * 1000)
	var t_max := 400.0 if id == "seir" else 300.0
	var c_bar := AbmCalibration.measure(rules, c, 0.1, c.seed)
	var e := Ensemble.new(rules, c, 0.1, t_max, c_bar, reps)
	e.start()
	e.wait()
	var r_idx := def.compartment_index("R")
	var i0 := float(p.get("I0", 5))
	var peaks: Array = []
	var times: Array = []
	var sizes: Array = []
	var all_times: Array = []
	var r0s: Array = []
	var minor := 0
	for i in reps:
		var run: Dictionary = e._runs[i]
		var tot: Array = run["totals"]
		var last: int = tot[r_idx].size() - 1
		var size: float = 1000.0 - tot[0][last] - i0
		r0s.append(e.result["r0_emergent"][i])
		all_times.append(e.result["peak_times"][i])
		if size < 50.0:
			minor += 1
			continue
		peaks.append(e.result["peaks"][i])
		times.append(e.result["peak_times"][i])
		sizes.append(size)
	var curve := AbmMetrics.peak(e.result["inf_mean"], e.result["t"])
	var names := {RW: "passeio", WM: "homogênea", LV: "Lévy α=%.1f" % alpha}
	print("%s %s v=%.0f k=%.1f (n=%d, c̄=%.2f, travel=%.0f): ext=%.3f | R0 emerg=%.2f | curva média %.1f em %.1f | picos grandes %.1f±%.1f em %.1f (DP t %.1f; DP t todas %.1f) | novas inf. grandes %.0f±%.1f" % [
		id, names[mv], speed, k, reps, c_bar[0], speed * 10.0, float(minor) / reps, _mean(r0s), curve.y, curve.x,
		_mean(peaks), _sd(peaks) / sqrt(maxf(1.0, peaks.size())), _mean(times), _sd(times), _sd(all_times), _mean(sizes),
		_sd(sizes) / sqrt(maxf(1.0, sizes.size()))])
