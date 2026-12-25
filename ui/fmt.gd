class_name Fmt
extends RefCounted
## Formatação numérica para a interface (separador decimal do idioma, ∞ e —).


static func num(v: float, decimals: int = 2) -> String:
	if is_nan(v):
		return "—"
	if is_inf(v):
		return "∞" if v > 0.0 else "−∞"
	var s := ("%." + str(decimals) + "f") % v
	if TranslationServer.get_locale().begins_with("pt"):
		s = s.replace(".", ",")
	return s.replace("-", "−")


## Casas decimais escolhidas pela magnitude.
static func smart(v: float) -> String:
	var a := absf(v)
	if is_nan(v) or is_inf(v):
		return num(v)
	if a >= 100.0 or a == 0.0:
		return num(v, 0)
	if a >= 10.0:
		return num(v, 1)
	if a >= 1.0:
		return num(v, 2)
	if a >= 0.01:
		return num(v, 3)
	return num(v, 6)


static func pct(v: float, decimals: int = 1) -> String:
	if is_nan(v) or is_inf(v):
		return num(v)
	return num(100.0 * v, decimals) + "%"
