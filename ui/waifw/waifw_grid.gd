class_name WaifwGrid
extends GridContainer
## Grade editável da matriz WAIFW ("who acquires infection from whom"): a célula da
## linha g e coluna h é β_gh, a taxa de transmissão da espécie h (fonte) para a
## espécie g (quem se infecta). Edita a `Population` diretamente.

signal changed

var population: Population
var _spins: Array[SpinBox] = []


func setup(pop: Population, density: bool) -> void:
	population = pop
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_spins.clear()
	var g_count := pop.count()
	columns = g_count + 1
	# Sem largura para rótulos e campos inteiros.
	var narrow := g_count > 2 or Settings.text_scale > 1.0
	add_theme_constant_override("h_separation", 4)
	var corner := Label.new()
	corner.text = tr("WAIFW_CORNER")
	corner.tooltip_text = tr("WAIFW_TIP")
	corner.mouse_filter = Control.MOUSE_FILTER_PASS
	corner.add_theme_font_size_override("font_size", _font_size())
	corner.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if narrow else TextServer.AUTOWRAP_OFF
	corner.custom_minimum_size.x = 46 if narrow else 0
	add_child(corner)
	for h in g_count:
		add_child(_name_label(tr("WAIFW_FROM") % tr(pop.species_names[h]) if not narrow else tr(pop.species_names[h])))
	for g in g_count:
		add_child(_name_label(tr(pop.species_names[g])))
		for h in g_count:
			var spin := SpinBox.new()
			var n_h := maxf(1.0, float(pop.species_params[h].get("N", 1.0)))
			spin.max_value = 2.0 / n_h if density else 2.0
			spin.step = spin.max_value / 20000.0
			spin.custom_minimum_size.x = 84 if not narrow else (56 if g_count > 2 else 84)
			if narrow:
				spin.get_line_edit().add_theme_constant_override("minimum_character_width", 2)
				spin.get_line_edit().add_theme_font_size_override("font_size", _font_size())
			spin.set_value_no_signal(pop.beta(g, h))
			spin.get_line_edit().text = str(spin.value)
			spin.tooltip_text = tr("WAIFW_CELL_TIP") % [tr(pop.species_names[h]), tr(pop.species_names[g])]
			spin.get_line_edit().accessibility_name = spin.tooltip_text
			spin.value_changed.connect(func(v: float) -> void:
				population.set_beta(g, h, v)
				changed.emit())
			add_child(spin)
			_spins.append(spin)


## Define β_gh pela grade (como se o usuário digitasse).
func set_entry(g: int, h: int, value: float) -> void:
	_spins[g * population.count() + h].value = value


## Com mais de duas espécies, letras maiores que 13 não cabem no painel.
func _font_size() -> int:
	return Settings.font(11) if population.count() <= 2 else mini(Settings.font(11), 13)


func _name_label(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", _font_size())
	l.tooltip_text = tr("WAIFW_TIP")
	l.mouse_filter = Control.MOUSE_FILTER_PASS
	return l
