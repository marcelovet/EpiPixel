class_name OdeRK4
extends RefCounted
## Runge-Kutta clássico de 4ª ordem, passo fixo.
##   k1 = f(x), k2 = f(x + Δt/2·k1), k3 = f(x + Δt/2·k2), k4 = f(x + Δt·k3)
##   x ← x + Δt/6·(k1 + 2k2 + 2k3 + k4)
## Ver docs/EQUACOES.md, seção "Integração numérica".

## Máximo de pontos registrados; a integração continua no Δt pedido.
const MAX_POINTS := 4000


static func integrate(model: CompiledModel, t_max: float, dt: float) -> Recorder:
	var rec := Recorder.new(model.slot_count())
	if model.error != "" or dt <= 0.0 or t_max <= 0.0:
		return rec
	var steps := int(ceil(t_max / dt - 1e-9))
	var stride := Recorder.stride_for(steps, MAX_POINTS)
	var x := model.initial_state()
	rec.record(0.0, model, x)
	for s in range(1, steps + 1):
		x = step(model, x, dt)
		for i in x.size():
			if x[i] < 0.0:
				x[i] = 0.0
				rec.clipped = true
		if s % stride == 0 or s == steps:
			rec.record(s * dt, model, x)
	return rec


## `before.call(estado, instante no passo)`, se houver, roda antes de cada avaliação de f
## (termos que dependem do tempo ou do passado).
static func step(model: CompiledModel, x: PackedFloat64Array, dt: float, before: Callable = Callable()) -> PackedFloat64Array:
	var n := x.size()
	var hook := before.is_valid()
	if hook:
		before.call(x, 0.0)
	var k1 := model.derivatives(x)
	var tmp := PackedFloat64Array()
	tmp.resize(n)
	for i in n:
		tmp[i] = x[i] + 0.5 * dt * k1[i]
	if hook:
		before.call(tmp, 0.5 * dt)
	var k2 := model.derivatives(tmp)
	for i in n:
		tmp[i] = x[i] + 0.5 * dt * k2[i]
	if hook:
		before.call(tmp, 0.5 * dt)
	var k3 := model.derivatives(tmp)
	for i in n:
		tmp[i] = x[i] + dt * k3[i]
	if hook:
		before.call(tmp, dt)
	var k4 := model.derivatives(tmp)
	var out := PackedFloat64Array()
	out.resize(n)
	for i in n:
		out[i] = x[i] + dt / 6.0 * (k1[i] + 2.0 * k2[i] + 2.0 * k3[i] + k4[i])
	return out
