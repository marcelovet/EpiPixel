class_name AbmProfile
extends RefCounted
## Perfil de comportamento de uma espécie no ABM: como se move e quão heterogênea é
## a infecciosidade dos indivíduos. Distâncias em tiles, tempos em dias.

const MOVEMENT_NAMES := {
	"random_walk": AbmConfig.Movement.RANDOM_WALK,
	"well_mixed": AbmConfig.Movement.WELL_MIXED,
	"levy": AbmConfig.Movement.LEVY,
}

var movement: AbmConfig.Movement = AbmConfig.Movement.RANDOM_WALK
## Velocidade (tiles/dia) do passeio aleatório e dos voos de Lévy.
var speed: float = 5.0
## Desvio-padrão da mudança de direção do passeio aleatório (rad/√dia).
var turn_sd: float = 2.0
## Expoente α dos voos de Lévy: comprimentos L ~ Pareto, densidade ∝ L^(−α).
var levy_alpha: float = 2.0
## Dispersão k da infecciosidade individual ν ~ Gama(k, 1/k); 0 = todos iguais.
var dispersion_k: float = 0.0


## Perfil a partir do JSON de uma população; campos ausentes vêm de `base`.
static func from_dict(d: Dictionary, base: AbmProfile) -> AbmProfile:
	var p := base.copy()
	if d.has("movement") and MOVEMENT_NAMES.has(str(d["movement"])):
		p.movement = MOVEMENT_NAMES[str(d["movement"])]
	p.speed = float(d.get("speed", p.speed))
	p.turn_sd = float(d.get("turn_sd", p.turn_sd))
	p.levy_alpha = float(d.get("levy_alpha", p.levy_alpha))
	p.dispersion_k = float(d.get("dispersion_k", p.dispersion_k))
	return p


func copy() -> AbmProfile:
	var p := AbmProfile.new()
	p.movement = movement
	p.speed = speed
	p.turn_sd = turn_sd
	p.levy_alpha = levy_alpha
	p.dispersion_k = dispersion_k
	return p


## Identifica o que afeta a calibração (as posições, não a infecciosidade).
func movement_key() -> String:
	return "%d|%s|%s|%s" % [movement, speed, turn_sd, levy_alpha]
