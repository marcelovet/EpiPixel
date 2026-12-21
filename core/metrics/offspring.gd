class_name Offspring
extends RefCounted
## Distribuição de casos secundários de um caso no início da epidemia (processo de
## ramificação), com heterogeneidade individual (docs/EQUACOES.md §8).
##
## O caso transmite como um processo de Poisson; seu número reprodutivo individual é
## ν = R₀·X·Y, com
##   Y ~ Gama(k, 1/k): infecciosidade relativa (média 1; k ≤ 0 = sem heterogeneidade);
##   X ~ Gama(m, 1/m): duração infecciosa relativa (Erlang com m estágios; m = 1 é
##       exponencial; m ≤ 0 é o limite de duração fixa, X = 1).
## Com m ≤ 0, ν ~ Gama(k): a binomial negativa de Lloyd-Smith et al. (2005).
## Supõe ausência de mortes durante a infecção (μ = 0).

## Pontos da quadratura de Simpson sobre a densidade de Y (ímpar).
const NODES := 2001


## Var(Z) = R₀ + R₀²·[E(X²)·E(Y²) − 1], com E(X²) = 1 + 1/m e E(Y²) = 1 + 1/k.
static func variance(r0: float, k: float, m: int) -> float:
	var ex2 := 1.0 + (1.0 / m if m > 0 else 0.0)
	var ey2 := 1.0 + (1.0 / k if k > 0.0 else 0.0)
	return r0 + r0 * r0 * (ex2 * ey2 - 1.0)


## Probabilidade de extinção de uma linhagem: menor raiz de q = G(q), com
## G(q) = E_Y[(1 + R₀·Y·(1 − q)/m)^(−m)] (ou E_Y[exp(−R₀·Y·(1 − q))] para m ≤ 0).
## Para I₀ casos iniciais independentes, a extinção é q^I₀.
static func extinction(r0: float, k: float, m: int) -> float:
	if r0 <= 1.0:
		return 1.0
	var nodes := _gamma_nodes(k)
	var ys: PackedFloat64Array = nodes[0]
	var ws: PackedFloat64Array = nodes[1]
	# Newton a partir de q = 0: h(q) = G(q) − q é convexa e decrescente até a menor raiz.
	var q := 0.0
	for it in 100:
		var g := 0.0
		var dg := 0.0
		for i in ys.size():
			var a := r0 * ys[i]
			var term := 0.0
			var dterm := 0.0
			if m > 0:
				var base := 1.0 + a * (1.0 - q) / m
				term = pow(base, -m)
				dterm = a * term / base
			else:
				term = exp(-a * (1.0 - q))
				dterm = a * term
			g += ws[i] * term
			dg += ws[i] * dterm
		var step := (g - q) / (dg - 1.0)
		q = clampf(q - step, 0.0, 1.0)
		if absf(step) < 1e-12:
			break
	return q


## Nós e pesos (normalizados) para E[f(Y)], Y ~ Gama(k, 1/k). k ≤ 0: Y = 1.
static func _gamma_nodes(k: float) -> Array[PackedFloat64Array]:
	var ys := PackedFloat64Array()
	var ws := PackedFloat64Array()
	if k <= 0.0:
		ys.append(1.0)
		ws.append(1.0)
		return [ys, ws]
	var y_max := 1.0 + 20.0 / sqrt(k) + 40.0 / k
	var n := NODES - 1
	var total := 0.0
	# k ≥ 1: integra em y; k < 1: em u = y^k, onde a densidade ∝ exp(−k·u^(1/k)) é limitada.
	var hi := y_max if k >= 1.0 else pow(y_max, k)
	var mode := (k - 1.0) / k if k > 1.0 else 0.0
	var log_peak := (k - 1.0) * log(mode) - k * mode if k > 1.0 else 0.0
	for i in NODES:
		var x := hi * i / n
		var y := x if k >= 1.0 else pow(x, 1.0 / k)
		var lw := -k * y
		if k >= 1.0:
			if y <= 0.0:
				lw = 0.0 if k == 1.0 else -INF
			else:
				lw += (k - 1.0) * log(y)
		var simpson := 1.0 if i == 0 or i == n else (4.0 if i % 2 == 1 else 2.0)
		var w := simpson * exp(lw - log_peak)
		ys.append(y)
		ws.append(w)
		total += w
	for i in ws.size():
		ws[i] /= total
	return [ys, ws]
