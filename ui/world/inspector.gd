class_name Inspector
extends VBoxContainer
## Ficha do indivíduo clicado no mapa: espécie, estado, como se infectou, quem infectou e o
## tamanho da cadeia que saiu dele.

signal closed

const MAX_INFECTIONS := 3

## Id do indivíduo mostrado; −1 = nenhum.
var agent: int = -1
var text: String:
	get:
		return _text.text
var _text: Label


func _ready() -> void:
	visible = false
	var row := HBoxContainer.new()
	add_child(row)
	var title := Label.new()
	title.text = tr("PANEL_INSPECTOR")
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", Settings.font(15))
	title.add_theme_color_override("font_color", Color(0.39, 0.61, 1.0))
	row.add_child(title)
	var close := Button.new()
	close.text = "×"
	close.tooltip_text = tr("INSPECTOR_CLOSE")
	close.accessibility_name = close.tooltip_text
	close.pressed.connect(func() -> void: closed.emit())
	row.add_child(close)
	_text = Label.new()
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.custom_minimum_size.x = 200
	_text.add_theme_font_size_override("font_size", Settings.font(13))
	add_child(_text)


func clear() -> void:
	agent = -1
	visible = false


## Mostra o indivíduo `id` e devolve a história dele. `species_names`: chaves de tradução.
func show_agent(sim: AbmSim, id: int, def: ModelDefinition, species_names: PackedStringArray) -> CaseHistory:
	agent = id
	visible = true
	var h := CaseHistory.of(sim, id)
	var lines := PackedStringArray()
	var i := CaseHistory.agent_of(sim, id)
	var who := tr("INSPECTOR_WHO") % id
	if i >= 0 and sim.species[i] < species_names.size():
		who += " · " + tr(species_names[sim.species[i]])
	lines.append(who)
	if i < 0:
		lines.append(tr("INSPECTOR_REPLACED"))
	elif sim.comp[i] >= sim.rules.slots:
		lines.append(tr("INSPECTOR_REMOVED"))
	else:
		lines.append(tr("INSPECTOR_STATE") % tr(def.compartments[sim.comp[i] % sim.rules.compartments].name_key))
	if h.index_case:
		lines.append(tr("INSPECTOR_INDEX"))
	elif h.infections.is_empty():
		lines.append(tr("INSPECTOR_NEVER"))
	for infection in h.infections.slice(-MAX_INFECTIONS):
		var place := ""
		if sim.config.map != null:
			var z := sim.config.map.zone_at(infection.place.x, infection.place.y)
			place = " (%s)" % tr(WorldMap.KIND_NAMES[sim.config.map.kind[z]] if z >= 0 else "ZONE_OUTSIDE")
		if infection.infector < 0:
			lines.append(tr("INSPECTOR_IMPORTED") % Fmt.num(infection.time, 1))
		else:
			lines.append(tr("INSPECTOR_INFECTED") % [Fmt.num(infection.time, 1), place, infection.infector])
	if h.infections.size() > MAX_INFECTIONS:
		lines.append(tr("INSPECTOR_MORE") % h.infections.size())
	if h.index_case or not h.infections.is_empty():
		lines.append(tr("INSPECTOR_SECONDARY") % [h.infected.size(), h.chain_cases])
		if h.chain_cases > h.descendants.size():
			lines.append(tr("INSPECTOR_REPEATED"))
		lines.append(tr("INSPECTOR_CHAIN"))
	_text.text = "\n".join(lines)
	return h
