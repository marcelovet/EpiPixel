class_name ParameterPanel
extends VBoxContainer
## Painel de parâmetros gerado a partir dos `ParameterDef` do modelo:
## slider + campo numérico + unidade, agrupados, com tooltip didático.
## Na parametrização alternativa, β, γ e σ são substituídos por R₀, D = 1/γ
## e período latente 1/σ; β é recalculado para manter o R₀ escolhido.

signal values_changed

const GROUP_ORDER := ["epi", "intervention", "population", "vital", "advanced", "sim", "abm"]
const GROUP_KEYS := {
	"epi": "GROUP_EPI", "intervention": "GROUP_INTERVENTION", "population": "GROUP_POPULATION",
	"vital": "GROUP_VITAL", "advanced": "GROUP_ADVANCED", "sim": "GROUP_SIM", "abm": "GROUP_ABM",
}
const R0_RANGE := Vector2(0.0, 20.0)

var definition: ModelDefinition
## Valores reais usados pelo núcleo.
var values: Dictionary = {}
var density: bool = false
var vital: bool = false
var reparam: bool = false
var r0_target: float = 3.0
var _controls: Dictionary = {}


func setup(def: ModelDefinition, initial_values: Dictionary, use_density: bool, use_vital: bool, use_reparam: bool) -> void:
	definition = def
	values = initial_values
	density = use_density
	vital = use_vital
	reparam = use_reparam
	if reparam:
		r0_target = R0Ngm.r0(CompiledModel.new(definition, values, density))
	_rebuild()


func _rebuild() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_controls.clear()
	for group in GROUP_ORDER:
		if group == "vital" and not vital:
			continue
		var params: Array[ParameterDef] = []
		for p in definition.parameters:
			if p.group == group:
				params.append(p)
		if params.is_empty():
			continue
		var header := Label.new()
		header.text = tr(GROUP_KEYS[group])
		header.add_theme_color_override("font_color", Color(0.98, 0.84, 0.45))
		add_child(header)
		for p in params:
			if reparam and p.id == "beta" and p.transmission:
				_add_row("R0", "PARAM_R0", "R₀", "UNIT_NONE", "PARAM_R0_DESC",
					R0_RANGE.x, R0_RANGE.y, 0.05, false, r0_target)
			elif reparam and p.id == "gamma":
				_add_inverse_row(p, "PARAM_D", "D", "PARAM_D_DESC")
			elif reparam and p.id == "sigma":
				_add_inverse_row(p, "PARAM_LATENT", "1/σ", "PARAM_LATENT_DESC")
			else:
				_add_param_row(p)
		add_child(HSeparator.new())


func _add_param_row(p: ParameterDef) -> void:
	var lo := p.min_value
	var hi := p.max_value
	var step := p.step
	var unit := p.unit_key
	if density and p.transmission:
		var n := maxf(1.0, float(values.get("N", 1.0)))
		lo /= n
		hi /= n
		step = (hi - lo) / 400.0
		unit = "UNIT_PER_IND_DAY"
	_add_row(p.id, p.name_key, p.symbol, unit, p.description_key, lo, hi, step, p.integer,
		float(values.get(p.id, p.default_value)))


## Linha que exibe 1/valor (D = 1/γ, período latente = 1/σ), em dias.
func _add_inverse_row(p: ParameterDef, name_key: String, symbol: String, desc_key: String) -> void:
	var lo := 1.0 / p.max_value
	var hi := 1.0 / maxf(p.min_value, 1e-6)
	var current := 1.0 / maxf(float(values.get(p.id, p.default_value)), 1e-6)
	_add_row("inv:" + p.id, name_key, symbol, "UNIT_DAYS", desc_key, lo, hi, 0.1, false, current)


func _add_row(key: String, name_key: String, symbol: String, unit_key: String, desc_key: String,
		lo: float, hi: float, step: float, integer: bool, value: float) -> void:
	var tooltip := "%s (%s)\n%s\n%s: %s" % [tr(name_key), symbol, tr(desc_key), tr("UI_UNIT"), tr(unit_key)]
	var title := Label.new()
	title.text = "%s  %s" % [symbol, tr(name_key)]
	title.tooltip_text = tooltip
	title.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(title)
	var row := HBoxContainer.new()
	var slider := HSlider.new()
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.tooltip_text = tooltip
	var spin := SpinBox.new()
	spin.custom_minimum_size.x = 96
	spin.tooltip_text = tooltip
	for r: Range in [slider, spin]:
		r.min_value = lo
		r.max_value = hi
		r.step = 1.0 if integer else step
		r.allow_greater = false
		r.allow_lesser = false
		r.set_value_no_signal(value)
	spin.get_line_edit().text = str(spin.value)
	var unit := Label.new()
	unit.text = tr(unit_key)
	unit.custom_minimum_size.x = 64
	unit.add_theme_font_size_override("font_size", 11)
	row.add_child(slider)
	row.add_child(spin)
	row.add_child(unit)
	add_child(row)
	_controls[key] = [slider, spin]
	slider.value_changed.connect(_on_changed.bind(key, spin))
	spin.value_changed.connect(_on_changed.bind(key, slider))


func _on_changed(value: float, key: String, mirror: Range) -> void:
	mirror.set_value_no_signal(value)
	if mirror is SpinBox:
		(mirror as SpinBox).get_line_edit().text = str(mirror.value)
	if key == "R0":
		r0_target = value
	elif key.begins_with("inv:"):
		values[key.substr(4)] = 1.0 / maxf(value, 1e-6)
	else:
		values[key] = value
	if reparam:
		values["beta"] = Reparam.beta_for_r0(definition, values, density, r0_target)
	if density and key == "N":
		# Faixas de β dependem de N no modo densidade.
		_rebuild.call_deferred()
	values_changed.emit()
