class_name AbmConfig
extends RefCounted
## Configuração do ABM (independente do modelo compartimental).
## Distâncias em tiles, tempos em dias.

enum Movement { RANDOM_WALK, WELL_MIXED }
enum Kernel { STEP, TRIANGULAR }

## Limite de agentes do ABM (meta de desempenho: 2000 a 60 fps).
const MAX_AGENTS := 5000

var world_w: float = 32.0
var world_h: float = 18.0
## Raio de contato r.
var radius: float = 2.0
## Velocidade do passeio aleatório (tiles/dia).
var speed: float = 5.0
## Desvio-padrão da mudança de direção (rad/√dia).
var turn_sd: float = 2.0
var movement: Movement = Movement.RANDOM_WALK
var kernel: Kernel = Kernel.STEP
## Modo calibrado (β_c = r·C/c̄) ou livre (p por dia de contato).
var calibrated: bool = true
## Probabilidade de transmissão por dia de contato com um infeccioso (modo livre).
var p_contact: float = 0.0135
var replicas: int = 20
var seed: int = 1
## Aquecimento da calibração: passos de movimento e agentes focais por passo.
var warmup_steps: int = 30
var warmup_focal: int = 250


## Núcleo de distância w(d): degrau (1 se d ≤ r) ou triangular (1 − d/r).
func weight(d: float) -> float:
	if d > radius:
		return 0.0
	if kernel == Kernel.STEP:
		return 1.0
	return 1.0 - d / radius


func copy() -> AbmConfig:
	var c := AbmConfig.new()
	for prop in ["world_w", "world_h", "radius", "speed", "turn_sd", "movement", "kernel", "calibrated",
			"p_contact", "replicas", "seed", "warmup_steps", "warmup_focal"]:
		c.set(prop, get(prop))
	return c
