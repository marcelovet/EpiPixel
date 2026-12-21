extends TestCase
## Peças básicas do ABM: sorteios do Rng, hash espacial e núcleo de distância.


func _mean_var(samples: PackedFloat64Array) -> Vector2:
	var mean := 0.0
	for s in samples:
		mean += s
	mean /= samples.size()
	var var_sum := 0.0
	for s in samples:
		var_sum += (s - mean) * (s - mean)
	return Vector2(mean, var_sum / (samples.size() - 1))


func test_rng_normal_and_clocks() -> void:
	var rng := Rng.new(42)
	var n := 20000
	var normal := PackedFloat64Array()
	var expo := PackedFloat64Array()
	var erl := PackedFloat64Array()
	for i in n:
		normal.append(rng.randfn())
		expo.append(rng.exponential(0.1))
		erl.append(rng.erlang(0.1, 4))
	var mv := _mean_var(normal)
	assert_near(mv.x, 0.0, 0.03, "média da normal")
	assert_near(mv.y, 1.0, 0.04, "variância da normal")
	mv = _mean_var(expo)
	assert_rel(mv.x, 10.0, 0.02, "média exponencial = 1/r")
	assert_rel(mv.y, 100.0, 0.05, "variância exponencial = 1/r²")
	mv = _mean_var(erl)
	assert_rel(mv.x, 10.0, 0.02, "média Erlang = 1/r")
	assert_rel(mv.y, 25.0, 0.05, "variância Erlang = 1/(k r²)")
	assert_true(is_inf(rng.exponential(0.0)), "taxa 0 → relógio infinito")
	var a := Rng.new(7)
	var b := Rng.new(7)
	var same := true
	for i in 100:
		same = same and a.randfn() == b.randfn() and a.randi_range(0, 9) == b.randi_range(0, 9)
	assert_true(same, "mesma seed → mesma sequência")


func test_hash_matches_brute_force() -> void:
	var w := 32.0
	var h := 18.0
	var rng := Rng.new(3)
	var px := PackedFloat32Array()
	var py := PackedFloat32Array()
	for i in 500:
		px.append(rng.randf() * w)
		py.append(rng.randf() * h)
	# Pontos exatamente nas bordas e cantos.
	for p in [Vector2(0, 0), Vector2(w, h), Vector2(w, 0), Vector2(0, h), Vector2(w * 0.5, h)]:
		px.append(p.x)
		py.append(p.y)
	for radius in [0.5, 2.0, 7.0]:
		var grid := SpatialHash.new(w, h, radius)
		grid.build(px, py)
		var all_match := true
		for i in px.size():
			var found := grid.query(px[i], py[i], radius, px, py)
			found.sort()
			var expected := PackedInt32Array()
			for j in px.size():
				var dx := px[j] - px[i]
				var dy := py[j] - py[i]
				if dx * dx + dy * dy <= radius * radius:
					expected.append(j)
			all_match = all_match and found == expected
		assert_true(all_match, "hash = força bruta com raio %s" % radius)


func test_kernel_weights() -> void:
	var c := AbmConfig.new()
	c.radius = 2.0
	c.kernel = AbmConfig.Kernel.STEP
	assert_eq(c.weight(0.0), 1.0, "degrau em 0")
	assert_eq(c.weight(2.0), 1.0, "degrau em r")
	assert_eq(c.weight(2.01), 0.0, "degrau fora")
	c.kernel = AbmConfig.Kernel.TRIANGULAR
	assert_near(c.weight(0.0), 1.0, 1e-12, "triangular em 0")
	assert_near(c.weight(1.0), 0.5, 1e-12, "triangular em r/2")
	assert_near(c.weight(2.0), 0.0, 1e-12, "triangular em r")
	assert_eq(c.weight(3.0), 0.0, "triangular fora")
	var d := c.copy()
	d.radius = 5.0
	assert_eq(c.radius, 2.0, "cópia independente")
