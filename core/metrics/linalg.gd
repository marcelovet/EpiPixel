class_name Linalg
extends RefCounted
## Álgebra linear mínima para matrizes densas pequenas (n ≲ 50),
## representadas como Array[PackedFloat64Array] (linhas).


static func zeros(n: int) -> Array[PackedFloat64Array]:
	var m: Array[PackedFloat64Array] = []
	for i in n:
		var row := PackedFloat64Array()
		row.resize(n)
		m.append(row)
	return m


static func matmul(a: Array[PackedFloat64Array], b: Array[PackedFloat64Array]) -> Array[PackedFloat64Array]:
	var n := a.size()
	var c := zeros(n)
	for i in n:
		for k in n:
			var aik := a[i][k]
			if aik == 0.0:
				continue
			for j in n:
				c[i][j] += aik * b[k][j]
	return c


## Inversa por Gauss-Jordan com pivotamento parcial. Devolve [] se singular.
static func inverse(a: Array[PackedFloat64Array]) -> Array[PackedFloat64Array]:
	var n := a.size()
	var m: Array[PackedFloat64Array] = []
	var inv := zeros(n)
	var scale := 0.0
	for i in n:
		m.append(a[i].duplicate())
		inv[i][i] = 1.0
		for j in n:
			scale = maxf(scale, absf(a[i][j]))
	if scale == 0.0:
		return [] as Array[PackedFloat64Array]
	for col in n:
		var pivot := col
		for r in range(col + 1, n):
			if absf(m[r][col]) > absf(m[pivot][col]):
				pivot = r
		if absf(m[pivot][col]) <= 1e-14 * scale:
			return [] as Array[PackedFloat64Array]
		if pivot != col:
			var tmp := m[col]
			m[col] = m[pivot]
			m[pivot] = tmp
			tmp = inv[col]
			inv[col] = inv[pivot]
			inv[pivot] = tmp
		var p := m[col][col]
		for j in n:
			m[col][j] /= p
			inv[col][j] /= p
		for r in n:
			if r == col or m[r][col] == 0.0:
				continue
			var f := m[r][col]
			for j in n:
				m[r][j] -= f * m[col][j]
				inv[r][j] -= f * inv[col][j]
	return inv


## Raio espectral de uma matriz não negativa por iteração de potência sobre
## K + I (o deslocamento torna a matriz primitiva e evita oscilação quando K
## é periódica); ρ(K) = ρ(K + I) − 1 pelo teorema de Perron-Frobenius.
static func spectral_radius_nonneg(k: Array[PackedFloat64Array], tol: float = 1e-14, max_iter: int = 10000) -> float:
	var n := k.size()
	if n == 0:
		return 0.0
	var v := PackedFloat64Array()
	v.resize(n)
	v.fill(1.0 / n)
	var lambda := 0.0
	for it in max_iter:
		var w := PackedFloat64Array()
		w.resize(n)
		var norm := 0.0
		for i in n:
			var s := v[i]
			for j in n:
				s += k[i][j] * v[j]
			w[i] = s
			norm += absf(s)
		if norm == 0.0:
			return 0.0
		for i in n:
			w[i] /= norm
		# v tem norma 1 (L1), logo ‖(K + I)v‖₁ converge para ρ(K + I).
		var converged := absf(norm - lambda) <= tol * norm
		lambda = norm
		v = w
		if converged and it > 0:
			break
	return lambda - 1.0
