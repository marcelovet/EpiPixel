class_name LineChart
extends Control
## Gráfico de linhas leve, desenhado com _draw() (sem dependências externas).
## Cada série: {"name": String, "color": Color, "shape": String, "values": PackedFloat64Array}.
## Linhas de referência: {"value": float, "color": Color, "label": String} (tracejadas).

signal cursor_requested(time: float)

const PAD_LEFT := 64.0
const PAD_RIGHT := 14.0
const PAD_TOP := 30.0
const PAD_BOTTOM := 38.0
const MARKER_SPACING := 110.0

var x_label: String = ""
var y_label: String = ""
var cursor_t: float = -1.0

var _t := PackedFloat64Array()
var _series: Array[Dictionary] = []
var _refs: Array[Dictionary] = []


func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP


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
	var pressed: bool = event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT
	var dragged: bool = event is InputEventMouseMotion and (event.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0
	if (pressed or dragged) and not _t.is_empty():
		var plot := _plot_rect()
		var frac := clampf((event.position.x - plot.position.x) / plot.size.x, 0.0, 1.0)
		cursor_requested.emit(frac * _t[_t.size() - 1])


func _plot_rect() -> Rect2:
	return Rect2(PAD_LEFT, PAD_TOP, maxf(10.0, size.x - PAD_LEFT - PAD_RIGHT), maxf(10.0, size.y - PAD_TOP - PAD_BOTTOM))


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
	var fs := 12
	var plot := _plot_rect()
	draw_rect(plot, Color(0.08, 0.09, 0.12))
	if _t.size() < 2:
		return
	var t_max := _t[_t.size() - 1]
	var y_max := 0.0
	for s in _series:
		for v in s["values"]:
			if not is_nan(v) and not is_inf(v):
				y_max = maxf(y_max, v)
	for r in _refs:
		if not is_inf(r["value"]):
			y_max = maxf(y_max, r["value"])
	if y_max <= 0.0:
		y_max = 1.0
	var y_step := nice_step(y_max)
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
		draw_string(font, Vector2(4, py + 4), _tick(y, y_step), HORIZONTAL_ALIGNMENT_RIGHT, PAD_LEFT - 8, fs, axis_text)
		y += y_step
	var x_step := nice_step(t_max, 8)
	var x := 0.0
	while x <= t_max + 1e-9:
		var px: float = to_px.call(x, 0.0).x
		draw_line(Vector2(px, plot.position.y), Vector2(px, plot.end.y), grid)
		draw_string(font, Vector2(px - 30, plot.end.y + 15), _tick(x, x_step), HORIZONTAL_ALIGNMENT_CENTER, 60, fs, axis_text)
		x += x_step
	draw_rect(plot, Color(1, 1, 1, 0.25), false)
	draw_string(font, Vector2(plot.position.x, size.y - 6), x_label, HORIZONTAL_ALIGNMENT_CENTER, plot.size.x, fs, axis_text)
	draw_string(font, Vector2(4, PAD_TOP - 8), y_label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, axis_text)

	# Linhas de referência
	for r in _refs:
		if is_inf(r["value"]) or is_nan(r["value"]):
			continue
		var py: float = to_px.call(0.0, r["value"]).y
		draw_dashed_line(Vector2(plot.position.x, py), Vector2(plot.end.x, py), r["color"], 1.5, 6.0)
		draw_string(font, Vector2(plot.end.x - 220, py - 4), r["label"], HORIZONTAL_ALIGNMENT_RIGHT, 216, fs - 1, r["color"])

	# Séries (decimadas para ~2 pontos por pixel) e marcadores de forma
	var stride := maxi(1, int(_t.size() / (plot.size.x * 2.0)))
	for s in _series:
		var values: PackedFloat64Array = s["values"]
		var pts := PackedVector2Array()
		for i in range(0, _t.size(), stride):
			pts.append(to_px.call(_t[i], values[i]))
		pts.append(to_px.call(_t[_t.size() - 1], values[_t.size() - 1]))
		draw_polyline(pts, s["color"], 2.0, true)
		var next_marker := plot.position.x + MARKER_SPACING * 0.5 * (1 + _series.find(s) % 2)
		for p in pts:
			if p.x >= next_marker:
				ShapeIcons.draw(self, s["shape"], p, 4.0, s["color"])
				next_marker += MARKER_SPACING

	# Legenda
	var lx := plot.position.x + 6.0
	for s in _series:
		ShapeIcons.draw(self, s["shape"], Vector2(lx + 5, PAD_TOP - 12), 4.5, s["color"])
		draw_string(font, Vector2(lx + 14, PAD_TOP - 7), s["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, s["color"])
		lx += 24.0 + font.get_string_size(s["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x

	# Cursor de tempo com valores
	if cursor_t >= 0.0:
		var cx: float = to_px.call(cursor_t, 0.0).x
		draw_line(Vector2(cx, plot.position.y), Vector2(cx, plot.end.y), Color(1, 1, 1, 0.6), 1.0)
		var idx := clampi(_t.bsearch(cursor_t + 1e-9) - 1, 0, _t.size() - 1)
		var ty := plot.position.y + 14.0
		var label_x := cx + 6.0 if cx < plot.end.x - 200.0 else cx - 196.0
		for s in _series:
			var v: float = s["values"][idx]
			var p: Vector2 = to_px.call(_t[idx], v)
			draw_circle(p, 3.5, s["color"])
			draw_string(font, Vector2(label_x, ty), "%s: %s" % [s["name"], Fmt.smart(v)], HORIZONTAL_ALIGNMENT_LEFT, 190, fs - 1, s["color"])
			ty += 14.0
