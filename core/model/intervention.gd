class_name Intervention
extends RefCounted
## Uma medida de controle na linha do tempo: decidida no dia `start`, vale a partir de
## start + delay, por `duration` dias. Ver docs/EQUACOES.md §10.

enum Kind { VACCINATION, MASK, ISOLATION, CLOSURE, CULLING }

const KIND_IDS := ["vaccination", "mask", "isolation", "closure", "culling"]
const FIELDS := ["start", "delay", "duration", "coverage", "efficacy", "rate", "stock"]

var kind: Kind
## Espécie alvo (−1 = todas).
var species: int = -1
var start: float = 20.0
var delay: float = 0.0
var duration: float = 1000.0
## Máscara: proporção que adere. Eficácia: redução da transmissão (máscara, isolamento).
var coverage: float = 0.7
var efficacy: float = 0.5
## Doses por dia (vacinação) ou taxa de detecção de cada infeccioso, por dia.
var rate: float = 0.2
## Doses disponíveis.
var stock: int = 500
## Tipo de lugar fechado.
var place: WorldMap.Kind = WorldMap.Kind.SCHOOL


func _init(k: Kind = Kind.MASK) -> void:
	kind = k
	if k == Kind.VACCINATION:
		rate = 20.0
	elif k == Kind.ISOLATION:
		efficacy = 0.9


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
