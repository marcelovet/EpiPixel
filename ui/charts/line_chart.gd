class_name LineChart
extends Control
## Gráfico de linhas leve, desenhado com _draw() (sem dependências externas).
## Cada série: {"name": String, "color": Color, "shape": String, "values": PackedFloat64Array}.
## Chaves opcionais: "t" (grade própria; padrão = grade do gráfico), "width" (2,0),
## "dashed" (false), "legend" (true), "markers" (true), "readout" (true: aparece na
## leitura do cursor), "band_lo"/"band_hi" (faixa sombreada). Séries mais curtas que a grade são desenhadas até onde há dados;
## valores NAN interrompem a linha.
## Linhas de referência: {"value": float, "color": Color, "label": String} (tracejadas).

signal cursor_requested(time: float)
## Uma marca de `marks` foi arrastada: novo instante dela, em dias inteiros.
signal mark_dragged(index: int, time: float)

## Medidas para o texto em 100%; `_px` as escala.
const PAD_LEFT := 64.0
const PAD_RIGHT := 14.0
const PAD_TOP := 30.0
const LEGEND_ROW := 15.0
const FONT_SIZE := 12
## Altura do desenho, sem as margens.
const MIN_PLOT := 60.0
## Abaixo desta largura, o cursor não mostra os valores: o quadro cobriria o gráfico.
const READOUT_MIN_WIDTH := 320.0
const PAD_BOTTOM := 38.0
const MARKER_SPACING := 110.0
## Distância (px) para agarrar a linha de uma marca, e altura de cada rótulo.
const MARK_GRAB := 5.0
const MARK_ROW := 11.0

var x_label: String = ""
var y_label: String = ""
var cursor_t: float = -1.0

## Medidas de controle: {"t": início, "end": fim, "label": texto}; faixa e linha vertical.
var marks: Array[Dictionary] = []
## As marcas podem ser arrastadas (`mark_dragged`).
var marks_editable: bool = false

var _t := PackedFloat64Array()
var _series: Array[Dictionary] = []
var _refs: Array[Dictionary] = []
## Espaço acima do gráfico: cresce com as linhas da legenda.
var _pad_top: float = _px(PAD_TOP)
var _legend_scale: float = 1.0
## Marca sendo arrastada (−1: nenhuma) e a distância do ponteiro até ela, em dias.
var _dragging: int = -1
var _drag_offset: float = 0.0


func _ready() -> void:
	clip_contents = true
	custom_minimum_size.y = _px(PAD_TOP + PAD_BOTTOM) + MIN_PLOT
	mouse_filter = Control.MOUSE_FILTER_STOP


## Medida que acompanha o tamanho do texto.
static func _px(at_100: float) -> float:
	return at_100 * Settings.text_scale


func set_data(t: PackedFloat64Array, series: Array[Dictionary], refs: Array[Dictionary], x_text: String, y_text: String) -> void:
	_t = t
	_series = series
	_refs = refs
	x_label = x_text
	y_label = y_text
	queue_redraw()


