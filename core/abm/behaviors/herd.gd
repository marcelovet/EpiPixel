class_name Herd
extends PlaceBehavior
## Rebanho (boids; Reynolds, 1987) dentro do pasto: cada animal ajusta a direção para se
## aproximar do centro dos vizinhos (coesão), acompanhar a direção deles (alinhamento) e
## não ficar perto demais (separação), com o ruído do passeio aleatório.

## Companhia suficiente: a coesão diminui com o número de vizinhos e cessa neste. Sem o
## limite, os grupos se fundiriam sem parar, e os contatos nunca chegariam a um regime.
const ENOUGH_COMPANY := 14
## Distância de separação, como fração do raio de percepção.
const PERSONAL_SPACE := 0.25
## Dias de movimento antes de t = 0, para o rebanho começar já formado.
const SETTLE_DAYS := 15

var _targets := PackedInt32Array()
var _hash: SpatialHash
## Metade do rebanho olha os vizinhos em cada passo, alternando (custo); a outra segue.
var _turn: int = 0


func prepare(sim: AbmSim, g: int) -> void:
	super(sim, g)
	for i in sim.members[g]:
		_targets.append(home[i])
	_hash = SpatialHash.new(sim.config.world_w, sim.config.world_h, profile.perception)


func settle_days() -> int:
	return SETTLE_DAYS


func move(sim: AbmSim, members: PackedInt32Array, dt: float) -> void:
	var count := members.size()
	var xs := PackedFloat32Array()
	var ys := PackedFloat32Array()
	var hs := PackedFloat32Array()
	xs.resize(count)
	ys.resize(count)
	hs.resize(count)
	var cosines := PackedFloat32Array()
	var sines := PackedFloat32Array()
	cosines.resize(count)
	sines.resize(count)
	var all_x := sim.px
	var all_y := sim.py
	var all_h := sim.heading
	for k in count:
		var i := members[k]
		xs[k] = all_x[i]
		ys[k] = all_y[i]
		hs[k] = all_h[i]
		cosines[k] = cos(hs[k])
		sines[k] = sin(hs[k])
	_hash.build(xs, ys)
	var starts := _hash.cell_start
	var items := _hash.cell_items
	var cols := _hash.cols
	var rows := _hash.rows
	var r := profile.perception
	var near := PERSONAL_SPACE * r
	var wc := profile.cohesion
	var wa := profile.alignment
	var ws := profile.separation
	var sd := profile.turn_sd * sqrt(dt)
	var targets := _targets
	var rng := sim.rng
	var angles := PackedFloat64Array()
	angles.resize(count)
	_turn = 1 - _turn
	for k in count:
		if k % 2 != _turn:
			angles[k] = hs[k] + sd * rng.randfn()
			continue
		var x := xs[k]
		var y := ys[k]
		var seen := 0
		var cx := 0.0
		var cy := 0.0
		var ax := 0.0
		var ay := 0.0
		var sx := 0.0
		var sy := 0.0
		var col := clampi(int(x / r), 0, cols - 1)
		var row := clampi(int(y / r), 0, rows - 1)
		for gy in range(maxi(row - 1, 0), mini(row + 2, rows)):
			for gx in range(maxi(col - 1, 0), mini(col + 2, cols)):
				var c := gy * cols + gx
				for q in range(starts[c], starts[c + 1]):
					var j := items[q]
					if j == k or targets[j] != targets[k]:
						continue
					var dx := xs[j] - x
					var dy := ys[j] - y
					var d2 := dx * dx + dy * dy
					if d2 > r * r:
						continue
					if d2 < near * near and d2 > 1e-12:
						var d := sqrt(d2)
						sx -= dx / d * (1.0 - d / near)
						sy -= dy / d * (1.0 - d / near)
					seen += 1
					cx += dx
					cy += dy
					ax += cosines[j]
					ay += sines[j]
		var a: float = hs[k]
		if seen > 0:
			var pull := wc * maxf(0.0, 1.0 - float(seen) / ENOUGH_COMPANY) / (seen * r)
			var vx := cosines[k] + pull * cx + wa * ax / seen + ws * sx
			var vy := sines[k] + pull * cy + wa * ay / seen + ws * sy
			a = atan2(vy, vx)
		angles[k] = a + sd * rng.randfn()
	_walk(sim, members, targets, dt, angles)


func _residence_kind() -> WorldMap.Kind:
	return WorldMap.Kind.PASTURE
