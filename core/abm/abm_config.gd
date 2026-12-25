class_name AbmConfig
extends RefCounted
## Configuração do ABM (independente do modelo compartimental).
## Distâncias em tiles, tempos em dias. Mobilidade e heterogeneidade ficam em um
## `AbmProfile` por espécie; `movement`, `speed`, `turn_sd` etc. são atalhos para o
## perfil da espécie 0 (o único com uma espécie).

enum Movement { RANDOM_WALK, WELL_MIXED, LEVY, CONFINED, ROUTINE, HERD, TERRITORY, NOCTURNAL }
enum Kernel { STEP, TRIANGULAR }
## O que a calibração mantém fixo num mapa com lugares (ver ContactBasis): os contatos
## médios, a transmissão por contato, ou cada um num tipo de par (dentro/entre espécies).
enum ContactRule { SAME_CONTACTS, MIXED, SAME_PER_CONTACT }

## Limite de agentes do ABM (meta de desempenho: 2000 a 60 fps).
const MAX_AGENTS := 5000
## Campo aberto: mundo e raio padrão. Também definem o "campo aberto" da calibração.
const OPEN_WIDTH := 32.0
const OPEN_HEIGHT := 18.0
const OPEN_RADIUS := 2.0

var world_w: float = OPEN_WIDTH
var world_h: float = OPEN_HEIGHT
## Raio de contato r.
var radius: float = OPEN_RADIUS
## Mapa com lugares (null = campo aberto). Compartilhado entre cópias: é imutável.
var map: WorldMap = null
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
var contact_rule: ContactRule = ContactRule.SAME_CONTACTS
## Probabilidade de transmissão por dia de contato com um infeccioso (modo livre).
var p_contact: float = 0.0135
## Medidas de controle (não mudar depois de iniciar uma simulação) e tipos de lugar
## fechados desde o início (para medir os contatos nessa situação).
var actions: Array[Intervention] = []
var closed_kinds: Array = []
## Limites de uma missão ("doses", "home_days", "culled"): a medida para antes de passar
## deles. Vazio = sem limite.
var budget: Dictionary = {}
## Fração das saídas que uma barreira sanitária impede desde o início (idem).
var barrier: float = 0.0
var replicas: int = 20
var seed: int = 1
## Seed da calibração, quando não é a da rodada (tentativas de uma missão); −1 = a mesma.
var calibration_seed: int = -1
## Aquecimento da calibração: passos de movimento e agentes focais por passo.
var warmup_steps: int = 30
var warmup_focal: int = 250


func seed_for_calibration() -> int:
	return calibration_seed if calibration_seed >= 0 else seed


## Troca o mapa: o tamanho do mundo e o raio de contato vêm dele (null = campo aberto).
func set_map(world: WorldMap) -> void:
	map = world
	world_w = world.width if world != null else OPEN_WIDTH
	world_h = world.height if world != null else OPEN_HEIGHT
	radius = world.radius if world != null else OPEN_RADIUS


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
	for prop in ["world_w", "world_h", "radius", "map", "kernel", "calibrated", "contact_rule",
			"p_contact", "replicas", "seed", "calibration_seed", "warmup_steps", "warmup_focal", "barrier"]:
		c.set(prop, get(prop))
	for a in actions:
		c.actions.append(a.copy())
	c.closed_kinds = closed_kinds.duplicate()
	c.budget = budget.duplicate()
	c.profiles.clear()
	for p in profiles:
		c.profiles.append(p.copy())
	return c
