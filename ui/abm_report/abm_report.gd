class_name AbmReport
extends RichTextLabel
## Quadro "Por que diferem?": compara o ABM com a EDO e lista as causas prováveis
## das diferenças para a configuração atual (ver docs/EQUACOES.md, "ABM × EDO").


func _ready() -> void:
	bbcode_enabled = true
	fit_content = true
	scroll_active = false
	selection_enabled = false
	add_theme_font_size_override("normal_font_size", 13)
	add_theme_font_size_override("bold_font_size", 13)


## `info`: config (AbmConfig), infectious_period (dias), n, i0, result (Ensemble.result),
## ode_peak (Vector2), extinction_theory, beta, beta_implied.
func show_report(info: Dictionary) -> void:
	var config: AbmConfig = info["config"]
	var lines := PackedStringArray()
	var result: Dictionary = info["result"]
	var ode_peak: Vector2 = info["ode_peak"]
	if not result.is_empty() and ode_peak.y > 0.0:
		var curve := AbmMetrics.peak(result["inf_mean"], result["t"])
		lines.append(tr("REPORT_PEAK") % [Fmt.pct((curve.y - ode_peak.y) / ode_peak.y), result["n"]])
	var travel := config.speed * float(info["infectious_period"])
	if config.movement == AbmConfig.Movement.WELL_MIXED:
		lines.append(tr("REPORT_WELL_MIXED"))
	elif travel < config.world_w:
		lines.append(tr("REPORT_LOW_MOBILITY") % [Fmt.num(travel, 0), Fmt.num(config.world_w, 0)])
	else:
		lines.append(tr("REPORT_HIGH_MOBILITY") % Fmt.num(travel, 0))
	if not result.is_empty() and result["n"] > 1:
		var times: PackedFloat64Array = result["peak_times"]
		var mean := 0.0
		for v in times:
			mean += v
		mean /= times.size()
		var ss := 0.0
		for v in times:
			ss += (v - mean) * (v - mean)
		lines.append(tr("REPORT_STOCHASTIC") % [str(info["n"]), Fmt.num(sqrt(ss / (times.size() - 1)), 1)])
	else:
		lines.append(tr("REPORT_STOCHASTIC_SHORT") % str(info["n"]))
	if float(info["extinction_theory"]) > 0.01:
		lines.append(tr("REPORT_EXTINCTION") % [Fmt.pct(info["extinction_theory"]), str(info["i0"])])
	if not config.calibrated:
		lines.append(tr("REPORT_FREE_MODE") % [Fmt.smart(info["beta_implied"]), Fmt.smart(info["beta"])])
	lines.append(tr("REPORT_EDGES"))
	text = "\n".join(Array(lines).map(func(l: String) -> String: return "• " + l))
