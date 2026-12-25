class_name WellMixed
extends MovementBehavior
## Mistura homogênea: posições novas e uniformes a cada passo (limite em que o ABM
## deve reproduzir a EDO).


func move(sim: AbmSim, members: PackedInt32Array, _dt: float) -> void:
	var w := sim.config.world_w
	var h := sim.config.world_h
	var rng := sim.rng.native
	var xs := sim.px
	var ys := sim.py
	for i in members:
		xs[i] = rng.randf() * w
		ys[i] = rng.randf() * h
	sim.px = xs
	sim.py = ys


func interpolates() -> bool:
	return false
