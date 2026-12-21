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


## Avança o agente i em linha reta na direção `heading[i]`, refletindo nas bordas.
static func advance(sim: AbmSim, i: int, dist: float, angle: float) -> void:
	var w := sim.config.world_w
	var h := sim.config.world_h
	var a := angle
	var x := sim.px[i] + cos(a) * dist
	var y := sim.py[i] + sin(a) * dist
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
	sim.px[i] = clampf(x, 0.0, w)
	sim.py[i] = clampf(y, 0.0, h)
	sim.heading[i] = fposmod(a, TAU)
