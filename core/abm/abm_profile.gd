class_name AbmProfile
extends RefCounted
## Perfil de comportamento de uma espécie no ABM: como se move e quão heterogênea é
## a infecciosidade dos indivíduos. Distâncias em tiles, tempos em dias.

const MOVEMENT_NAMES := {
	"random_walk": AbmConfig.Movement.RANDOM_WALK,
	"well_mixed": AbmConfig.Movement.WELL_MIXED,
	"levy": AbmConfig.Movement.LEVY,
	"confined": AbmConfig.Movement.CONFINED,
	"routine": AbmConfig.Movement.ROUTINE,
	"herd": AbmConfig.Movement.HERD,
	"territory": AbmConfig.Movement.TERRITORY,
	"nocturnal": AbmConfig.Movement.NOCTURNAL,
}
## Parâmetros próprios de cada comportamento (lidos do JSON com o mesmo nome).
const FIELDS := {
	AbmConfig.Movement.ROUTINE: ["work_start", "work_end", "schedule_sd", "deviation", "school_share", "market_share",
		"market_hours"],
	AbmConfig.Movement.HERD: ["cohesion", "alignment", "separation", "perception", "company"],
	AbmConfig.Movement.TERRITORY: ["home_range", "trip_rate", "trip_days"],
	AbmConfig.Movement.NOCTURNAL: ["night_range"],
}

var movement: AbmConfig.Movement = AbmConfig.Movement.RANDOM_WALK
## Velocidade (tiles/dia) do passeio aleatório, dos voos de Lévy e dentro dos lugares.
var speed: float = 5.0
## Desvio-padrão da mudança de direção do passeio aleatório (rad/√dia).
var turn_sd: float = 2.0
## Expoente α dos voos de Lévy: comprimentos L ~ Pareto, densidade ∝ L^(−α).
var levy_alpha: float = 2.0
## Dispersão k da infecciosidade individual ν ~ Gama(k, 1/k); 0 = todos iguais.
var dispersion_k: float = 0.0
## Rotina: horas de saída e de volta e o desvio-padrão delas entre pessoas e dias (h).
var work_start: float = 8.0
var work_end: float = 17.0
var schedule_sd: float = 1.0
## Probabilidade de, num dia, ir a um lugar qualquer em vez do habitual.
var deviation: float = 0.05
## Fração que vai à escola em vez do trabalho (se o mapa tiver escola).
var school_share: float = 0.25
## Probabilidade diária de passar no mercado depois do trabalho, e por quantas horas.
var market_share: float = 0.3
var market_hours: float = 2.0
## Rebanho: pesos das três regras e raio de percepção (tiles).
var cohesion: float = 4.0
var alignment: float = 0.3
var separation: float = 1.0
var perception: float = 3.0
## Companhia suficiente: a coesão diminui com o número de vizinhos e cessa neste. Sem o
## limite, os grupos se fundiriam sem parar, e os contatos nunca chegariam a um regime.
var company: float = 14.0
## Território: desvio-padrão da posição em torno do centro (tiles), saídas por dia e duração.
var home_range: float = 2.0
var trip_rate: float = 0.1
var trip_days: float = 0.5
## Fauna noturna: desvio-padrão da distância ao refúgio à noite (tiles).
var night_range: float = 10.0


## Perfil a partir do JSON de uma população; campos ausentes vêm de `base`.
static func from_dict(d: Dictionary, base: AbmProfile) -> AbmProfile:
	var p := base.copy()
	if d.has("movement") and MOVEMENT_NAMES.has(str(d["movement"])):
		p.movement = MOVEMENT_NAMES[str(d["movement"])]
	p.speed = float(d.get("speed", p.speed))
	p.turn_sd = float(d.get("turn_sd", p.turn_sd))
	p.levy_alpha = float(d.get("levy_alpha", p.levy_alpha))
	p.dispersion_k = float(d.get("dispersion_k", p.dispersion_k))
	for fields: Array in FIELDS.values():
		for field: String in fields:
			p.set(field, float(d.get(field, p.get(field))))
	return p


func to_dict() -> Dictionary:
	var d := {"movement": MOVEMENT_NAMES.find_key(movement), "speed": speed, "turn_sd": turn_sd, "levy_alpha": levy_alpha,
		"dispersion_k": dispersion_k}
	for fields: Array in FIELDS.values():
		for field: String in fields:
			d[field] = get(field)
	return d


func copy() -> AbmProfile:
	var p := AbmProfile.new()
	p.movement = movement
	p.speed = speed
	p.turn_sd = turn_sd
	p.levy_alpha = levy_alpha
	p.dispersion_k = dispersion_k
	for fields: Array in FIELDS.values():
		for field: String in fields:
			p.set(field, get(field))
	return p


## Identifica o que afeta a calibração (as posições, não a infecciosidade).
func movement_key() -> String:
	var key := "%d|%s|%s|%s" % [movement, speed, turn_sd, levy_alpha]
	for field: String in FIELDS.get(movement, []):
		key += "|%s" % get(field)
	return key
