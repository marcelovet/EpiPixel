extends SceneTree
## Revisão da Fase 3b: o fator (1 + CV²) contra o maior autovalor da matriz de contatos médios
## W_ij (média no tempo de w(d_ij)), que é o R₀ linear da matriz de próxima geração
## individual, a menos do fator b/γ. Mapa com rotina; uma espécie.
## Uso: GODOT --headless --path . -s res://docs/revisao/harness_cv2.gd
const SimTests := preload("res://tests/test_abm_sim.gd")

func _case(label: String, map_path: String, movement: AbmConfig.Movement, n_agents: int) -> void:
	var c := AbmConfig.new()
	c.set_map(WorldMap.load_file(map_path))
	c.movement = movement
	c.seed = 5
	var rules := SimTests.rules_for("sir", {"N": n_agents, "I0": 1})
	var ones := PackedFloat64Array([1.0])
	var sim := AbmSim.new(rules, c, 0.1, 0.1, 99, ones)
	var n := sim.n
	var step := 0.05
	var per_block := roundi(4.0 / step)
	var w := PackedFloat64Array()
	w.resize(n * n)
	var wb: Array[PackedFloat64Array] = []
	var blocks: Array[PackedFloat64Array] = []
	for b in 2:
		var wk := PackedFloat64Array()
		wk.resize(n * n)
		var deg := PackedFloat64Array()
		deg.resize(n)
		for s in per_block:
			sim.move_agents(step)
			sim.rebuild_hash()
			for i in n:
				for j in sim._hash.query(sim.px[i], sim.py[i], c.radius, sim.px, sim.py):
					if j == i:
						continue
					var v := c.weight(Vector2(sim.px[j] - sim.px[i], sim.py[j] - sim.py[i]).length())
					w[i * n + j] += v / (2.0 * per_block)
					wk[i * n + j] += v / per_block
					deg[i] += v / per_block
		blocks.append(deg)
		wb.append(wk)
	# esparsa
	var rows: Array[PackedInt32Array] = []
	var vals: Array[PackedFloat64Array] = []
	var mean := 0.0
	var sq := 0.0
	var dsum := PackedFloat64Array()
	dsum.resize(n)
	for i in n:
		var r := PackedInt32Array()
		var v := PackedFloat64Array()
		for j in n:
			var x := 0.5 * (w[i * n + j] + w[j * n + i])
			if x > 0.0:
				r.append(j)
				v.append(x)
				dsum[i] += x
		rows.append(r)
		vals.append(v)
		mean += dsum[i] / n
	var ma := 0.0
	var mc := 0.0
	var cross := 0.0
	for i in n:
		sq += dsum[i] * dsum[i] / n
		ma += blocks[0][i] / n
		mc += blocks[1][i] / n
		cross += blocks[0][i] * blocks[1][i] / n
	var cv2_naive := sq / (mean * mean) - 1.0
	var cv2_split := cross / (ma * mc) - 1.0
	# potência
	var x := PackedFloat64Array()
	x.resize(n)
	x.fill(1.0)
	var lam := 0.0
	for it in 500:
		var y := PackedFloat64Array()
		y.resize(n)
		var norm := 0.0
		for i in n:
			var s := 0.0
			var r: PackedInt32Array = rows[i]
			var v: PackedFloat64Array = vals[i]
			for k in r.size():
				s += v[k] * x[r[k]]
			y[i] = s
			norm += s * s
		norm = sqrt(norm)
		var num := 0.0
		var den := 0.0
		for i in n:
			num += x[i] * y[i]
			den += x[i] * x[i]
		lam = num / den
		for i in n:
			x[i] = y[i] / norm
	# sem viés de amostragem: autovetor do bloco 0, quociente de Rayleigh no bloco 1 (e vice-versa)
	var cross_lam := 0.0
	for b in 2:
		var va := _eigvec(wb[b], n)
		var other: PackedFloat64Array = wb[1 - b]
		var num2 := 0.0
		for i in n:
			var s2 := 0.0
			for j in n:
				var o := 0.5 * (other[i * n + j] + other[j * n + i])
				if o > 0.0:
					s2 += o * va[j]
			num2 += va[i] * s2
		cross_lam += 0.5 * num2
	# assortatividade: correlação entre o grau de i e o grau médio dos seus contatos
	var knn := PackedFloat64Array()
	knn.resize(n)
	for i in n:
		var r: PackedInt32Array = rows[i]
		var v: PackedFloat64Array = vals[i]
		for k in r.size():
			knn[i] += v[k] * dsum[r[k]] / dsum[i]
	var mk := 0.0
	for i in n:
		mk += knn[i] / n
	var sxy := 0.0
	var sxx := 0.0
	var syy := 0.0
	for i in n:
		sxy += (dsum[i] - mean) * (knn[i] - mk)
		sxx += (dsum[i] - mean) ** 2
		syy += (knn[i] - mk) ** 2
	var game := AbmCalibration.measure_places(rules, c, 0.1, 5)
	print("%s (n=%d): c̄ = %.3f | CV² (blocos) = %.3f, ingênuo %.3f, do jogo %.3f | 1 + CV² = %.3f | λ_max/c̄ = %.3f (sem viés de amostragem %.3f) | correlação grau × grau dos contatos = %.2f" % [
		label, n, mean, cv2_split, cv2_naive, game["cv2"][0], 1.0 + cv2_split, lam / mean, cross_lam / mean, sxy / sqrt(sxx * syy)])

func _eigvec(m: PackedFloat64Array, n: int) -> PackedFloat64Array:
	var rows: Array[PackedInt32Array] = []
	var vals: Array[PackedFloat64Array] = []
	for i in n:
		var r := PackedInt32Array()
		var v := PackedFloat64Array()
		for j in n:
			var x := 0.5 * (m[i * n + j] + m[j * n + i])
			if x > 0.0:
				r.append(j)
				v.append(x)
		rows.append(r)
		vals.append(v)
	var x := PackedFloat64Array()
	x.resize(n)
	x.fill(1.0 / sqrt(n))
	for it in 500:
		var y := PackedFloat64Array()
		y.resize(n)
		var norm := 0.0
		for i in n:
			var s := 0.0
			var r: PackedInt32Array = rows[i]
			var v: PackedFloat64Array = vals[i]
			for k in r.size():
				s += v[k] * x[r[k]]
			y[i] = s
			norm += s * s
		norm = sqrt(norm)
		for i in n:
			x[i] = y[i] / norm
	return x

func _initialize() -> void:
	_case("vila, rotina", "res://data/mapas/vila.json", AbmConfig.Movement.ROUTINE, 1000)
	_case("granja, confinados", "res://data/mapas/granja.json", AbmConfig.Movement.CONFINED, 1000)
	quit()
