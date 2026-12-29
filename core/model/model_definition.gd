class_name ModelDefinition
extends RefCounted
## Modelo compartimental definido por dados. Criado por `ModelLoader`.
## Se `error` não estiver vazio, a definição é inválida e não deve ser usada.

var id: String = ""
var name_key: String = ""
var description_key: String = ""
var compartments: Array[CompartmentDef] = []
var parameters: Array[ParameterDef] = []
var transitions: Array[TransitionDef] = []
## {"seed": id que recebe I₀, "remainder": id que recebe o resto de N,
##  "values": {id: expressão}}
var initial: Dictionary = {}
## {"r0": expressão, "endemic": {id: expressão} ou null,
##  "final_size": bool (relação z = 1 − (S₀/N)e^(−R₀z) vale sem dinâmica vital)}
var analytic: Dictionary = {}
var error: String = ""


func compartment_index(cid: String) -> int:
	for i in compartments.size():
		if compartments[i].id == cid:
			return i
	return -1


func parameter(pid: String) -> ParameterDef:
	for p in parameters:
		if p.id == pid:
			return p
	return null


func has_parameter(pid: String) -> bool:
	return parameter(pid) != null


## Alguém morre da doença neste modelo?
func lethal() -> bool:
	return compartments.any(func(c: CompartmentDef) -> bool: return not c.alive)


func parameter_ids() -> PackedStringArray:
	var out := PackedStringArray()
	for p in parameters:
		out.append(p.id)
	return out


func param_defaults() -> Dictionary:
	var d := {}
	for p in parameters:
		d[p.id] = p.default_value
	return d
