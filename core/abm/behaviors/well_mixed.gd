class_name WellMixed
extends MovementBehavior
## Mistura homogênea: posições novas e uniformes a cada passo (limite em que o ABM
## deve reproduzir a EDO).


func move(sim: AbmSim, members: PackedInt32Array, _dt: float) -> void:
	for i in members:
		sim.px[i] = sim.rng.randf() * sim.config.world_w
		sim.py[i] = sim.rng.randf() * sim.config.world_h


func interpolates() -> bool:
	return false
