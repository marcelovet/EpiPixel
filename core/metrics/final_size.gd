class_name FinalSize
extends RefCounted
## Tamanho final da epidemia (Kermack & McKendrick, 1927; Keeling & Rohani, 2008, cap. 2).
## Resolve z = 1 − s₀·e^(−R₀ z), em que z = R(∞)/N é a fração que foi infectada
## e s₀ = S(0)/N. Com s₀ = 1 é a forma clássica z = 1 − e^(−R₀ z).
## Vale para SIR e SEIR sem dinâmica vital.
## Com morte pela doença e transmissão por frequência, N diminui: z = 1 − s₀·(1 − f z)^(R₀/f),
## com f = letalidade; f → 0 dá a forma clássica (ver docs/EQUACOES.md, seção 4.1).


static func solve(r0: float, s0: float = 1.0, fatality: float = 0.0) -> float:
	if is_inf(r0):
		return 1.0
	if r0 <= 0.0:
		return 1.0 - s0
	if s0 >= 1.0 and r0 <= 1.0:
		return 0.0
	# h(z) = z − 1 + s₀e^(−R₀z): h(1) = s₀e^(−R₀) ≥ 0. Com s₀ < 1, h(0) < 0;
	# com s₀ = 1 e R₀ > 1, h < 0 logo acima de 0. Com mortes, idem. Bisseção dá precisão de máquina.
	var lo := 0.0 if s0 < 1.0 else 1e-12
	var hi := 1.0
	for i in 200:
		var mid := 0.5 * (lo + hi)
		var escape := exp(-r0 * mid) if fatality <= 0.0 else pow(1.0 - fatality * mid, r0 / fatality)
		if mid - 1.0 + s0 * escape < 0.0:
			lo = mid
		else:
			hi = mid
		if hi - lo < 1e-15:
			break
	return 0.5 * (lo + hi)