func set_cursor(time: float) -> void:
	cursor_t = time
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if _t.is_empty():
		return
	if event is InputEventKey and event.pressed:
		_key(event)
	if not (event is InputEventMouse):
		return
	var pressed: bool = event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT
	var held: bool = event is InputEventMouseMotion and (event.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0
	var time := _time_at(event.position.x)
	if pressed:
		_dragging = _mark_at(event.position)
		if _dragging >= 0:
			_drag_offset = marks[_dragging]["t"] - time
			return
	elif not held:
		_dragging = -1
		mouse_default_cursor_shape = Control.CURSOR_HSIZE if _mark_at(event.position) >= 0 else Control.CURSOR_ARROW
	if held and _dragging >= 0 and _dragging < marks.size():
		var target := clampf(roundf(time + _drag_offset), 0.0, _t[_t.size() - 1])
		if target != marks[_dragging]["t"]:
			mark_dragged.emit(_dragging, target)
	elif pressed or held:
		cursor_requested.emit(clampf(time, 0.0, _t[_t.size() - 1]))


## Setas movem o cursor um dia (com Shift, dez); Home e End, para o começo e o fim.
func _key(event: InputEventKey) -> void:
	var stride := 10.0 if event.shift_pressed else 1.0
	var last := _t[_t.size() - 1]
	var target: float
	match event.keycode:
		KEY_LEFT:
			target = cursor_t - stride
		KEY_RIGHT:
			target = cursor_t + stride
		KEY_HOME:
			target = 0.0
		KEY_END:
			target = last
		_:
			return
	cursor_requested.emit(clampf(target, 0.0, last))
	accept_event()


func _time_at(x: float) -> float:
	var plot := _plot_rect()
	return (x - plot.position.x) / plot.size.x * _t[_t.size() - 1]


## Marca sob o ponteiro (linha ou rótulo), a mais recente primeiro; −1 se não há.
func _mark_at(at: Vector2) -> int:
	var plot := _plot_rect()
	if not marks_editable or not plot.grow(MARK_GRAB).has_point(at):
		return -1
	for k in range(marks.size() - 1, -1, -1):
		var x := plot.position.x + float(marks[k]["t"]) / _t[_t.size() - 1] * plot.size.x
		if x > plot.end.x + 0.5:
			continue
		if absf(at.x - x) <= MARK_GRAB:
			return k
		var width := get_theme_default_font().get_string_size(marks[k]["label"], HORIZONTAL_ALIGNMENT_LEFT, -1, Settings.font(10)).x
		if Rect2(x, plot.position.y + _px(MARK_ROW) * k, width + 3.0, _px(MARK_ROW)).has_point(at):
			return k
	return -1


func _plot_rect() -> Rect2:
	return Rect2(_px(PAD_LEFT), _pad_top, maxf(10.0, size.x - _px(PAD_LEFT) - PAD_RIGHT), maxf(10.0, size.y - _pad_top - _px(PAD_BOTTOM)))


## Posição de cada item da legenda (série → ponto), quebrando linha quando não cabe.
## Com mais de duas linhas em letra grande, a legenda volta aos 100%, para o gráfico não sumir.
func _legend_positions(font: Font) -> Dictionary:
	_legend_scale = Settings.text_scale
	var out := _place_legend(font)
	if _legend_scale > 1.0 and out.values().any(func(at: Vector2) -> bool: return at.y > _px(PAD_TOP - 12.0 + LEGEND_ROW) + 1.0):
		_legend_scale = 1.0
		out = _place_legend(font)
	return out


func _legend_font() -> int:
	return roundi(FONT_SIZE * _legend_scale)


func _place_legend(font: Font) -> Dictionary:
	var out := {}
	var x := maxf(_px(PAD_LEFT) + 6.0, 20.0 + font.get_string_size(y_label, HORIZONTAL_ALIGNMENT_LEFT, -1, Settings.font(FONT_SIZE)).x)
	var y := _px(PAD_TOP - 12.0)
	for k in _series.size():
		if not _series[k].get("legend", true):
			continue
		var width := 24.0 + font.get_string_size(_series[k]["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, _legend_font()).x
		if x + width - 10.0 > size.x and x > 4.0:
			x = 4.0
			y += LEGEND_ROW * _legend_scale
		out[k] = Vector2(x, y)
		x += width
	return out


## Passo "bonito" (1, 2 ou 5 × 10^n) para cerca de `target` divisões.
static func nice_step(span: float, target: int = 5) -> float:
	if span <= 0.0:
		return 1.0
	var raw := span / target
	var mag := pow(10.0, floor(log(raw) / log(10.0)))
	for m in [1.0, 2.0, 5.0, 10.0]:
		if raw <= m * mag:
			return m * mag
	return 10.0 * mag


## Rótulo de marca do eixo com as casas decimais que o passo exige.
static func _tick(value: float, step: float) -> String:
	return Fmt.num(value, maxi(0, -int(floor(log(step) / log(10.0) + 1e-9))))


func _draw() -> void:
	var font := get_theme_default_font()
	var fs := Settings.font(FONT_SIZE)
	var legend := _legend_positions(font)
	_pad_top = _px(PAD_TOP)
	for at: Vector2 in legend.values():
		_pad_top = maxf(_pad_top, at.y + _px(12.0))
	var plot := _plot_rect()
	draw_rect(plot, Color(0.08, 0.09, 0.12))
	if _t.size() < 2:
		return
	var t_max := _t[_t.size() - 1]
	var y_max := 0.0
	for s in _series:
		for key in ["values", "band_hi"]:
			for v in s.get(key, PackedFloat64Array()):
				if not is_nan(v) and not is_inf(v):
					y_max = maxf(y_max, v)
	for r in _refs:
		if not is_inf(r["value"]):
			y_max = maxf(y_max, r["value"])
	if y_max <= 0.0:
		y_max = 1.0
	var y_step := nice_step(y_max, clampi(int(plot.size.y / _px(16.0)), 2, 5))
	y_max = ceil(y_max * 1.02 / y_step) * y_step
	var to_px := func(t: float, y: float) -> Vector2:
		return Vector2(plot.position.x + t / t_max * plot.size.x,
			plot.end.y - clampf(y / y_max, -0.02, 1.02) * plot.size.y)

	# Grade e eixos
	var grid := Color(1, 1, 1, 0.08)
	var axis_text := Color(0.75, 0.78, 0.85)
	var y := 0.0
	while y <= y_max + 1e-9:
		var py: float = to_px.call(0.0, y).y
		draw_line(Vector2(plot.position.x, py), Vector2(plot.end.x, py), grid)
		draw_string(font, Vector2(4, py + 4), _tick(y, y_step), HORIZONTAL_ALIGNMENT_RIGHT, _px(PAD_LEFT) - 8, fs, axis_text)
		y += y_step
	var x_step := nice_step(t_max, clampi(int(plot.size.x / _px(34.0)), 2, 8))
	var x := 0.0
	while x <= t_max + 1e-9:
		var px: float = to_px.call(x, 0.0).x
		draw_line(Vector2(px, plot.position.y), Vector2(px, plot.end.y), grid)
		draw_string(font, Vector2(px - _px(30.0), plot.end.y + _px(15.0)), _tick(x, x_step), HORIZONTAL_ALIGNMENT_CENTER, _px(60.0), fs, axis_text)
		x += x_step
	draw_rect(plot, Color(1, 1, 1, 0.25), false)
	draw_string(font, Vector2(plot.position.x, size.y - 6), x_label, HORIZONTAL_ALIGNMENT_CENTER, plot.size.x, fs, axis_text)
	draw_string(font, Vector2(4, _px(PAD_TOP - 8.0)), y_label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, axis_text)

	# Linhas de referência
	for r in _refs:
		if is_inf(r["value"]) or is_nan(r["value"]):
			continue
		var py: float = to_px.call(0.0, r["value"]).y
		draw_dashed_line(Vector2(plot.position.x, py), Vector2(plot.end.x, py), r["color"], 1.5, 6.0)
		draw_string(font, Vector2(plot.end.x - _px(220.0), py - 4), r["label"], HORIZONTAL_ALIGNMENT_RIGHT, _px(216.0), fs - 1, r["color"])

	# Faixas sombreadas, depois séries (decimadas para ~2 pontos por pixel)
	var stride := maxi(1, int(_t.size() / (plot.size.x * 2.0)))
	for s in _series:
		if s.has("band_lo"):
			var times: PackedFloat64Array = s.get("t", _t)
			var lo: PackedFloat64Array = s["band_lo"]
			var hi: PackedFloat64Array = s["band_hi"]
			var band_color: Color = s["color"]
			band_color.a = 0.18
			var colors := PackedColorArray([band_color, band_color, band_color, band_color])
			var prev_lo := Vector2.INF
			var prev_hi := Vector2.INF
			for i in range(0, mini(times.size(), lo.size()), stride):
				var p_lo: Vector2 = to_px.call(times[i], lo[i])
				var p_hi: Vector2 = to_px.call(times[i], hi[i])
				if prev_lo != Vector2.INF:
					draw_primitive(PackedVector2Array([prev_lo, p_lo, p_hi, prev_hi]), colors, PackedVector2Array())
				prev_lo = p_lo
				prev_hi = p_hi
	for s in _series:
		var times: PackedFloat64Array = s.get("t", _t)
		var values: PackedFloat64Array = s["values"]
		var count := mini(times.size(), values.size())
		var width: float = s.get("width", 2.0)
		var pts := PackedVector2Array()
		var segments: Array[PackedVector2Array] = []
		for i in range(0, count, stride) + ([count - 1] if count > 0 and (count - 1) % stride != 0 else []):
			if is_nan(values[i]) or is_inf(values[i]):
				if pts.size() > 0:
					segments.append(pts)
				pts = PackedVector2Array()
				continue
			pts.append(to_px.call(times[i], values[i]))
		segments.append(pts)
		for seg in segments:
			if seg.size() < 2:
				continue
			if s.get("dashed", false):
				_draw_dashed_polyline(seg, s["color"], width)
			else:
				draw_polyline(seg, s["color"], width, true)
			if s.get("markers", true):
				var next_marker := plot.position.x + MARKER_SPACING * 0.5 * (1 + _series.find(s) % 2)
				for p in seg:
					if p.x >= next_marker:
						ShapeIcons.draw(self, s["shape"], p, 4.0, s["color"])
						next_marker += MARKER_SPACING

	# Legenda
	for k: int in legend:
		var at: Vector2 = legend[k]
		ShapeIcons.draw(self, _series[k]["shape"], at + Vector2(5, 0), 4.5, _series[k]["color"])
		draw_string(font, at + Vector2(14, 5), _series[k]["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, _legend_font(), _series[k]["color"])

	for k in marks.size():
		var span: float = _t[_t.size() - 1] if not _t.is_empty() else 0.0
		if marks[k]["t"] > span:
			continue
		var x0: float = to_px.call(marks[k]["t"], 0.0).x
		var x1: float = to_px.call(minf(marks[k]["end"], span), 0.0).x
		var row_y := plot.end.y - 5.0 - 6.0 * k
		draw_line(Vector2(x0, plot.position.y), Vector2(x0, plot.end.y), Color(0.98, 0.84, 0.45, 0.5), 1.0)
		draw_line(Vector2(x0, row_y), Vector2(x1, row_y), Color(0.98, 0.84, 0.45, 0.8), 3.0)
		draw_string(font, Vector2(x0 + 3.0, plot.position.y + _px(10.0 + MARK_ROW * k)), marks[k]["label"], HORIZONTAL_ALIGNMENT_LEFT, -1, Settings.font(10),
			Color(0.98, 0.84, 0.45))
	# Cursor de tempo com valores
	if cursor_t >= 0.0:
		var cx: float = to_px.call(cursor_t, 0.0).x
		draw_line(Vector2(cx, plot.position.y), Vector2(cx, plot.end.y), Color(1, 1, 1, 0.6), 1.0)
		var ty := plot.position.y + _px(14.0)
		var label_x := cx + 6.0 if cx < plot.end.x - _px(200.0) else cx - _px(196.0)
		var rows: Array[Array] = []
		for s in _series:
			if not s.get("readout", true):
				continue
			var values: PackedFloat64Array = s["values"]
			var times: PackedFloat64Array = s.get("t", _t)
			var si := clampi(times.bsearch(cursor_t + 1e-9) - 1, 0, times.size() - 1)
			if times.is_empty() or si >= values.size() or is_nan(values[si]):
				continue
			rows.append([s, times[si], values[si]])
		# Os valores também estão no diagrama e no resumo; aqui não podem cobrir o gráfico.
		var readout := size.x >= _px(READOUT_MIN_WIDTH) and _px(14.0) * rows.size() <= plot.size.y
		if readout:
			draw_rect(Rect2(label_x - 3.0, ty - _px(12.0), _px(194.0), _px(14.0) * rows.size() + 4.0), Color(0.05, 0.06, 0.08, 0.82))
		for row in rows:
			var s: Dictionary = row[0]
			var times_v: float = row[1]
			var v: float = row[2]
			var p: Vector2 = to_px.call(times_v, v)
			draw_circle(p, 3.5, s["color"])
			if not readout:
				continue
			draw_string(font, Vector2(label_x, ty), "%s: %s" % [s["name"], Fmt.smart(v)], HORIZONTAL_ALIGNMENT_LEFT, _px(190.0), fs - 1, s["color"])
			ty += _px(14.0)


## Polilinha tracejada com traços de `dash` px medidos ao longo do caminho.
func _draw_dashed_polyline(pts: PackedVector2Array, color: Color, width: float, dash: float = 6.0) -> void:
	var travelled := 0.0
	for i in range(1, pts.size()):
		var a := pts[i - 1]
		var b := pts[i]
		var length := a.distance_to(b)
		if int(travelled / dash) % 2 == 0:
			draw_line(a, b, color, width, true)
		travelled += length
