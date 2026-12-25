class_name AbmReport
extends RichTextLabel
## Quadro "Por que diferem?": compara o ABM com a EDO e lista as causas prováveis
## das diferenças para a configuração atual (ver docs/EQUACOES.md, "ABM × EDO").


func _ready() -> void:
	bbcode_enabled = true
	fit_content = true
	scroll_active = false
	selection_enabled = false
	add_theme_font_size_override("normal_font_size", Settings.font(13))
	add_theme_font_size_override("bold_font_size", Settings.font(13))


## `info`: config (AbmConfig), species, infectious_period (dias), n, i0, result
## (Ensemble.result), ode_peak (Vector2), extinction_theory (NAN = não se aplica), beta,
## beta_implied, cv2 (por espécie; vazio sem mapa), factors (β_eq/β por par).
func show_report(info: Dictionary) -> void:
	var config: AbmConfig = info["config"]
	var lines := PackedStringArray()
	var result: Dictionary = info["result"]
	var ode_peak: Vector2 = info["ode_peak"]
	if is_nan(ode_peak.y):
		lines.append(tr("REPORT_CULLING"))
	elif not result.is_empty() and ode_peak.y > 0.0:
		var curve := AbmMetrics.peak(result["inf_mean"], result["t"])
		lines.append(tr("REPORT_PEAK") % [IndicatorsPanel._rel(curve.y, ode_peak.y), IndicatorsPanel._rel(_mean(result["peaks"]), ode_peak.y), result["n"]])
		if result.has("reference"):
			var reference: Dictionary = result["reference"]
			lines.append(tr("REPORT_REFERENCE") % [IndicatorsPanel._rel(reference["curve_peak"].y, ode_peak.y),
				IndicatorsPanel._rel(_mean(reference["peaks"]), ode_peak.y), str(info["n"]), str(info["i0"])])
	var species: int = info.get("species", 1)
	var all_mixed := true
	var levy := false
	var dispersion := 0.0
	var slowest := INF
	for g in species:
		var prof := config.profile(g)
		all_mixed = all_mixed and prof.movement == AbmConfig.Movement.WELL_MIXED
		levy = levy or prof.movement == AbmConfig.Movement.LEVY
		if prof.movement == AbmConfig.Movement.RANDOM_WALK:
			slowest = minf(slowest, prof.speed)
		if prof.dispersion_k > 0.0:
			dispersion = prof.dispersion_k if dispersion == 0.0 else minf(dispersion, prof.dispersion_k)
	var travel := slowest * float(info["infectious_period"])
	var cv2: PackedFloat64Array = info.get("cv2", PackedFloat64Array())
	if config.map != null:
		var unequal := 0.0
		for v in cv2:
			unequal = maxf(unequal, v)
		lines.append(tr("REPORT_UNEQUAL") % [Fmt.num(unequal, 2), Fmt.num(1.0 + unequal, 2)])
		lines.append(tr("REPORT_REPEATED"))
		var factors: PackedFloat64Array = info["factors"]
		if config.calibrated and config.contact_rule != AbmConfig.ContactRule.SAME_CONTACTS:
			var lowest := 1.0
			for v in factors:
				lowest = minf(lowest, v)
			if species > 1 and lowest < 1.0:
				lines.append(tr("REPORT_SEPARATION") % Fmt.num(lowest, 2))
			elif species == 1:
				lines.append(tr("REPORT_FACTOR") % Fmt.num(factors[0], 2))
	if all_mixed:
		lines.append(tr("REPORT_WELL_MIXED"))
	elif is_inf(slowest):
		pass
	elif travel < config.world_w:
		lines.append(tr("REPORT_LOW_MOBILITY") % [Fmt.num(travel, 0), Fmt.num(config.world_w, 0)])
	else:
		lines.append(tr("REPORT_HIGH_MOBILITY") % Fmt.num(travel, 0))
	if levy:
		lines.append(tr("REPORT_LEVY"))
	if dispersion > 0.0:
		lines.append(tr("REPORT_SUPERSPREADERS") % Fmt.num(dispersion, 2))
	if species > 1:
		lines.append(tr("REPORT_SPECIES"))
	# Dia do pico das réplicas com epidemia.
	var times := PackedFloat64Array()
	if not result.is_empty() and result["n"] > 1:
		times = Array(result["peak_times"]).filter(func(v: float) -> bool: return not is_nan(v))
	if times.size() > 1:
		var mean := _mean(times)
		var ss := 0.0
		for v in times:
			ss += (v - mean) * (v - mean)
		lines.append(tr("REPORT_STOCHASTIC") % [str(info["n"]), Fmt.num(sqrt(ss / (times.size() - 1)), 1)])
	else:
		lines.append(tr("REPORT_STOCHASTIC_SHORT") % str(info["n"]))
	if not is_nan(float(info["extinction_theory"])) and float(info["extinction_theory"]) > 0.01:
		lines.append(tr("REPORT_EXTINCTION") % [Fmt.pct(info["extinction_theory"]), str(info["i0"])])
	if not config.calibrated:
		lines.append(tr("REPORT_FREE_MODE") % [Fmt.smart(info["beta_implied"]), Fmt.smart(info["beta"])])
	lines.append(tr("REPORT_EDGES"))
	text = "\n".join(Array(lines).map(func(l: String) -> String: return "• " + l))


static func _mean(values: PackedFloat64Array) -> float:
	var total := 0.0
	for v in values:
		total += v
	return total / maxi(1, values.size())
