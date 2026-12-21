class_name SpatialHash
extends RefCounted
## Grade uniforme para busca de vizinhos (célula ≈ raio de contato).
## Reconstruída a cada passo por contagem (counting sort), sem alocação:
## os agentes da célula c ficam em cell_items[cell_start[c] .. cell_start[c+1]).

var width: float
var height: float
var cell_size: float
var cols: int
var rows: int
var cell_start := PackedInt32Array()
var cell_items := PackedInt32Array()
var _cell_of := PackedInt32Array()
var _fill := PackedInt32Array()


func _init(world_width: float, world_height: float, cell: float) -> void:
	width = world_width
	height = world_height
	cell_size = maxf(cell, 1e-3)
	cols = maxi(1, int(ceil(width / cell_size)))
	rows = maxi(1, int(ceil(height / cell_size)))
	cell_start.resize(cols * rows + 1)
	_fill.resize(cols * rows)


func cell_of(x: float, y: float) -> Vector2i:
	return Vector2i(clampi(int(x / cell_size), 0, cols - 1), clampi(int(y / cell_size), 0, rows - 1))


func build(px: PackedFloat32Array, py: PackedFloat32Array) -> void:
	var n := px.size()
	if cell_items.size() != n:
		cell_items.resize(n)
		_cell_of.resize(n)
	cell_start.fill(0)
	for i in n:
		var cx := clampi(int(px[i] / cell_size), 0, cols - 1)
		var cy := clampi(int(py[i] / cell_size), 0, rows - 1)
		var c := cy * cols + cx
		_cell_of[i] = c
		cell_start[c + 1] += 1
	for c in cols * rows:
		cell_start[c + 1] += cell_start[c]
		_fill[c] = cell_start[c]
	for i in n:
		var c := _cell_of[i]
		cell_items[_fill[c]] = i
		_fill[c] += 1


## Índices dos pontos a distância ≤ radius de (x, y), incluindo o próprio ponto.
func query(x: float, y: float, radius: float, px: PackedFloat32Array, py: PackedFloat32Array) -> PackedInt32Array:
	var out := PackedInt32Array()
	var r2 := radius * radius
	var lo := cell_of(x - radius, y - radius)
	var hi := cell_of(x + radius, y + radius)
	for cy in range(lo.y, hi.y + 1):
		for cx in range(lo.x, hi.x + 1):
			var c := cy * cols + cx
			for k in range(cell_start[c], cell_start[c + 1]):
				var j := cell_items[k]
				var dx := px[j] - x
				var dy := py[j] - y
				if dx * dx + dy * dy <= r2:
					out.append(j)
	return out
