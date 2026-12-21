class_name AbmConfig
extends RefCounted
## Configuração do ABM (independente do modelo compartimental).
## Distâncias em tiles, tempos em dias. Mobilidade e heterogeneidade ficam em um
## `AbmProfile` por espécie; `movement`, `speed`, `turn_sd` etc. são atalhos para o
## perfil da espécie 0 (o único com uma espécie).

enum Movement { RANDOM_WALK, WELL_MIXED, LEVY }
enum Kernel { STEP, TRIANGULAR }

## Limite de agentes do ABM (meta de desempenho: 2000 a 60 fps).
const MAX_AGENTS := 5000

var world_w: float = 32.0
var world_h: float = 18.0
## Raio de contato r.
var radius: float = 2.0
## Perfis por espécie (ao menos um).
var profiles: Array[AbmProfile] = [AbmProfile.new()]
var movement: Movement:
	get:
		return profiles[0].movement
	set(value):
		profiles[0].movement = value
var speed: float:
	get:
		return profiles[0].speed
	set(value):
		profiles[0].speed = value
var turn_sd: float:
	get:
		return profiles[0].turn_sd
	set(value):
		profiles[0].turn_sd = value
var levy_alpha: float:
	get:
		return profiles[0].levy_alpha
	set(value):
		profiles[0].levy_alpha = value
var dispersion_k: float:
	get:
		return profiles[0].dispersion_k
	set(value):
		profiles[0].dispersion_k = value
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


## Perfil da espécie g (o da espécie 0 se não houver um próprio).
func profile(g: int) -> AbmProfile:
	return profiles[g] if g < profiles.size() else profiles[0]


## Garante `count` perfis, copiando o último para as espécies novas.
func ensure_profiles(count: int) -> void:
	while profiles.size() < count:
		profiles.append(profiles[profiles.size() - 1].copy())


func copy() -> AbmConfig:
	var c := AbmConfig.new()
	for prop in ["world_w", "world_h", "radius", "kernel", "calibrated",
			"p_contact", "replicas", "seed", "warmup_steps", "warmup_focal"]:
		c.set(prop, get(prop))
	c.profiles.clear()
	for p in profiles:
		c.profiles.append(p.copy())
	return c
