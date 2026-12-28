class_name IndicatorsPanel
extends GridContainer
## Indicadores epidemiológicos derivados (ver docs/EQUACOES.md), cada um com
## tooltip didático: o que é, equação e como interpretar.

const ROWS := ["IND_R0_NGM", "IND_R0_SPECIES", "IND_R0_ANALYTIC", "IND_RV", "IND_RT", "IND_PEAK", "IND_FINAL_OBS", "IND_FATALITY", "IND_DEATHS",
	"IND_FINAL_THEORY", "IND_HIT", "IND_PC", "IND_ENDEMIC", "IND_EXTINCTION"]

## Linhas do ABM (visíveis só com o ABM ligado).
const ABM_ROWS := ["IND_ABM_CBAR", "IND_ABM_BETA", "IND_ABM_R0", "IND_ABM_PEAKS", "IND_ABM_MEAN_CURVE",
	"IND_ABM_EXTINCT", "IND_ABM_DEATHS", "IND_ABM_PLACES", "IND_ABM_FACTORS", "IND_ABM_CV2",
	"IND_ACT_CASES", "IND_ACT_PEAK", "IND_EVENT_CASES", "IND_EVENT_PEAK", "IND_ACT_COSTS"]
## Linhas que só existem num mapa com lugares.
const NOISY := 0.02
const MAP_ROWS := ["IND_ABM_PLACES", "IND_ABM_FACTORS", "IND_ABM_CV2"]

var _values: Dictionary = {}
var _abm_controls: Array[Control] = []


func _ready() -> void:
	columns = 2
	add_theme_constant_override("h_separation", 12)
	for key in ROWS:
		_add_row(key)
	var header := Label.new()
	header.text = tr("IND_ABM_HEADER")
	header.add_theme_color_override("font_color", Color(0.39, 0.61, 1.0))
	add_child(header)
	add_child(Control.new())
	_abm_controls.append(header)
	_abm_controls.append(get_child(get_child_count() - 1))
	for key in ABM_ROWS:
		var pair := _add_row(key)
		_abm_controls.append_array(pair)


func _add_row(key: String) -> Array[Control]:
	var title := Label.new()
	title.text = tr(key)
	if Settings.text_scale > 1.0:
		title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.tooltip_text = tr(key + "_TIP")
	title.mouse_filter = Control.MOUSE_FILTER_PASS
	title.add_theme_font_size_override("font_size", Settings.font(13))
	var value := Label.new()
	value.tooltip_text = title.tooltip_text
	value.mouse_filter = Control.MOUSE_FILTER_PASS
	value.add_theme_font_size_override("font_size", Settings.font(13))
	value.add_theme_color_override("font_color", Color(0.98, 0.84, 0.45))
	value.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	value.custom_minimum_size.x = 170
	add_child(title)
	add_child(value)
	_values[key] = value
	return [title, value]


## `species_names`: nomes (chaves) das espécies; vazio com uma espécie.
func show_summary(s: Dictionary, rt_now: float, n: float, def: ModelDefinition,
		species_names: PackedStringArray = PackedStringArray()) -> void:
	var multi := species_names.size() > 1
	_set_value("IND_R0_NGM", Fmt.num(s["r0_ngm"], 3))
	var r0_species: PackedFloat64Array = s["r0_species"]
	var parts_r0 := PackedStringArray()
	for g in species_names.size():
		parts_r0.append("%s %s" % [tr(species_names[g]), Fmt.num(r0_species[g], 2)])
	_set_row_visible("IND_R0_SPECIES", multi)
	_set_value("IND_R0_SPECIES", ", ".join(parts_r0))
	var na_multi := tr("IND_NA_SPECIES")
	if multi:
		_set_value("IND_R0_ANALYTIC", na_multi)
	else:
		_set_value("IND_R0_ANALYTIC", Fmt.num(s["r0_analytic"], 3) if not is_nan(s["r0_analytic"]) else tr("IND_NA_ERLANG"))
	_set_value("IND_RV", Fmt.num(s["rv"], 3))
	_set_value("IND_RT", Fmt.num(rt_now, 3))
	_set_value("IND_PEAK", tr("IND_PEAK_VALUE") % [Fmt.smart(s["peak_value"]), Fmt.pct(s["peak_value"] / n),
		Fmt.num(s["peak_t"], 1)])
	_set_value("IND_FINAL_OBS", Fmt.pct(s["final_size_obs"]))
	_show_deaths(s, n, species_names)
	_set_value("IND_FINAL_THEORY", Fmt.pct(s["final_size_theory"]) if not is_nan(s["final_size_theory"])
		else (na_multi if multi else tr("IND_NA")))
	_set_value("IND_HIT", Fmt.pct(s["hit"]) if not multi else na_multi)
	var pc: float = s["critical_coverage"]
	if multi:
		_set_value("IND_PC", na_multi)
	else:
		_set_value("IND_PC", Fmt.pct(pc) if pc <= 1.0 else tr("IND_PC_UNREACHABLE") % Fmt.pct(pc))
	var endemic: Dictionary = s["endemic"]
	if endemic.is_empty():
		_set_value("IND_ENDEMIC", tr("IND_NOT_CONVERGED") if s["endemic_source"] == "failed" else tr("IND_NA"))
	else:
		var parts := PackedStringArray()
		for c in def.compartments:
			if endemic.has(c.id):
				parts.append("%s* = %s" % [c.id, Fmt.smart(endemic[c.id])])
		var source := tr("IND_ANALYTIC") if s["endemic_source"] == "analytic" else tr("IND_NUMERIC")
		_set_value("IND_ENDEMIC", "%s (%s)" % [", ".join(parts), source])
	_set_value("IND_EXTINCTION", na_multi if multi else (tr("IND_NA_ERLANG") if is_nan(s["extinction_prob"])
		else Fmt.pct(s["extinction_prob"])))


