class_name CompartmentDiagram
extends Control
## Diagrama compartimental gerado automaticamente a partir da definição.
## Compartimentos em linha, na ordem do JSON; transições para a direita
## adjacentes em linha reta, saltos para a frente em arco por cima e
## transições para trás em arco por baixo. Nascimentos entram pela esquerda
## (∅ →) e mortes saem para baixo (→ ∅). A espessura de cada seta é
## proporcional ao fluxo no instante do cursor.

const BOX := Vector2(52, 32)

var definition: ModelDefinition
var density: bool = false
var _active := []
var _labels := PackedStringArray()
var _fluxes := PackedFloat64Array()
var _flux_scale: float = 1.0
var _totals := PackedFloat64Array()


func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_PASS


func setup(def: ModelDefinition, params: Dictionary, use_density: bool) -> void:
	definition = def
	density = use_density
	_active.clear()
	_labels.clear()
	for t in def.transitions:
		_active.append(EquationText.is_active(def, t, params))
		_labels.append(EquationText.flux_label(def, t, density))
	queue_redraw()


## `fluxes`: um por transição; `scale`: maior fluxo da trajetória (normalização).
func set_state(fluxes: PackedFloat64Array, scale: float, totals: PackedFloat64Array) -> void:
	_fluxes = fluxes
	_flux_scale = maxf(scale, 1e-12)
	_totals = totals
	queue_redraw()


func _centers() -> Array[Vector2]:
	var out: Array[Vector2] = []
	var n := definition.compartments.size()
	var left := 40.0 + BOX.x * 0.5
	var right := size.x - 16.0 - BOX.x * 0.5
	var y := size.y * 0.5
	for i in n:
		var x := left if n == 1 else lerpf(left, right, float(i) / (n - 1))
		out.append(Vector2(x, y))
	return out


func _draw() -> void:
	if definition == null:
		return
	var font := get_theme_default_font()
	var centers := _centers()
	var label_color := Color(0.9, 0.92, 0.96)
	var death_drawn := {}
	for ti in definition.transitions.size():
		if not _active[ti]:
			continue
		var t := definition.transitions[ti]
		var width := 1.5
		if ti < _fluxes.size():
			width += 6.0 * clampf(_fluxes[ti] / _flux_scale, 0.0, 1.0)
		var color := Color(0.85, 0.87, 0.92, 0.9)
		match t.type:
			TransitionDef.Type.BIRTH:
				var c := centers[definition.compartment_index(t.to_id)]
				var start := Vector2(8, c.y - 40)
				var end := c + Vector2(-BOX.x * 0.5, -8)
				draw_string(font, start + Vector2(-2, -4), "∅", HORIZONTAL_ALIGNMENT_LEFT, -1, Settings.font(14), label_color)
				_arrow(PackedVector2Array([start, Vector2(start.x + 10, end.y), end]), width, color)
				_label(font, _labels[ti], Vector2(start.x + 2, c.y - 54))
			TransitionDef.Type.DEATH:
				var c := centers[definition.compartment_index(t.from_id)]
				var start := c + Vector2(0, BOX.y * 0.5)
				var end := start + Vector2(0, 20)
				_arrow(PackedVector2Array([start, end]), width, color)
				if not death_drawn.has("any"):
					_label(font, EquationText.rate_symbol(definition, t) + " (→ ∅)", end + Vector2(6, 10))
					death_drawn["any"] = true
			_:
				var i := definition.compartment_index(t.from_id)
				var j := definition.compartment_index(t.to_id)
				var a := centers[i]
				var b := centers[j]
				var pts := PackedVector2Array()
				var label_pos := Vector2()
				if j == i + 1:
					pts = PackedVector2Array([a + Vector2(BOX.x * 0.5, 0), b - Vector2(BOX.x * 0.5, 0)])
					# Acima das caixas, para não cobri-las quando o espaço é estreito.
					label_pos = (pts[0] + pts[1]) * 0.5 + Vector2(0, -BOX.y * 0.5 - 22)
				else:
					var span := absi(j - i)
					var above := j > i
					var side := -1.0 if above else 1.0
					var p0 := a + Vector2(10.0 * (1.0 if above else -1.0), side * BOX.y * 0.5)
					var p1 := b + Vector2(-10.0 * (1.0 if above else -1.0), side * BOX.y * 0.5)
					# Altura do arco cresce com o salto, separando arcos e rótulos.
					var apex := 20.0 + 14.0 * span
					var ctrl := (p0 + p1) * 0.5 + Vector2(0, side * 2.0 * apex)
					for k in 21:
						var s := k / 20.0
						pts.append(p0.lerp(ctrl, s).lerp(ctrl.lerp(p1, s), s))
					label_pos = pts[10] + Vector2(0, side * 9.0)
				_arrow(pts, width, color)
				_label(font, _labels[ti], label_pos)
	for ci in definition.compartments.size():
		var c := definition.compartments[ci]
		var rect := Rect2(centers[ci] - BOX * 0.5, BOX)
		draw_rect(rect, c.color.darkened(0.55))
		draw_rect(rect, c.color, false, 2.0)
		ShapeIcons.draw(self, c.shape, rect.position + Vector2(12, BOX.y * 0.5), 6.0, c.color)
		draw_string(font, rect.position + Vector2(22, BOX.y * 0.5 + 6), c.id, HORIZONTAL_ALIGNMENT_LEFT, BOX.x - 24, 17, Color.WHITE)
		if ci < _totals.size():
			draw_string(font, rect.position + Vector2(0, -5), Fmt.smart(_totals[ci]), HORIZONTAL_ALIGNMENT_CENTER, BOX.x, Settings.font(11), c.color.lightened(0.3))


func _arrow(pts: PackedVector2Array, width: float, color: Color) -> void:
	draw_polyline(pts, color, width, true)
	var tip := pts[pts.size() - 1]
	var dir := (tip - pts[pts.size() - 2]).normalized()
	var normal := Vector2(-dir.y, dir.x)
	var head := 6.0 + width
	draw_colored_polygon(PackedVector2Array([tip + dir * 2.0, tip - dir * head + normal * head * 0.55,
		tip - dir * head - normal * head * 0.55]), color)


func _label(font: Font, text: String, center: Vector2) -> void:
	var fs := Settings.font(12)
	var sz := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
	var rect := Rect2(center - Vector2(sz.x * 0.5 + 3, sz.y * 0.5 + 1), sz + Vector2(6, 2))
	draw_rect(rect, Color(0.1, 0.11, 0.15, 0.85))
	draw_string(font, Vector2(rect.position.x + 3, center.y + sz.y * 0.3), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.98, 0.84, 0.45))
