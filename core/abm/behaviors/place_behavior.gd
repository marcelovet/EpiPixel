class_name PlaceBehavior
extends MovementBehavior
## Base dos comportamentos com lugares: cada agente está numa zona do mapa, anda ao acaso
## dentro dela e, ao trocar de zona, aparece num ponto sorteado da nova (a viagem cabe num
## passo). As subclasses decidem a zona de cada um.

## Por agente (índice do AbmSim): zona de residência e zona atual.
var home := PackedInt32Array()
var zone := PackedInt32Array()


func residences() -> PackedInt32Array:
	return home


func _residence_kind() -> WorldMap.Kind:
	return WorldMap.Kind.HOME


func prepare(sim: AbmSim, g: int) -> void:
	var members := sim.members[g]
	var assigned := sim.config.map.assign(_residence_kind(), sim.rules.species_id(g), members.size(), sim.rng)
	home.resize(sim.n)
	zone.resize(sim.n)
	for k in members.size():
		home[members[k]] = assigned[k]
		zone[members[k]] = assigned[k]


## Quem nasce (ou é reposto) começa em casa.
func reset_agent(sim: AbmSim, i: int) -> void:
	var map := sim.config.map
	var z := home[i]
	zone[i] = z
	sim.px[i] = lerpf(map.x0[z], map.x1[z], sim.rng.randf())
	sim.py[i] = lerpf(map.y0[z], map.y1[z], sim.rng.randf())


## Leva cada members[k] à zona targets[k]: sorteia a posição se mudou de zona; senão, um
## passo do passeio aleatório com reflexão nas paredes. Arrays locais: ver `_advance_all`.
## Com `angles`, a direção de cada um já vem decidida (rebanho).
func _walk(sim: AbmSim, members: PackedInt32Array, targets: PackedInt32Array, dt: float,
		angles: PackedFloat64Array = PackedFloat64Array()) -> void:
	var dist := profile.speed * dt
	var sd := profile.turn_sd * sqrt(dt)
	var map := sim.config.map
	var left := map.x0
	var top := map.y0
	var right := map.x1
	var bottom := map.y1
	var rng := sim.rng.native
	var xs := sim.px
	var ys := sim.py
	var headings := sim.heading
	var zones := zone
	for k in members.size():
		var i := members[k]
		var z := targets[k]
		var x := left[z]
		var y := top[z]
		var w := right[z] - x
		var h := bottom[z] - y
		if z != zones[i]:
			zones[i] = z
			xs[i] = x + rng.randf() * w
			ys[i] = y + rng.randf() * h
			continue
		var a := headings[i] + sd * rng.randfn() if angles.is_empty() else angles[k]
		var dx := xs[i] - x + cos(a) * dist
		var dy := ys[i] - y + sin(a) * dist
		# Reflexão exata, mesmo se o passo for maior que a zona.
		if (dx < 0.0 or dx >= w) and int(floorf(dx / w)) % 2 != 0:
			a = PI - a
		if (dy < 0.0 or dy >= h) and int(floorf(dy / h)) % 2 != 0:
			a = -a
		xs[i] = x + pingpong(dx, w)
		ys[i] = y + pingpong(dy, h)
		headings[i] = fposmod(a, TAU)
	sim.px = xs
	sim.py = ys
	sim.heading = headings
	zone = zones
