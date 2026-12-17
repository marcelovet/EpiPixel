class_name ParameterDef
extends RefCounted
## Definição de um parâmetro do modelo (lido do JSON).

var id: String
var name_key: String
var symbol: String
var unit_key: String
var description_key: String
var min_value: float
var max_value: float
var default_value: float
var step: float
## Valor inteiro (N, I₀, k de Erlang).
var integer: bool
## Parâmetro de transmissão (β): reescalado ao alternar frequência ↔ densidade.
var transmission: bool
## Grupo de exibição: "epi", "intervention", "vital", "sim" ou "advanced".
var group: String


static func from_dict(d: Dictionary) -> ParameterDef:
	var p := ParameterDef.new()
	p.id = str(d.get("id", ""))
	p.name_key = str(d.get("name", ""))
	p.symbol = str(d.get("symbol", p.id))
	p.unit_key = str(d.get("unit", "UNIT_NONE"))
	p.description_key = str(d.get("description", ""))
	p.min_value = float(d.get("min", 0.0))
	p.max_value = float(d.get("max", 1.0))
	p.default_value = float(d.get("default", p.min_value))
	p.step = float(d.get("step", 0.01))
	p.integer = bool(d.get("integer", false))
	p.transmission = bool(d.get("transmission", false))
	p.group = str(d.get("group", "epi"))
	return p