## Letalidade (dos infectados) e mortalidade (da população); só em modelos com morte pela doença.
func _show_deaths(s: Dictionary, n: float, species_names: PackedStringArray) -> void:
	var fatality: PackedFloat64Array = s["fatality"]
	var deaths: PackedFloat64Array = s["deaths"]
	_set_row_visible("IND_FATALITY", not fatality.is_empty())
	_set_row_visible("IND_DEATHS", not fatality.is_empty())
	var rates := PackedStringArray()
	var counts := PackedStringArray()
	var total := 0.0
	for g in fatality.size():
		var who := tr(species_names[g]) + " " if species_names.size() > 1 else ""
		rates.append(who + Fmt.pct(fatality[g]))
		counts.append(who + Fmt.smart(deaths[g]))
		total += deaths[g]
	_set_value("IND_FATALITY", ", ".join(rates))
	_set_value("IND_DEATHS", tr("IND_DEATHS_VALUE") % [", ".join(counts), Fmt.pct(total / n)])


func _set_value(key: String, text: String) -> void:
	(_values[key] as Label).text = text


func value_text(key: String) -> String:
	return (_values[key] as Label).text


func _set_row_visible(key: String, on: bool) -> void:
	var value := _values[key] as Label
	value.visible = on
	get_child(value.get_index() - 1).visible = on


func set_abm_visible(on: bool) -> void:
	for c in _abm_controls:
		c.visible = on


## Efeito das medidas e dos eventos: `s` = resumo da EDO (averted só com medidas, NAN = a
## EDO não representa; event_cases só com eventos); `pairs` = Ensemble.result["baseline"].
func show_actions(s: Dictionary, pairs: Dictionary) -> void:
	var measures := s.has("averted")
	var events := s.has("event_cases")
	for key in ["IND_ACT_CASES", "IND_ACT_PEAK"]:
		_set_row_visible(key, measures)
	for key in ["IND_EVENT_CASES", "IND_EVENT_PEAK"]:
		_set_row_visible(key, events)
	_set_row_visible("IND_ACT_COSTS", measures or events)
	if measures:
		var spread: bool = not is_nan(s["averted"]) and s["free_cases"] > 1e-6
		_set_effect("IND_ACT_CASES", is_nan(s["averted"]), Fmt.pct(s["averted"] / s["free_cases"]) if spread else "—",
			_ratio_text(pairs, "averted", "cases"))
		_set_effect("IND_ACT_PEAK", is_nan(s["averted"]), Fmt.pct(1.0 - s["peak_value"] / s["free_peak"]) if spread else "—",
			_ratio_text(pairs, "peak_reduction", "peaks"))
	if events:
		_set_effect("IND_EVENT_CASES", false, _signed(s["event_cases"]), _extra_text(pairs, "event_cases"))
		_set_effect("IND_EVENT_PEAK", false, _signed(s["event_peak"]), _extra_text(pairs, "event_peak"))
	var parts := PackedStringArray()
	if pairs.has("costs"):
		var c: PackedFloat64Array = pairs["costs"]
		for k in c.size():
			if c[k] > 0.0:
				parts.append(tr(["COST_DOSES", "COST_ISOLATED", "COST_HOME", "COST_CULLED", "COST_IMPORTED"][k]) % Fmt.smart(c[k]))
	_set_value("IND_ACT_COSTS", ", ".join(parts) if not parts.is_empty() else "—")


