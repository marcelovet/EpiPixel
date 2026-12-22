class_name MovementBehavior
extends RefCounted
## Estratégia de movimento de um grupo de agentes (perfil de uma espécie). Atua sobre
## os arrays do `AbmSim` para os índices em `members`, a cada passo de duração dt.

var profile: AbmProfile


func _init(p: AbmProfile) -> void:
	profile = p


static func for_profile(p: AbmProfile) -> MovementBehavior:
	match p.movement:
		AbmConfig.Movement.WELL_MIXED:
			return WellMixed.new(p)
		AbmConfig.Movement.LEVY:
			return LevyFlight.new(p)
	return RandomWalk.new(p)


## Prepara o estado de um agente novo (início ou renascimento).
func reset_agent(_sim: AbmSim, _i: int) -> void:
	pass


func move(_sim: AbmSim, _members: PackedInt32Array, _dt: float) -> void:
	pass


## Se o desenho deve interpolar entre as posições de dois passos.
func interpolates() -> bool:
	return true


## Avança cada agente members[k] uma distância `dist` na direção angles[k], refletindo
## nas bordas. Um laço só, com arrays locais: acessar `sim.px[i]` ou chamar uma função
## por agente faz as threads das réplicas disputarem recursos do interpretador e deixa
## o movimento ~10× mais lento em paralelo (test_movement_scales_with_threads).
func _advance_all(sim: AbmSim, members: PackedInt32Array, angles: PackedFloat64Array, dist: float) -> void:
	var w := sim.config.world_w
	var h := sim.config.world_h
	var xs := sim.px
	var ys := sim.py
	var headings := sim.heading
	for k in members.size():
		var i := members[k]
		var a := angles[k]
		var x := xs[i] + cos(a) * dist
		var y := ys[i] + sin(a) * dist
		if x < 0.0:
			x = -x
			a = PI - a
		elif x > w:
			x = 2.0 * w - x
			a = PI - a
		if y < 0.0:
			y = -y
			a = -a
		elif y > h:
			y = 2.0 * h - y
			a = -a
		xs[i] = clampf(x, 0.0, w)
		ys[i] = clampf(y, 0.0, h)
		headings[i] = fposmod(a, TAU)
	sim.px = xs
	sim.py = ys
	sim.heading = headings
