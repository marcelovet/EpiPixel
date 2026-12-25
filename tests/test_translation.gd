extends TestCase
## Português e inglês: mesmas chaves, mesmos marcadores, e letras que existem nas fontes.

const EQUATION_FILES := ["res://ui/equations", "res://ui/charts", "res://ui/compartment_diagram", "res://ui/world",
	"res://ui/game", "res://ui/time_controls", "res://ui/actions_panel", "res://ui/parameter_panel", "res://ui/abm_panel",
	"res://ui/indicators", "res://ui/abm_report", "res://ui/waifw", "res://scenes"]


static func texts(locale: String) -> Dictionary:
	var out := {}
	var f := FileAccess.open("res://i18n/%s.csv" % locale, FileAccess.READ)
	f.get_csv_line()
	while not f.eof_reached():
		var row := f.get_csv_line()
		if row.size() > 1:
			out[row[0]] = row[1]
	return out


func test_same_keys_and_placeholders() -> void:
	var pt := texts("pt_BR")
	var en := texts("en")
	assert_eq(en.keys(), pt.keys(), "chaves")
	var re := RegEx.create_from_string("%[a-z%]")
	for key: String in pt:
		var found := [pt[key], en.get(key, "")].map(func(s: String) -> Array:
			return re.search_all(s).map(func(m: RegExMatch) -> String: return m.get_string()))
		assert_eq(found[1], found[0], key)
		assert_true(en.get(key, "") != "", "sem tradução: " + key)


## Acentos e palavras comuns do português denunciam um texto esquecido.
func test_no_portuguese_left_in_english() -> void:
	var re := RegEx.create_from_string("[áàâãéêíóôõúç]|\\b(não|uma|dos|das|para|com)\\b")
	var en := texts("en")
	for key: String in en:
		assert_true(re.search(en[key].to_lower().replace("lévy", "")) == null, key)


func test_every_symbol_exists_in_the_fonts() -> void:
	var font := GameUi.font()
	var used := {}
	for locale: String in Settings.LOCALES:
		for text: String in texts(locale).values():
			for c in text:
				used[c] = locale
	for dir: String in EQUATION_FILES:
		for f in DirAccess.get_files_at(dir):
			if f.ends_with(".gd"):
				for line in FileAccess.get_file_as_string(dir.path_join(f)).split("\n"):
					if not line.strip_edges().begins_with("#"):
						for c in line:
							used[c] = f
	used.erase("\n")
	used.erase("\t")
	assert_true(used.size() > 100, "símbolos: %d" % used.size())
	for c: String in used:
		assert_true(font.has_char(c.unicode_at(0)), "falta %s (U+%X), em %s" % [c, c.unicode_at(0), used[c]])


## A mensagem de um arquivo recusado e o resumo do gráfico saem no idioma escolhido.
func test_messages_follow_the_language() -> void:
	for case: Array in [["pt_BR", "não é um arquivo de experimento", "pico de 302"], ["en", "it is not an experiment file", "peak of 302"]]:
		TranslationServer.set_locale(case[0])
		assert_eq(TranslationServer.translate("FILE_ERROR_NOT_EXPERIMENT"), StringName(case[1]))
		var lab: Control = (load("res://scenes/main.tscn") as PackedScene).instantiate()
		(Engine.get_main_loop() as SceneTree).root.add_child(lab)
		await (Engine.get_main_loop() as SceneTree).process_frame
		assert_true(lab._summary.text.contains(case[2]), lab._summary.text)
		lab.free()
	TranslationServer.set_locale("pt_BR")