func _set_effect(key: String, no_ode: bool, ode: String, abm: String) -> void:
	_set_value(key, tr("IND_ACT_NO_ODE") % abm if no_ode else tr("IND_ACT_VALUE") % [ode, abm])


## Sem casos na epidemia sem as medidas, não há do que tirar uma porcentagem.
func _ratio_text(pairs: Dictionary, part: String, whole: String) -> String:
	if not pairs.has(part) or not _mean_ci(pairs["cases"]).x > 0.0:
		return "—"
	var r := _ratio_ci(pairs[part], pairs[whole])
	return tr("IND_ACT_CI") % [Fmt.pct(r.x), Fmt.pct(r.y), Fmt.pct(r.z)]


func _extra_text(pairs: Dictionary, key: String) -> String:
	if not pairs.has(key):
		return "—"
	var ci := _mean_ci(pairs[key])
	return tr("IND_ACT_CI") % [_signed(ci.x), _signed(ci.y), _signed(ci.z)]


static func _signed(v: float) -> String:
	if absf(v) < 0.05:
		return "0"
	return ("+" if v > 0.0 else "") + Fmt.smart(v)


## Linhas dos lugares. `places`: infecções por tipo (vazio = campo aberto); `factors`:
## β_eq/β por par; `cv2`: por espécie; `names`: nomes das espécies (vazio com uma).
func show_places(places: PackedFloat64Array, factors: PackedFloat64Array, cv2: PackedFloat64Array,
		names: PackedStringArray, abm_on: bool, errors: PackedFloat64Array = PackedFloat64Array()) -> void:
	for key in MAP_ROWS:
		_set_row_visible(key, abm_on and not places.is_empty())
	if places.is_empty():
		return
	var total := 0.0
	for v in places:
		total += v
	var parts := PackedStringArray()
	for k in places.size():
		if places[k] > 0.0:
			parts.append("%s %s" % [tr(WorldMap.KIND_NAMES[k]) if k < WorldMap.KIND_NAMES.size() else tr("ZONE_OUTSIDE"),
				Fmt.pct(places[k] / total)])
	_set_value("IND_ABM_PLACES", ", ".join(parts) if not parts.is_empty() else "—")
	var g_count := maxi(1, names.size())
	parts.clear()
	for g in g_count:
		for h in g_count:
			if g * g_count + h < factors.size():
				var pair := "" if g_count == 1 else "%s → %s: " % [tr(names[h]), tr(names[g])]
				var k := g * g_count + h
				# Medida incerta de um par raro: só importa se o fator não for 1 por definição.
				var noise := " ± %s" % Fmt.pct(errors[k]) if factors[k] != 1.0 and k < errors.size() and errors[k] > NOISY else ""
				parts.append("%s× %s%s" % [pair, Fmt.num(factors[k], 2 if factors[k] >= 0.1 else 3), noise])
	_set_value("IND_ABM_FACTORS", ", ".join(parts))
	parts.clear()
	for g in cv2.size():
		parts.append(("" if g_count == 1 else tr(names[g]) + " ") + Fmt.num(cv2[g], 2))
	_set_value("IND_ABM_CV2", ", ".join(parts))


