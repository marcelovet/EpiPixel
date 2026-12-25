extends TestCase
## Preferências: gravação, idioma inicial, números e cores para daltônicos.

## Matrizes de Machado, Oliveira & Fernandes (2009), severidade 1,0 (Tabela 1 da página dos autores).
const CVD := {
	"protanopia": [Vector3(0.152286, 1.052583, -0.204868), Vector3(0.114503, 0.786281, 0.099216), Vector3(-0.003882, -0.048116, 1.051998)],
	"deuteranopia": [Vector3(0.367322, 0.860646, -0.227968), Vector3(0.280085, 0.672501, 0.047413), Vector3(-0.011820, 0.042940, 0.968881)],
	"tritanopia": [Vector3(1.255528, -0.076749, -0.178779), Vector3(-0.078411, 0.930809, 0.147602), Vector3(0.004733, 0.691367, 0.303900)],
}


func _restore_defaults() -> void:
	Settings.locale = "pt_BR"
	Settings.text_scale = 1.0
	Settings.colorblind = false
	Settings.less_motion = false
	Settings.save()


func test_saves_and_restores() -> void:
	Settings.locale = "en"
	Settings.text_scale = 1.25
	Settings.colorblind = true
	Settings.less_motion = true
	Settings.save()
	Settings.locale = "pt_BR"
	Settings.text_scale = 1.0
	Settings.colorblind = false
	Settings.less_motion = false
	Settings.restore()
	assert_eq([Settings.locale, Settings.text_scale, Settings.colorblind, Settings.less_motion], ["en", 1.25, true, true])
	assert_eq(TranslationServer.get_locale(), "en")
	assert_eq(Settings.font(12), 15, "tamanho de letra")
	_restore_defaults()


func test_damaged_file_gives_the_defaults() -> void:
	for text: String in ["", "{", "[]", '{"locale": "xx", "text_scale": 9, "colorblind": "sim", "less_motion": 1}']:
		var file := FileAccess.open(Settings.path, FileAccess.WRITE)
		file.store_string(text)
		file.close()
		Settings.colorblind = true
		Settings.restore()
		assert_true(Settings.LOCALES.has(Settings.locale), text)
		assert_eq([Settings.text_scale, Settings.colorblind, Settings.less_motion], [1.0, false, false], text)
	_restore_defaults()


func test_first_language_comes_from_the_system() -> void:
	assert_eq(Settings.default_locale("pt"), "pt_BR")
	assert_eq(Settings.default_locale("en"), "en")
	assert_eq(Settings.default_locale("fr"), "en")


func test_numbers_follow_the_language() -> void:
	assert_eq(Fmt.num(-0.5, 2), "−0,50")
	TranslationServer.set_locale("en")
	assert_eq(Fmt.num(-0.5, 2), "−0.50")
	assert_eq(Fmt.pct(0.123), "12.3%")
	TranslationServer.set_locale("pt_BR")


## Todos os pares de compartimentos, e cada um contra o fundo do gráfico. As matrizes são aplicadas
## aos valores lineares e aos sRGB, porque a página dos autores não diz em qual espaço valem.
func test_colorblind_palette_is_distinct() -> void:
	var colors := Settings.COLORBLIND.duplicate()
	colors["fundo"] = Color(0.08, 0.09, 0.12)
	var ids := colors.keys()
	var worst := INF
	for i in ids.size():
		for j in range(i + 1, ids.size()):
			var a := _views(colors[ids[i]])
			var b := _views(colors[ids[j]])
			for view: String in a:
				var distance: float = (a[view] as Vector3).distance_to(b[view])
				worst = minf(worst, distance)
				assert_true(distance >= 20.0, "%s × %s, %s: ΔE %.1f" % [ids[i], ids[j], view, distance])
	print("    menor ΔE: %.1f" % worst)


func test_every_compartment_has_a_colorblind_color() -> void:
	for path in ModelLoader.list_models():
		for c in ModelLoader.load_model(path).compartments:
			assert_true(Settings.COLORBLIND.has(c.id), "%s em %s" % [c.id, path])
			var usual := c.color
			Settings.colorblind = true
			assert_eq(c.color, Settings.COLORBLIND[c.id], c.id)
			Settings.colorblind = false
			assert_eq(c.color, usual, c.id)


func _views(c: Color) -> Dictionary:
	var out := {"visão comum": _lab(c.srgb_to_linear())}
	for kind: String in CVD:
		out[kind + " (linear)"] = _lab(_apply(CVD[kind], c.srgb_to_linear()))
		out[kind + " (sRGB)"] = _lab(_apply(CVD[kind], c).srgb_to_linear())
	return out


func _apply(rows: Array, c: Color) -> Color:
	var v := Vector3(c.r, c.g, c.b)
	return Color(rows[0].dot(v), rows[1].dot(v), rows[2].dot(v)).clamp()


## CIELAB (D65) a partir de RGB linear.
func _lab(c: Color) -> Vector3:
	var f := func(t: float) -> float: return pow(t, 1.0 / 3.0) if t > 0.008856 else 7.787 * t + 16.0 / 116.0
	var x: float = f.call((0.4124564 * c.r + 0.3575761 * c.g + 0.1804375 * c.b) / 0.95047)
	var y: float = f.call(0.2126729 * c.r + 0.7151522 * c.g + 0.0721750 * c.b)
	var z: float = f.call((0.0193339 * c.r + 0.1191920 * c.g + 0.9503041 * c.b) / 1.08883)
	return Vector3(116.0 * y - 16.0, 500.0 * (x - y), 200.0 * (y - z))
