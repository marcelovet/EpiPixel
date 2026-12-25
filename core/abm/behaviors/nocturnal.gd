class_name Nocturnal
extends PlaceBehavior
## Fauna noturna: de dia, no refúgio; à noite, busca alimento em torno dele, a uma
## distância com desvio-padrão night_range (Ornstein–Uhlenbeck, como em `Territory`).

const NIGHT_START := 19.0
const NIGHT_END := 5.0


func _residence_kind() -> WorldMap.Kind:
	return WorldMap.Kind.REFUGE


func max_step() -> float:
	return 0.1


static func is_active(time: float) -> bool:
	var hour := fposmod(time + 1e-9, 1.0) * 24.0
	return hour >= NIGHT_START or hour < NIGHT_END


## Quem surge à noite (t = 0 é meia-noite) já está fora do refúgio.
func reset_agent(sim: AbmSim, i: int) -> void:
	super(sim, i)
	if is_active(sim.move_clock):
		var center := sim.config.map.rect(home[i]).get_center()
		zone[i] = -1
		sim.px[i] = pingpong(center.x + profile.night_range * sim.rng.randfn(), sim.config.world_w)
		sim.py[i] = pingpong(center.y + profile.night_range * sim.rng.randfn(), sim.config.world_h)


func move(sim: AbmSim, members: PackedInt32Array, dt: float) -> void:
	if not is_active(sim.move_clock + dt):
		var targets := PackedInt32Array()
		for i in members:
			targets.append(home[i])
		_walk(sim, members, targets, dt)
		return
	var sd := maxf(profile.night_range, 1e-6)
	var keep := exp(-profile.speed / sd * dt)
	var noise := sd * sqrt(1.0 - keep * keep)
	var map := sim.config.map
	var w := sim.config.world_w
	var h := sim.config.world_h
	var rng := sim.rng.native
	var xs := sim.px
	var ys := sim.py
	var zones := zone
	var homes := home
	var left := map.x0
	var top := map.y0
	var right := map.x1
	var bottom := map.y1
	for i in members:
		var z := homes[i]
		var cx := 0.5 * (left[z] + right[z])
		var cy := 0.5 * (top[z] + bottom[z])
		if zones[i] == z:
			# Primeira hora da noite: a saída cabe num passo.
			zones[i] = -1
			xs[i] = pingpong(cx + sd * rng.randfn(), w)
			ys[i] = pingpong(cy + sd * rng.randfn(), h)
		else:
			xs[i] = pingpong(cx + (xs[i] - cx) * keep + noise * rng.randfn(), w)
			ys[i] = pingpong(cy + (ys[i] - cy) * keep + noise * rng.randfn(), h)
