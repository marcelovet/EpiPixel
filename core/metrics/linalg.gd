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


## Raio espectral de uma matriz não negativa.
## 1) Remove linhas nulas: se K = [[A, B], [0, 0]] (linhas nulas por último),
##    os autovalores não nulos de K são os de A. Numa NGM só as linhas dos
##    estados de entrada de infecção são não nulas, então A costuma ser 1×1.
## 2) 1×1 e 2×2: fórmula fechada. Maior: iteração de potência sobre A + δI,
##    δ = soma média das linhas (≈ escala de ρ); o deslocamento evita a
##    oscilação de matrizes periódicas e ρ(A) = ρ(A + δI) − δ (Perron-Frobenius).
static func spectral_radius_nonneg(k: Array[PackedFloat64Array], tol: float = 1e-14, max_iter: int = 10000) -> float:
	var rows := PackedInt32Array()
	for i in k.size():
		for j in k.size():
			if k[i][j] != 0.0:
				rows.append(i)
				break
	var n := rows.size()
	if n == 0:
		return 0.0
	var a := zeros(n)
	var shift := 0.0
	for i in n:
		for j in n:
			a[i][j] = k[rows[i]][rows[j]]
			shift += a[i][j]
	if n == 1:
		return a[0][0]
	if n == 2:
		var half_tr := 0.5 * (a[0][0] + a[1][1])
		var half_diff := 0.5 * (a[0][0] - a[1][1])
		return half_tr + sqrt(half_diff * half_diff + a[0][1] * a[1][0])
	shift /= n
	var v := PackedFloat64Array()
	v.resize(n)
	v.fill(1.0 / n)
	var lambda := 0.0
	for it in max_iter:
		var w := PackedFloat64Array()
		w.resize(n)
		var norm := 0.0
		for i in n:
			var s := shift * v[i]
			for j in n:
				s += a[i][j] * v[j]
			w[i] = s
			norm += absf(s)
		if norm == 0.0:
			return 0.0
		for i in n:
			w[i] /= norm
		# v tem norma 1 (L1), logo ‖(A + δI)v‖₁ converge para ρ(A) + δ.
		var converged := absf(norm - lambda) <= tol * norm
		lambda = norm
		v = w
		if converged and it > 0:
			break
	return lambda - shift