## Indicadores do ABM. `info`: cbar, beta_c, beta_implied, r0_run, result (do Ensemble,
## pode estar vazio), progress, replicas, ode_peak (Vector2 tempo/valor), extinction_theory,
## lethal (há morte pela doença), r0_expected (casos secundários esperados sem espaço; NAN = não se aplica).
func show_abm(info: Dictionary) -> void:
	_set_value("IND_ABM_CBAR", Fmt.num(info["cbar"], 2))
	_set_value("IND_ABM_BETA", tr("IND_ABM_BETA_VALUE") % [Fmt.smart(info["beta_c"]), Fmt.smart(info["beta_implied"])])
	var result: Dictionary = info["result"]
	_set_row_visible("IND_ABM_DEATHS", info["lethal"])
	var ode_peak: Vector2 = info["ode_peak"]
	var expected := "" if is_nan(info["r0_expected"]) else "; " + tr("IND_ABM_R0_EXPECTED") % Fmt.num(info["r0_expected"], 2)
	if result.is_empty():
		var pending := tr("IND_ABM_PENDING") % int(round(100.0 * info["progress"])) if info["replicas"] > 0 \
			else tr("IND_ABM_NO_REPLICAS")
		_set_value("IND_ABM_R0", tr("IND_ABM_R0_RUN") % _num_or_dash(info["r0_run"]) + expected)
		for key in ["IND_ABM_PEAKS", "IND_ABM_MEAN_CURVE", "IND_ABM_EXTINCT", "IND_ABM_DEATHS"]:
			_set_value(key, pending)
		return
	var n: int = result["n"]
	var r0 := _mean_ci(result["r0_emergent"])
	_set_value("IND_ABM_R0", tr("IND_ABM_R0_VALUE") % [_num_or_dash(r0.x), _num_or_dash(r0.y), _num_or_dash(r0.z), n]
		+ expected)
	var deaths := _mean_ci(result["deaths"])
	_set_value("IND_ABM_DEATHS", tr("IND_ACT_CI") % [Fmt.smart(deaths.x), _num_or_dash(deaths.y), _num_or_dash(deaths.z)])
	var peaks := _mean_ci(result["peaks"])
	var times := _mean_ci(result["peak_times"])
	_set_value("IND_ABM_PEAKS", tr("IND_ABM_PEAK_VALUE") % [Fmt.smart(peaks.x), Fmt.num(times.x, 1),
		_rel(peaks.x, ode_peak.y)])
	var curve := AbmMetrics.peak(result["inf_mean"], result["t"])
	_set_value("IND_ABM_MEAN_CURVE", tr("IND_ABM_PEAK_VALUE") % [Fmt.smart(curve.y), Fmt.num(curve.x, 1),
		_rel(curve.y, ode_peak.y)])
	var theory: float = info["extinction_theory"]
	_set_value("IND_ABM_EXTINCT", tr("IND_ABM_EXTINCT_VALUE") % [Fmt.pct(float(result["early_extinct"]) / n),
		result["early_extinct"], n, Fmt.pct(theory) if not is_nan(theory) else "—"])


## Razão das médias a/b de réplicas pareadas e IC 95% pelo método delta, que conta a
## covariância entre as duas: Vector3(razão, inf, sup). Sem casos em b: zero.
static func _ratio_ci(a: PackedFloat64Array, b: PackedFloat64Array) -> Vector3:
	var mean_b := _mean_ci(b).x
	if not mean_b > 0.0:
		return Vector3.ZERO
	var ratio := _mean_ci(a).x / mean_b
	var residuals := PackedFloat64Array()
	for i in a.size():
		residuals.append((a[i] - ratio * b[i]) / mean_b)
	var ci := _mean_ci(residuals)
	return Vector3(ratio, ratio + ci.y - ci.x, ratio + ci.z - ci.x)


## Média e IC 95% da média (±t·dp/√n, com t de Student), ignorando NAN: Vector3(média, inf, sup).
static func _mean_ci(values: PackedFloat64Array) -> Vector3:
	var stats := _mean_se(values)
	var half := _t975(int(stats.z) - 1) * stats.y if stats.z > 1.0 else NAN
	return Vector3(stats.x, stats.x - half, stats.x + half)


## Quantil 97,5% da t de Student: tabela até 9 graus de liberdade; acima, a expansão de
## Cornish-Fisher (erro < 0,0005).
static func _t975(df: int) -> float:
	const SMALL := [12.706205, 4.302653, 3.182446, 2.776445, 2.570582, 2.446912, 2.364624, 2.306004, 2.262157]
	if df <= SMALL.size():
		return SMALL[df - 1]
	const Z := 1.959964
	return Z + (Z ** 3 + Z) / (4.0 * df) + (5.0 * Z ** 5 + 16.0 * Z ** 3 + 3.0 * Z) / (96.0 * df * df) \
		+ (3.0 * Z ** 7 + 19.0 * Z ** 5 + 17.0 * Z ** 3 - 15.0 * Z) / (384.0 * df ** 3)


## Média, erro-padrão da média (NAN com menos de 2 valores) e quantos valores não são NAN.
static func _mean_se(values: PackedFloat64Array) -> Vector3:
	var clean := PackedFloat64Array()
	for v in values:
		if not is_nan(v):
			clean.append(v)
	if clean.is_empty():
		return Vector3(NAN, NAN, 0.0)
	var mean := 0.0
	for v in clean:
		mean += v
	mean /= clean.size()
	if clean.size() < 2:
		return Vector3(mean, NAN, clean.size())
	var ss := 0.0
	for v in clean:
		ss += (v - mean) * (v - mean)
	return Vector3(mean, sqrt(ss / (clean.size() - 1) / clean.size()), clean.size())


static func _num_or_dash(v: float) -> String:
	return "—" if is_nan(v) else Fmt.num(v, 2)


static func _rel(value: float, reference: float) -> String:
	if not reference > 0.0:
		return "—"
	var r := (value - reference) / reference
	return ("+" if r >= 0.0 else "") + Fmt.pct(r)
