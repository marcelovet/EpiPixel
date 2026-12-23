class_name ModelModifiers
extends RefCounted
## O que as medidas ativas acrescentam a um `CompiledModel`, por espécie. Os β já vêm
## escalados (lugares fechados e barreira). A forma do estado (camadas e partes isoladas) é
## a mesma em todos os trechos da linha do tempo; só as taxas mudam.

## Isolamento por uma ação: taxa em cada camada e fração da transmissão que evita.
class Isolation:
	var rates := PackedFloat64Array()
	var efficacy: float = 0.0


## Aglomeração: os participantes (camadas com o bit; −1 = todos) têm contatos extras entre si.
class Gathering:
	var bit: int = -1
	## β extra entre participantes, em relação ao β: M/a − 1 (EQUACOES.md §10.6).
	var extra: float = 0.0


## Doses e infecções trazidas de fora, por dia.
var doses := PackedFloat64Array()
var imports := PackedFloat64Array()
## Camadas de cada espécie: combinações de quem adere a cada ação de adesão parcial. O bit k
## vale 1 para quem adere à ação k. Fração dos indivíduos no início e fator f que multiplica a
## infecciosidade e a suscetibilidade (máscara). Quem usa se infecta menos E transmite
## menos: um só fator médio subestima R (EQUACOES.md §10.1).
var layer_bits: Array[PackedInt32Array] = []
var layer_share: Array[PackedFloat64Array] = []
var layer_factor: Array[PackedFloat64Array] = []
## Desistência (cansaço): [camada de origem, camada de destino, taxa] por espécie.
var quits: Array[Array] = []
var isolations: Array[Array] = []
var gatherings: Array[Array] = []


func _init(species: int) -> void:
	for arr in [doses, imports]:
		arr.resize(species)
	for g in species:
		layer_bits.append(PackedInt32Array([0]))
		layer_share.append(PackedFloat64Array([1.0]))
		layer_factor.append(PackedFloat64Array([1.0]))
		quits.append([])
		isolations.append([])
		gatherings.append([])


## Divide cada camada entre quem adere à ação `k` (fração `coverage`) e quem não adere.
func add_choice(g: int, k: int, coverage: float) -> void:
	var bits := layer_bits[g].duplicate()
	var share := PackedFloat64Array()
	for v in layer_share[g]:
		share.append(v * (1.0 - coverage))
	for l in layer_bits[g].size():
		bits.append(layer_bits[g][l] | (1 << k))
		share.append(layer_share[g][l] * coverage)
	layer_bits[g] = bits
	layer_share[g] = share
	var ones := PackedFloat64Array()
	ones.resize(bits.size())
	ones.fill(1.0)
	layer_factor[g] = ones


## Camadas que aderem à ação de bit `k` (−1: todas).
func adherent(g: int, k: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	for l in layer_bits[g].size():
		if k < 0 or layer_bits[g][l] & (1 << k) != 0:
			out.append(l)
	return out
