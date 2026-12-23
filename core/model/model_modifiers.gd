class_name ModelModifiers
extends RefCounted
## O que as medidas ativas acrescentam a um `CompiledModel`, por espécie. Os β já vêm
## escalados (fechamento de lugares).

## Divide cada compartimento infeccioso em "circulando" e "isolado". Vale em todos os
## trechos da linha do tempo, para que o estado tenha sempre a mesma forma.
var split: bool = false
## Doses por dia; taxa de detecção e eficácia do isolamento.
var doses := PackedFloat64Array()
var detection := PackedFloat64Array()
var isolation_efficacy := PackedFloat64Array()
## Camadas de cada espécie, por uso de máscara: fração dos indivíduos e fator f que multiplica
## a infecciosidade e a suscetibilidade. Quem usa se infecta menos E transmite menos: um só
## fator médio subestima R (EQUACOES.md §10.1). As frações são as mesmas em todos os trechos.
var layer_share: Array[PackedFloat64Array] = []
var layer_factor: Array[PackedFloat64Array] = []


func _init(species: int) -> void:
	for arr in [doses, detection, isolation_efficacy]:
		arr.resize(species)
	for g in species:
		layer_share.append(PackedFloat64Array([1.0]))
		layer_factor.append(PackedFloat64Array([1.0]))


## Acrescenta uma máscara com adesão ao acaso `coverage` e fator `factor` para quem adere.
func add_mask(g: int, coverage: float, factor: float) -> void:
	var share := PackedFloat64Array()
	var factors := PackedFloat64Array()
	for part: Array in [[1.0 - coverage, 1.0], [coverage, factor]]:
		if part[0] <= 0.0:
			continue
		for l in layer_share[g].size():
			share.append(layer_share[g][l] * part[0])
			factors.append(layer_factor[g][l] * part[1])
	layer_share[g] = share
	layer_factor[g] = factors
