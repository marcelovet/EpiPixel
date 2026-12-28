class_name Settings
extends RefCounted
## Preferências de quem joga: idioma, tamanho do texto, cores e movimento. Ficam só neste computador.

const LOCALES := ["pt_BR", "en"]
const TEXT_SCALES := [1.0, 1.25, 1.5]
## Cores por compartimento, distintas (ΔE 1976 ≥ 20) na visão comum e nos três tipos de
## daltonismo; `tests/test_settings.gd` confere.
const COLORBLIND := {
	"S": Color("#419e8c"), "E": Color("#ffdc1a"), "I": Color("#c77b0a"), "R": Color("#2cf6ff"), "V": Color("#ceffb4"),
	"D": Color("#a54bff"),
}

## Os testes trocam o caminho para não tocar nas preferências de quem joga.
static var path: String = "user://opcoes.json"
static var locale: String = "pt_BR"
static var text_scale: float = 1.0
static var colorblind: bool = false
static var less_motion: bool = false


## Lê o arquivo e aplica o idioma. Sem arquivo, ou com um valor inválido, vale o padrão.
static func restore() -> void:
	var saved := {}
	if FileAccess.file_exists(path):
		var reader := JSON.new()
		if reader.parse(FileAccess.get_file_as_string(path)) == OK and typeof(reader.data) == TYPE_DICTIONARY:
			saved = reader.data
	var chosen: Variant = saved.get("locale")
	locale = chosen if LOCALES.has(chosen) else default_locale(OS.get_locale_language())
	var scale: Variant = saved.get("text_scale")
	text_scale = scale if TEXT_SCALES.has(scale) else 1.0
	colorblind = is_same(saved.get("colorblind"), true)
	less_motion = is_same(saved.get("less_motion"), true)
	TranslationServer.set_locale(locale)


static func save() -> void:
	TranslationServer.set_locale(locale)
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_warning("não foi possível gravar as opções em %s" % path)
		return
	file.store_string(JSON.stringify({"locale": locale, "text_scale": text_scale, "colorblind": colorblind,
		"less_motion": less_motion}))


## Idioma na primeira vez: o do sistema, se for português; senão, inglês.
static func default_locale(system_language: String) -> String:
	return "pt_BR" if system_language == "pt" else "en"


## Tamanho de letra na escala escolhida.
static func font(size: int) -> int:
	return roundi(size * text_scale)


static func compartment_color(id: String, usual: Color) -> Color:
	return COLORBLIND.get(id, usual) if colorblind else usual
