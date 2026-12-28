class_name ShapeIcons
extends RefCounted
## Desenha a forma associada a cada compartimento. Cor **e** forma codificam o
## estado, para que o gráfico e o diagrama sejam legíveis por daltônicos.


static func draw(canvas: CanvasItem, shape: String, center: Vector2, radius: float, color: Color, outline: Color = Color(0, 0, 0, 0.8)) -> void:
	var pts := PackedVector2Array()
	match shape:
		"circle":
			canvas.draw_circle(center, radius, color)
			canvas.draw_arc(center, radius, 0.0, TAU, 16, outline, 1.0)
			return
		"triangle":
			for i in 3:
				var a := -PI / 2.0 + i * TAU / 3.0
				pts.append(center + Vector2(cos(a), sin(a)) * radius * 1.15)
		"square":
			var r := radius * 0.85
			pts = PackedVector2Array([center + Vector2(-r, -r), center + Vector2(r, -r),
				center + Vector2(r, r), center + Vector2(-r, r)])
		"diamond":
			pts = PackedVector2Array([center + Vector2(0, -radius * 1.1), center + Vector2(radius * 1.1, 0),
				center + Vector2(0, radius * 1.1), center + Vector2(-radius * 1.1, 0)])
		"cross", "x":
			var a := radius
			var b := radius * 0.38
			pts = PackedVector2Array([Vector2(-b, -a), Vector2(b, -a), Vector2(b, -b), Vector2(a, -b),
				Vector2(a, b), Vector2(b, b), Vector2(b, a), Vector2(-b, a), Vector2(-b, b),
				Vector2(-a, b), Vector2(-a, -b), Vector2(-b, -b)])
			for i in pts.size():
				pts[i] = center + (pts[i].rotated(PI / 4.0) if shape == "x" else pts[i])
		"hexagon":
			for i in 6:
				var a := i * TAU / 6.0
				pts.append(center + Vector2(cos(a), sin(a)) * radius)
	canvas.draw_colored_polygon(pts, color)
	var closed := pts.duplicate()
	closed.append(pts[0])
	canvas.draw_polyline(closed, outline, 1.0)
