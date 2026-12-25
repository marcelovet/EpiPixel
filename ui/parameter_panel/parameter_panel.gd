class_name ParameterPanel
extends VBoxContainer
## Painel de parâmetros gerado a partir dos `ParameterDef` do modelo:
## slider + campo numérico + unidade, agrupados, com tooltip didático.
## Na parametrização alternativa, β, γ e σ são substituídos por R₀, D = 1/γ
## e período latente 1/σ; β é recalculado para manter o R₀ escolhido.
## Com uma `Population`, β vem da grade WAIFW e os parâmetros que variam por espécie
## ficam em abas (uma por espécie); só os de simulação continuam globais.

signal values_changed

const GROUP_ORDER := ["epi", "intervention", "population", "vital", "advanced", "sim", "abm"]
const GROUP_KEYS := {
	"epi": "GROUP_EPI", "intervention": "GROUP_INTERVENTION", "population": "GROUP_POPULATION",
	"vital": "GROUP_VITAL", "advanced": "GROUP_ADVANCED", "sim": "GROUP_SIM", "abm": "GROUP_ABM",
}
const HIGHLIGHT := Color("#fbf236")
const R0_RANGE := Vector2(0.0, 20.0)

var definition: ModelDefinition
## Valores reais usados pelo núcleo.
var values: Dictionary = {}
var density: bool = false
var vital: bool = false
var reparam: bool = false
var r0_target: float = 3.0
## Espécies (null = uma espécie). Editada diretamente pelas abas e pela WAIFW.
var population: Population = null
var waifw: WaifwGrid
var _controls: Dictionary = {}
## Só estes parâmetros aceitam mudança, e ficam destacados (null = todos aceitam).
var _unlocked: Variant = null
var _titles: Dictionary = {}
## Contêiner que recebe as próximas linhas (o painel ou a aba de uma espécie).
var _target: Container


func setup(def: ModelDefinition, initial_values: Dictionary, use_density: bool, use_vital: bool, use_reparam: bool,
		pop: Population = null) -> void:
	definition = def
	values = initial_values
	density = use_density
	vital = use_vital
	population = pop
	reparam = use_reparam and pop == null
	if reparam:
		r0_target = R0Ngm.r0(CompiledModel.new(definition, values, density))
	_rebuild()


func _rebuild() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_controls.clear()
	_titles.clear()
	_target = self
	waifw = null
	if population != null:
		_rebuild_species()
		return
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
		header.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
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


func _group_header(group: String) -> void:
	var header := Label.new()
	header.text = tr(GROUP_KEYS[group])
	header.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	header.add_theme_color_override("font_color", Color(0.98, 0.84, 0.45))
	_target.add_child(header)


## Várias espécies: WAIFW, abas por espécie e parâmetros globais de simulação.
func _rebuild_species() -> void:
	var header := Label.new()
	header.text = tr("GROUP_WAIFW")
	header.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	header.tooltip_text = tr("WAIFW_TIP")
	header.mouse_filter = Control.MOUSE_FILTER_PASS
	header.add_theme_color_override("font_color", Color(0.98, 0.84, 0.45))
	add_child(header)
	waifw = WaifwGrid.new()
	waifw.setup(population, density)
	waifw.changed.connect(func() -> void: values_changed.emit())
	add_child(waifw)
	add_child(HSeparator.new())
	var tabs := TabContainer.new()
	tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(tabs)
	var per_species := Population.species_parameters(definition)
	for g in population.count():
		var box := VBoxContainer.new()
		box.name = tr(population.species_names[g])
		tabs.add_child(box)
		_target = box
		var own := population.values_for(definition, g, values)
		for group in GROUP_ORDER:
			if group == "vital" and not vital:
				continue
			var params: Array[ParameterDef] = []
			for p in per_species:
				if p.group == group:
					params.append(p)
			if params.is_empty():
				continue
			_group_header(group)
			for p in params:
				_add_row("sp%d:%s" % [g, p.id], p.name_key, p.symbol, p.unit_key, p.description_key,
					p.min_value, p.max_value, p.step, p.integer, float(own.get(p.id, p.default_value)))
	_target = self
	add_child(HSeparator.new())
	for p in definition.parameters:
		if p.group == Population.GLOBAL_GROUP:
			if not _controls.has("__sim_header"):
				_group_header(p.group)
				_controls["__sim_header"] = []
			_add_param_row(p)
	_controls.erase("__sim_header")


## Valor de um parâmetro de uma espécie pela interface (como se o usuário o mudasse).
func set_species_value(g: int, pid: String, value: float) -> void:
	var pair: Array = _controls["sp%d:%s" % [g, pid]]
	(pair[0] as Range).value = value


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
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.tooltip_text = tooltip
	title.mouse_filter = Control.MOUSE_FILTER_PASS
	_target.add_child(title)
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
	unit.custom_minimum_size.x = 64.0 * Settings.text_scale
	unit.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	unit.add_theme_font_size_override("font_size", Settings.font(11))
	row.add_child(slider)
	row.add_child(spin)
	row.add_child(unit)
	_target.add_child(row)
	slider.accessibility_name = title.text
	spin.get_line_edit().accessibility_name = title.text
	_controls[key] = [slider, spin]
	if _unlocked != null:
		_restrict_row(key, title)
	_titles[key] = title
	slider.value_changed.connect(_on_changed.bind(key, spin))
	spin.value_changed.connect(_on_changed.bind(key, slider))


func focus_param(key: String) -> void:
	GameUi.focus(_controls[key][0])


## Trava todos os parâmetros, menos os de `keys`.
func restrict(keys: PackedStringArray) -> void:
	_unlocked = keys
	for key: String in _controls:
		_restrict_row(key, _titles[key])


func _restrict_row(key: String, title: Label) -> void:
	var free: bool = (_unlocked as PackedStringArray).has(key)
	(_controls[key][0] as HSlider).editable = free
	(_controls[key][1] as SpinBox).editable = free
	title.remove_theme_color_override("font_color")
	title.modulate.a = 1.0 if free else 0.45
	if free:
		title.add_theme_color_override("font_color", HIGHLIGHT)


func _on_changed(value: float, key: String, mirror: Range) -> void:
	mirror.set_value_no_signal(value)
	if mirror is SpinBox:
		(mirror as SpinBox).get_line_edit().text = str(mirror.value)
	if key.begins_with("sp"):
		var parts := key.substr(2).split(":")
		population.species_params[int(parts[0])][parts[1]] = value
		if density and parts[1] == "N":
			_rebuild.call_deferred()
		values_changed.emit()
		return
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
