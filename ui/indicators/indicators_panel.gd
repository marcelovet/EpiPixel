class_name IndicatorsPanel
extends GridContainer
## Indicadores epidemiológicos derivados (ver docs/EQUACOES.md), cada um com
## tooltip didático: o que é, equação e como interpretar.

const ROWS := ["IND_R0_NGM", "IND_R0_ANALYTIC", "IND_RV", "IND_RT", "IND_PEAK", "IND_FINAL_OBS",
	"IND_FINAL_THEORY", "IND_HIT", "IND_PC", "IND_ENDEMIC", "IND_EXTINCTION"]

var _values: Dictionary = {}


func _ready() -> void:
	columns = 2
	add_theme_constant_override("h_separation", 12)
	for key in ROWS:
		var title := Label.new()
		title.text = tr(key)
		title.tooltip_text = tr(key + "_TIP")
		title.mouse_filter = Control.MOUSE_FILTER_PASS
		title.add_theme_font_size_override("font_size", 13)
		var value := Label.new()
		value.tooltip_text = title.tooltip_text
		value.mouse_filter = Control.MOUSE_FILTER_PASS
		value.add_theme_font_size_override("font_size", 13)
		value.add_theme_color_override("font_color", Color(0.98, 0.84, 0.45))
		value.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		value.custom_minimum_size.x = 190
		add_child(title)
		add_child(value)
		_values[key] = value


func show_summary(s: Dictionary, rt_now: float, n: float, def: ModelDefinition) -> void:
	_set_value("IND_R0_NGM", Fmt.num(s["r0_ngm"], 3))
	_set_value("IND_R0_ANALYTIC", Fmt.num(s["r0_analytic"], 3) if not is_nan(s["r0_analytic"]) else tr("IND_NA_ERLANG"))
	_set_value("IND_RV", Fmt.num(s["rv"], 3))
	_set_value("IND_RT", Fmt.num(rt_now, 3))
	_set_value("IND_PEAK", tr("IND_PEAK_VALUE") % [Fmt.smart(s["peak_value"]), Fmt.pct(s["peak_value"] / n),
		Fmt.num(s["peak_t"], 1)])
	_set_value("IND_FINAL_OBS", Fmt.pct(s["final_size_obs"]))
	_set_value("IND_FINAL_THEORY", Fmt.pct(s["final_size_theory"]) if not is_nan(s["final_size_theory"]) else tr("IND_NA"))
	_set_value("IND_HIT", Fmt.pct(s["hit"]))
	var pc: float = s["critical_coverage"]
	_set_value("IND_PC", Fmt.pct(pc) if pc <= 1.0 else tr("IND_PC_UNREACHABLE") % Fmt.pct(pc))
	var endemic: Dictionary = s["endemic"]
	if endemic.is_empty():
		_set_value("IND_ENDEMIC", tr("IND_NA"))
	else:
		var parts := PackedStringArray()
		for c in def.compartments:
			if endemic.has(c.id):
				parts.append("%s* = %s" % [c.id, Fmt.smart(endemic[c.id])])
		var source := tr("IND_ANALYTIC") if s["endemic_source"] == "analytic" else tr("IND_NUMERIC")
		_set_value("IND_ENDEMIC", "%s (%s)" % [", ".join(parts), source])
	_set_value("IND_EXTINCTION", Fmt.pct(s["extinction_prob"]))


func _set_value(key: String, text: String) -> void:
	(_values[key] as Label).text = text
