class_name Intervention
extends RefCounted
## Uma medida, um comportamento ou um evento na linha do tempo: decidida no dia `start`, vale a partir de
## start + delay, por `duration` dias. Ver docs/EQUACOES.md §10.

enum Kind { VACCINATION, MASK, ISOLATION, CLOSURE, CULLING, SELF_ISOLATION, FEAR, BARRIER, TRAVELLERS, GATHERING, TRANSIT }

const KIND_IDS := ["vaccination", "mask", "isolation", "closure", "culling",
	"self_isolation", "fear", "barrier", "travellers", "gathering", "transit"]
const FIELDS := ["start", "delay", "duration", "coverage", "efficacy", "rate", "stock", "fatigue", "threshold", "lag"]

var kind: Kind
## Espécie alvo (−1 = todas).
var species: int = -1
var start: float = 20.0
var delay: float = 0.0
var duration: float = 1000.0
## Proporção que adere (máscara, autoisolamento) ou participa (aglomeração). Eficácia:
## redução da transmissão (máscara, isolamento), dos contatos (medo) ou das saídas (barreira).
var coverage: float = 0.7
var efficacy: float = 0.5
## Por dia: doses, detecção ou autoisolamento de cada infeccioso, infectados que chegam
## (viajantes), trocas de baia por animal (trânsito). Na aglomeração, quantas vezes os
## contatos normais.
var rate: float = 0.2
## Doses disponíveis.
var stock: int = 500
## Dias até desistir da máscara, em média (0 = ninguém desiste).
var fatigue: float = 0.0
## Medo: prevalência percebida que produz metade da redução máxima, e atraso da percepção.
var threshold: float = 0.02
var lag: float = 0.0
## Tipo de lugar fechado ou da aglomeração.
var place: WorldMap.Kind = WorldMap.Kind.SCHOOL


func _init(k: Kind = Kind.MASK) -> void:
	kind = k
	if k == Kind.VACCINATION:
		rate = 20.0
	elif k == Kind.ISOLATION:
		efficacy = 0.9
	elif k == Kind.SELF_ISOLATION:
		coverage = 0.5
		rate = 0.5
		efficacy = 0.8
	elif k == Kind.FEAR:
		start = 0.0
		efficacy = 0.8
	elif k == Kind.BARRIER:
		efficacy = 0.9
	elif k == Kind.TRAVELLERS:
		rate = 0.5
	elif k == Kind.GATHERING:
		duration = 1.0
		coverage = 0.3
		rate = 5.0
		place = WorldMap.Kind.MARKET
	elif k == Kind.TRANSIT:
		start = 0.0
		rate = 0.05


static func from_dict(d: Dictionary) -> Intervention:
	var a := Intervention.new(maxi(0, KIND_IDS.find(str(d.get("kind", "")))) as Kind)
	for field: String in FIELDS:
		if d.has(field):
			a.set(field, float(d[field]) if field != "stock" else int(d[field]))
	a.species = int(d.get("species", -1))
	a.place = maxi(0, WorldMap.KIND_IDS.find(str(d.get("place", "school")))) as WorldMap.Kind
	return a


func copy() -> Intervention:
	var a := Intervention.new(kind)
	for field: String in FIELDS + ["species", "place"]:
		a.set(field, get(field))
	return a


func begin() -> float:
	return start + delay


## A vacinação também termina quando o estoque acaba.
func end() -> float:
	var out := begin() + duration
	if kind == Kind.VACCINATION:
		out = minf(out, begin() + stock / rate if rate > 0.0 else begin())
	return out


func active(t: float) -> bool:
	return t >= begin() - 1e-9 and t < end() - 1e-9


func targets(g: int) -> bool:
	return species < 0 or species == g


## Fator dos contatos com medo: 1 − m·P/(P + h), com P a prevalência percebida
## (forma de Capasso & Serio, 1978).
func fear_factor(prevalence: float) -> float:
	return 1.0 - efficacy * prevalence / (prevalence + threshold) if prevalence > 0.0 else 1.0
