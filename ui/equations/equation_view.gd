class_name EquationView
extends RichTextLabel
## Mostra o sistema de EDOs gerado da definição, a força de infecção e notas
## (distribuição Erlang, modo de transmissão).


func _ready() -> void:
	bbcode_enabled = true
	fit_content = true
	scroll_active = false
	selection_enabled = true
	tooltip_text = tr("EQUATIONS_TIP")


func show_model(def: ModelDefinition, params: Dictionary, density: bool, model: CompiledModel) -> void:
	var lines := PackedStringArray()
	for eq in EquationText.equations(def, params, density):
		lines.append("[color=#fbd76b]%s[/color]" % eq)
	var lambda := EquationText.infection_term(def)
	lines.append("")
	if model.species > 1:
		lines.append(tr("EQ_SPECIES") % model.species)
		lines.append(tr("EQ_FOI_SPECIES") % [("Σ_h β_gh·%s_h" % lambda) if density else ("Σ_h β_gh·%s_h/N_h" % lambda)])
	else:
		lines.append(tr("EQ_FOI") % [("β·%s" % lambda) if density else ("β·%s/N" % lambda)])
	var ids := PackedStringArray()
	for c in def.compartments:
		if c.alive:
			ids.append(c.id)
	lines.append(tr("EQ_POPULATION") % " + ".join(ids))
	for t in def.transitions:
		if not t.is_erlang():
			continue
		var ci := def.compartment_index(t.from_id)
		var k := model.stage_count[ci]
		if k > 1:
			lines.append(tr("EQ_ERLANG") % [t.from_id, k, k, t.from_id, t.from_id, k, EquationText.rate_symbol(def, t)])
	text = "\n".join(lines)
