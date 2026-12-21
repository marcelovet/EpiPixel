class_name RandomWalk
extends MovementBehavior
## Passeio aleatório correlacionado: velocidade constante e direção que muda por um
## ruído normal de desvio turn_sd·√dt a cada passo.


func move(sim: AbmSim, members: PackedInt32Array, dt: float) -> void:
	var dist := profile.speed * dt
	var sd := profile.turn_sd * sqrt(dt)
	for i in members:
		MovementBehavior.advance(sim, i, dist, sim.heading[i] + sd * sim.rng.randfn())
