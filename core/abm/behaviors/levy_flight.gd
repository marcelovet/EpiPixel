class_name LevyFlight
extends MovementBehavior
## Voos de Lévy: o agente segue em linha reta por um comprimento L ~ Pareto(ℓ_min, α)
## (densidade ∝ L^(−α)), à velocidade do perfil, e então sorteia nova direção e novo
## comprimento. Voos longos e raros aproximam o ABM da mistura homogênea.

## Comprimento mínimo de um voo (tiles).
const MIN_FLIGHT := 0.5
## α é mantido acima deste valor (α ≤ 1 não tem distribuição normalizável).
const MIN_ALPHA := 1.05


func reset_agent(sim: AbmSim, i: int) -> void:
	sim.flight_left[i] = 0.0


func move(sim: AbmSim, members: PackedInt32Array, dt: float) -> void:
	var dist := profile.speed * dt
	var alpha := maxf(MIN_ALPHA, profile.levy_alpha)
	var cap := 2.0 * maxf(sim.config.world_w, sim.config.world_h)
	var rng := sim.rng.native
	var headings := sim.heading
	var left := sim.flight_left
	var angles := PackedFloat64Array()
	angles.resize(members.size())
	for k in members.size():
		var i := members[k]
		if left[i] <= 0.0:
			headings[i] = rng.randf() * TAU
			var u := 1.0 - rng.randf()
			left[i] = minf(MIN_FLIGHT * pow(u, -1.0 / (alpha - 1.0)), cap)
		angles[k] = headings[i]
		left[i] -= dist
	sim.flight_left = left
	_advance_all(sim, members, angles, dist)
