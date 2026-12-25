class_name Intervention
extends RefCounted
## Uma medida, um comportamento ou um evento na linha do tempo: decidida no dia `start`, vale a partir de
## start + delay, por `duration` dias. Ver docs/EQUACOES.md §10.

enum Kind { VACCINATION, MASK, ISOLATION, CLOSURE, CULLING, SELF_ISOLATION, FEAR, BARRIER, TRAVELLERS, GATHERING, TRANSIT }

const KIND_IDS := ["vaccination", "mask", "isolation", "closure", "culling",
	"self_isolation", "fear", "barrier", "travellers", "gathering", "transit"]
## Eventos: não são escolha de quem controla a epidemia, e ficam na comparação "sem medidas".
const EVENTS := [Kind.TRAVELLERS, Kind.GATHERING, Kind.TRANSIT]
## Comportamentos que só existem em pessoas.
const PEOPLE_ONLY := [Kind.MASK, Kind.SELF_ISOLATION, Kind.FEAR, Kind.GATHERING]
const FIELDS := ["start", "delay", "duration", "coverage", "efficacy", "rate", "stock", "fatigue", "threshold", "lag",
	"trigger", "wait"]
const INT_FIELDS := ["stock", "trigger"]

var kind: Kind
## Espécie alvo (−1 = todas).
var species: int = -1
## Por espécie: 1 = a ação pode atingi-la (vazio = todas). Preenchido por `resolve`.
var eligible := PackedByteArray()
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
## Vacinação só de quem estuda ou trabalha nesse tipo de lugar (−1 = todos). Só o ABM sabe quem é.
var site: int = -1
## Com `trigger` > 0, o ABM decide a ação `wait` dias depois do trigger-ésimo caso (contando os
## iniciais), e não no dia `start`; a EDO continua usando `start`.
var trigger: int = 0
var wait: float = 0.0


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
			a.set(field, int(d[field]) if INT_FIELDS.has(field) else float(d[field]))
	a.species = int(d.get("species", -1))
	a.place = maxi(0, WorldMap.KIND_IDS.find(str(d.get("place", "school")))) as WorldMap.Kind
	a.site = WorldMap.KIND_IDS.find(str(d.get("site", "")))
	return a


func to_dict() -> Dictionary:
	var d := {"kind": KIND_IDS[kind], "species": species, "place": WorldMap.KIND_IDS[place],
		"site": WorldMap.KIND_IDS[site] if site >= 0 else ""}
	for field: String in FIELDS:
		d[field] = get(field)
	return d


## Espécies que uma ação pode atingir: −1 (todas as possíveis) e cada uma. `cullable` e
## `people`, por espécie: 1 = pode ser abatida, 1 = pessoas.
static func possible_targets(k: Kind, count: int, cullable: PackedByteArray, people: PackedByteArray) -> Array:
	var allowed := PackedByteArray()
	if k == Kind.CULLING:
		allowed = cullable
	elif PEOPLE_ONLY.has(k):
		allowed = people
	# Uma aglomeração reúne uma só espécie.
	var out := [] if k == Kind.GATHERING and count > 1 else [-1]
	for g in count:
		if allowed.is_empty() or allowed[g] == 1:
			out.append(g)
	return out


func copy() -> Intervention:
	var a := Intervention.new(kind)
	for field: String in FIELDS + ["species", "place", "site"]:
		a.set(field, get(field))
	a.eligible = eligible.duplicate()
	return a


func is_event() -> bool:
	return EVENTS.has(kind)


static func only_events(actions: Array[Intervention]) -> Array[Intervention]:
	return actions.filter(func(a: Intervention) -> bool: return a.is_event())


## As ações como valem de fato nesta população (null = indivíduos genéricos), na EDO, na
## referência e no ABM: o abate só atinge animais de criação; máscara, medo, autoisolamento e
## aglomeração, só pessoas; e uma aglomeração que começaria durante outra não acontece.
static func resolve(actions: Array[Intervention], population: Population) -> Array[Intervention]:
	var out: Array[Intervention] = []
	var gatherings: Array[Intervention] = []
	for a in actions:
		var b := a
		if population != null and (a.kind == Kind.CULLING or PEOPLE_ONLY.has(a.kind)):
			b = a.copy()
			b.eligible = population.cullable if a.kind == Kind.CULLING else population.people
		out.append(b)
		if b.kind == Kind.GATHERING and range(population.count() if population != null else 1).any(b.targets):
			gatherings.append(b)
	var held: Array[Intervention] = []
	while not gatherings.is_empty():
		var first := gatherings[0]
		for a in gatherings:
			if a.begin() < first.begin():
				first = a
		gatherings.erase(first)
		if held.is_empty() or first.begin() >= held[-1].end() - 1e-9:
			held.append(first)
		else:
			out.erase(first)
	return out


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
	return (species < 0 or species == g) and (eligible.is_empty() or eligible[g] == 1)


## Fator dos contatos com medo: 1 − m·P/(P + h), com P a prevalência percebida
## (forma de Capasso & Serio, 1978).
func fear_factor(prevalence: float) -> float:
	return 1.0 - efficacy * prevalence / (prevalence + threshold) if prevalence > 0.0 else 1.0
