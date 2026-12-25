class_name RandomWalk
extends MovementBehavior
## Passeio aleatório correlacionado: velocidade constante e direção que muda por um
## ruído normal de desvio turn_sd·√dt a cada passo.


func move(sim: AbmSim, members: PackedInt32Array, dt: float) -> void:
	var dist := profile.speed * dt
	var sd := profile.turn_sd * sqrt(dt)
	var rng := sim.rng.native
	var headings := sim.heading
	var angles := PackedFloat64Array()
	angles.resize(members.size())
	for k in members.size():
		angles[k] = headings[members[k]] + sd * rng.randfn()
	_advance_all(sim, members, angles, dist)
