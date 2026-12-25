class_name Territory
extends MovementBehavior
## Território: o animal vagueia em torno de um centro próprio (processo de
## Ornstein–Uhlenbeck, solução exata a cada passo), com saídas exploratórias a pontos ao
## acaso do mundo. Em regime, cada coordenada é Normal(centro, home_range). Dispensa mapa.

## Por agente (índice do AbmSim): centro do território e, em saída, o centro provisório.
var center_x := PackedFloat32Array()
var center_y := PackedFloat32Array()
var _trip_x := PackedFloat32Array()
var _trip_y := PackedFloat32Array()
var _away := PackedByteArray()


func prepare(sim: AbmSim, g: int) -> void:
	for arr in [center_x, center_y, _trip_x, _trip_y, _away]:
		arr.resize(sim.n)
	for i in sim.members[g]:
		center_x[i] = sim.rng.randf() * sim.config.world_w
		center_y[i] = sim.rng.randf() * sim.config.world_h


func reset_agent(sim: AbmSim, i: int) -> void:
	_away[i] = 0
	sim.px[i] = pingpong(center_x[i] + profile.home_range * sim.rng.randfn(), sim.config.world_w)
	sim.py[i] = pingpong(center_y[i] + profile.home_range * sim.rng.randfn(), sim.config.world_h)


func move(sim: AbmSim, members: PackedInt32Array, dt: float) -> void:
	var sd := maxf(profile.home_range, 1e-6)
	# Volta ao centro em cerca de home_range/speed dias.
	var keep := exp(-profile.speed / sd * dt)
	var noise := sd * sqrt(1.0 - keep * keep)
	var leaving := 1.0 - exp(-profile.trip_rate * (1.0 - barrier) * dt)
	var returning := 1.0 - exp(-dt / maxf(profile.trip_days, 1e-6))
	var w := sim.config.world_w
	var h := sim.config.world_h
	var rng := sim.rng.native
	var xs := sim.px
	var ys := sim.py
	var cxs := center_x
	var cys := center_y
	var txs := _trip_x
	var tys := _trip_y
	var away := _away
	for i in members:
		var jump := false
		if away[i] == 1:
			if rng.randf() < returning:
				away[i] = 0
				jump = true
		elif rng.randf() < leaving:
			away[i] = 1
			txs[i] = rng.randf() * w
			tys[i] = rng.randf() * h
			jump = true
		var cx := txs[i] if away[i] == 1 else cxs[i]
		var cy := tys[i] if away[i] == 1 else cys[i]
		if jump:
			xs[i] = pingpong(cx + sd * rng.randfn(), w)
			ys[i] = pingpong(cy + sd * rng.randfn(), h)
		else:
			xs[i] = pingpong(cx + (xs[i] - cx) * keep + noise * rng.randfn(), w)
			ys[i] = pingpong(cy + (ys[i] - cy) * keep + noise * rng.randfn(), h)
