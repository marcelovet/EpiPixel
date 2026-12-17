class_name Expr
extends RefCounted
## Avaliação de expressões aritméticas dos modelos (taxas compostas, condições
## iniciais, fórmulas analíticas) usando a classe `Expression` do Godot.
## Atenção: literais inteiros dividem como inteiros (1/180 = 0); use 1.0/180.0.


## Devolve "" se `text` é válida com as variáveis `names`; senão, a mensagem de erro.
static func validate(text: String, names: PackedStringArray) -> String:
	var e := Expression.new()
	if e.parse(text, names) != OK:
		return "expressão inválida '%s': %s" % [text, e.get_error_text()]
	var values := []
	values.resize(names.size())
	values.fill(1.0)
	var r: Variant = e.execute(values, null, false)
	if e.has_execute_failed():
		return "expressão inválida '%s': %s" % [text, e.get_error_text()]
	if typeof(r) != TYPE_FLOAT and typeof(r) != TYPE_INT:
		return "expressão '%s' não é numérica" % text
	return ""


## Avalia `text` com as variáveis de `vars`. Devolve NAN em caso de erro.
static func evaluate(text: String, vars: Dictionary) -> float:
	var names := PackedStringArray(vars.keys())
	var e := Expression.new()
	if e.parse(text, names) != OK:
		return NAN
	var r: Variant = e.execute(vars.values(), null, false)
	if e.has_execute_failed():
		return NAN
	return float(r)
