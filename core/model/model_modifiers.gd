class_name ModelModifiers
extends RefCounted
## O que as medidas ativas acrescentam a um `CompiledModel`, por espécie. Os β já vêm
## escalados (máscara e fechamento de lugares).

## Divide cada compartimento infeccioso em "circulando" e "isolado". Vale em todos os
## trechos da linha do tempo, para que o estado tenha sempre a mesma forma.
var split: bool = false
## Pressão dividida pelo N inicial, não pelo atual: com menos animais, há menos contatos.
var fixed_population: bool = false
## Doses por dia; taxa de detecção e eficácia do isolamento; detecção seguida de abate.
var doses := PackedFloat64Array()
var detection := PackedFloat64Array()
var isolation_efficacy := PackedFloat64Array()
var culling := PackedFloat64Array()
## Animais abatidos por caso detectado, incluindo ele (tamanho médio da baia ou grupo).
var group_size: float = 1.0


func _init(species: int) -> void:
	for arr in [doses, detection, isolation_efficacy, culling]:
		arr.resize(species)
