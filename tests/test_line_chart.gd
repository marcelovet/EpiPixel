extends TestCase
## Gráfico: séries parciais, faixas, tracejado e NAN desenham sem erro.


func test_overlay_draws() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var chart := LineChart.new()
	chart.size = Vector2(500, 260)
	tree.root.add_child(chart)
	var t := PackedFloat64Array()
	var full := PackedFloat64Array()
	var partial := PackedFloat64Array()
	var lo := PackedFloat64Array()
	var hi := PackedFloat64Array()
	var with_nan := PackedFloat64Array()
	for i in 2001:
		t.append(i * 0.1)
		full.append(sin(i * 0.01) * 100.0 + 120.0)
		lo.append(full[i] - 10.0)
		hi.append(full[i] + 10.0)
		with_nan.append(NAN if i % 300 < 20 else full[i] * 0.5)
		if i < 700:
			partial.append(full[i] + 3.0)
	var series: Array[Dictionary] = [
		{"name": "EDO", "color": Color.GREEN, "shape": "circle", "values": full},
		{"name": "ABM", "color": Color.GREEN, "shape": "circle", "values": partial, "width": 1.0, "legend": false},
		{"name": "média", "color": Color.GREEN, "shape": "circle", "values": full, "dashed": true,
			"band_lo": lo, "band_hi": hi, "markers": false, "legend": false},
		{"name": "Rt", "color": Color.YELLOW, "shape": "diamond", "values": with_nan},
	]
	var drawn := [0]
	chart.draw.connect(func() -> void: drawn[0] += 1)
	chart.set_data(t, series, [], "x", "y")
	chart.set_cursor(150.0)
	await tree.process_frame
	await tree.process_frame
	assert_true(drawn[0] > 0, "_draw executado (%d vez(es)) sem erro de script" % drawn[0])
	chart.queue_free()


## Com muitas séries, a legenda quebra em linhas em vez de sair do gráfico.
func test_legend_wraps_inside_the_chart() -> void:
	var chart := LineChart.new()
	chart.size = Vector2(460, 250)
	var series: Array[Dictionary] = []
	for k in 12:
		series.append({"name": "S (espécie %d)" % k, "color": Color.WHITE, "shape": "circle", "values": PackedFloat64Array([0.0, 1.0])})
	chart.set_data(PackedFloat64Array([0.0, 1.0]), series, [], "t", "indivíduos")
	var font := ThemeDB.fallback_font
	var spots := chart._legend_positions(font)
	assert_eq(spots.size(), 12)
	var rows := {}
	for k: int in spots:
		rows[spots[k].y] = true
		assert_true(spots[k].x + 14.0 + font.get_string_size(series[k]["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x <= 460.0, "item %d cabe" % k)
	assert_true(rows.size() > 1, "mais de uma linha")
	chart.free()
