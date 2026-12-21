class_name AbmPanel
extends VBoxContainer
## Controles do ABM: ligar/desligar, espécie cujo perfil se edita, movimento,
## superespalhadores, núcleo de distância, modo de calibração, parâmetros numéricos
## (via ParameterPanel), réplicas e seed.

signal changed
signal enabled_changed(on: bool)

## Parâmetros numéricos; o padrão vem de AbmConfig ou, com "profile", do perfil da
## espécie selecionada. "free_only": só no modo livre; "levy_only": só com voos de
## Lévy; "k_only": só com superespalhadores.
const PARAMS := [
	{"id": "speed", "name": "ABM_SPEED", "symbol": "v", "unit": "UNIT_TILES_PER_DAY", "min": 0.0, "max": 20.0,
		"step": 0.5, "description": "ABM_SPEED_DESC", "profile": true},
	{"id": "levy_alpha", "name": "ABM_LEVY_ALPHA", "symbol": "α", "unit": "UNIT_NONE", "min": 1.1, "max": 3.0,
		"step": 0.05, "description": "ABM_LEVY_ALPHA_DESC", "profile": true, "levy_only": true},
	{"id": "dispersion_k", "name": "ABM_DISPERSION_K", "symbol": "k", "unit": "UNIT_NONE", "min": 0.05, "max": 5.0,
		"step": 0.05, "description": "ABM_DISPERSION_K_DESC", "profile": true, "k_only": true},
	{"id": "radius", "name": "ABM_RADIUS", "symbol": "r", "unit": "UNIT_TILES", "min": 0.5, "max": 6.0,
		"step": 0.25, "description": "ABM_RADIUS_DESC"},
	{"id": "p_contact", "name": "ABM_P", "symbol": "p", "unit": "UNIT_PROB_PER_CONTACT_DAY", "min": 0.0, "max": 0.2,
		"step": 0.0005, "description": "ABM_P_DESC", "free_only": true},
	{"id": "replicas", "name": "ABM_REPLICAS", "symbol": "n", "unit": "UNIT_RUNS", "min": 0, "max": 100,
		"step": 1, "integer": true, "description": "ABM_REPLICAS_DESC"},
]

## k inicial ao ligar os superespalhadores (ilustrativo; para SARS, Lloyd-Smith et al.
## (2005) estimaram k ≈ 0,16).
const DEFAULT_K := 0.5

var config := AbmConfig.new()
## Fornece o p inicial ao entrar no modo livre (NAN = manter o atual).
var p_provider: Callable
var enabled: bool = true
var _enable_check: CheckBox
var _body: VBoxContainer
var _species_row: HBoxContainer
var _species: OptionButton
## Espécie cujo perfil os controles editam.
var _selected: int = 0
var _superspreaders: CheckBox
var _movement: OptionButton
var _kernel: OptionButton
var _mode: OptionButton
var _params: ParameterPanel
var _values: Dictionary = {}
var _seed: SpinBox
var _status: Label


func _ready() -> void:
	var header := Label.new()
	header.text = tr("PANEL_ABM")
	header.add_theme_font_size_override("font_size", 15)
	header.add_theme_color_override("font_color", Color(0.39, 0.61, 1.0))
	add_child(header)
	_enable_check = CheckBox.new()
	_enable_check.text = tr("ABM_ENABLE")
	_enable_check.tooltip_text = tr("ABM_ENABLE_TIP")
	_enable_check.button_pressed = enabled
	_enable_check.toggled.connect(set_enabled)
	add_child(_enable_check)
	_body = VBoxContainer.new()
	add_child(_body)
	_species = _option("ABM_SPECIES", "ABM_SPECIES_TIP", [])
	_species_row = _species.get_parent()
	_species_row.visible = false
	_species.item_selected.connect(func(i: int) -> void:
		_selected = i
		_sync_profile_controls())
	_movement = _option("ABM_MOVEMENT", "ABM_MOVEMENT_TIP", ["ABM_RANDOM_WALK", "ABM_WELL_MIXED", "ABM_LEVY"])
	_movement.item_selected.connect(func(i: int) -> void:
		config.profile(_selected).movement = i as AbmConfig.Movement
		_rebuild_params()
		changed.emit())
	_superspreaders = CheckBox.new()
	_superspreaders.text = tr("ABM_SUPERSPREADERS")
	_superspreaders.tooltip_text = tr("ABM_SUPERSPREADERS_TIP")
	_superspreaders.toggled.connect(func(on: bool) -> void:
		config.profile(_selected).dispersion_k = DEFAULT_K if on else 0.0
		_rebuild_params()
		changed.emit())
	_body.add_child(_superspreaders)
	_kernel = _option("ABM_KERNEL", "ABM_KERNEL_TIP", ["ABM_KERNEL_STEP", "ABM_KERNEL_TRIANGULAR"])
	_kernel.item_selected.connect(func(i: int) -> void:
		config.kernel = i as AbmConfig.Kernel
		changed.emit())
	_mode = _option("ABM_MODE", "ABM_MODE_TIP", ["ABM_CALIBRATED", "ABM_FREE"])
	_mode.item_selected.connect(func(i: int) -> void:
		set_calibrated(i == 0, p_provider.call() if p_provider.is_valid() else NAN))
	_params = ParameterPanel.new()
	_params.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_params.values_changed.connect(_on_params_changed)
	_body.add_child(_params)
	var seed_row := HBoxContainer.new()
	var seed_label := Label.new()
	seed_label.text = tr("ABM_SEED")
	seed_label.tooltip_text = tr("ABM_SEED_TIP")
	seed_label.mouse_filter = Control.MOUSE_FILTER_PASS
	seed_row.add_child(seed_label)
	_seed = SpinBox.new()
	_seed.min_value = 0
	_seed.max_value = 999999
	_seed.value = config.seed
	_seed.tooltip_text = tr("ABM_SEED_TIP")
	_seed.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_seed.value_changed.connect(func(v: float) -> void:
		config.seed = int(v)
		changed.emit())
	seed_row.add_child(_seed)
	var new_seed := Button.new()
	new_seed.text = tr("ABM_NEW_SEED")
	new_seed.tooltip_text = tr("ABM_NEW_SEED_TIP")
	new_seed.pressed.connect(func() -> void: _seed.value = int(Time.get_ticks_usec() % 1000000))
	seed_row.add_child(new_seed)
	_body.add_child(seed_row)
	_status = Label.new()
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.custom_minimum_size.x = 280
	_status.add_theme_font_size_override("font_size", 12)
	_status.add_theme_color_override("font_color", Color(0.7, 0.73, 0.8))
	_body.add_child(_status)
	_rebuild_params()


func _option(label_key: String, tip_key: String, items: Array) -> OptionButton:
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = tr(label_key)
	label.tooltip_text = tr(tip_key)
	label.mouse_filter = Control.MOUSE_FILTER_PASS
	label.custom_minimum_size.x = 110
	row.add_child(label)
	var option := OptionButton.new()
	option.tooltip_text = tr(tip_key)
	option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for key in items:
		option.add_item(tr(key))
	row.add_child(option)
	_body.add_child(row)
	return option


func set_enabled(on: bool) -> void:
	enabled = on
	_enable_check.set_pressed_no_signal(on)
	_body.visible = on
	enabled_changed.emit(on)


## Alterna calibrado/livre. Ao entrar no modo livre, `p_start` (se dado) preserva a
## epidemia atual: p = 1 − exp(−β_c) com o β_c calibrado.
func set_calibrated(on: bool, p_start: float = NAN) -> void:
	config.calibrated = on
	_mode.select(0 if on else 1)
	if not on and not is_nan(p_start):
		config.p_contact = clampf(p_start, 0.0, 0.2)
	_rebuild_params()
	changed.emit()


func set_status(text: String) -> void:
	_status.text = text


## Espécies da população (nomes já traduzíveis) e seus perfis; um nome = uma espécie.
func set_species(names: PackedStringArray, profiles: Array[AbmProfile]) -> void:
	config.profiles = profiles
	_species.clear()
	for n in names:
		_species.add_item(tr(n))
	_species_row.visible = names.size() > 1
	_selected = 0
	if _species.item_count > 0:
		_species.select(0)
	_sync_profile_controls()


func _sync_profile_controls() -> void:
	var prof := config.profile(_selected)
	_movement.select(prof.movement)
	_superspreaders.set_pressed_no_signal(prof.dispersion_k > 0.0)
	_rebuild_params()


func _owner_of(d: Dictionary) -> Object:
	return config.profile(_selected) if d.get("profile", false) else config


func _rebuild_params() -> void:
	var def := ModelDefinition.new()
	_values = {}
	var prof := config.profile(_selected)
	for d: Dictionary in PARAMS:
		if d.get("free_only", false) and config.calibrated:
			continue
		if d.get("levy_only", false) and prof.movement != AbmConfig.Movement.LEVY:
			continue
		if d.get("k_only", false) and prof.dispersion_k <= 0.0:
			continue
		var entry := d.duplicate()
		entry["group"] = "abm"
		entry["default"] = _owner_of(d).get(d["id"])
		def.parameters.append(ParameterDef.from_dict(entry))
		_values[d["id"]] = float(_owner_of(d).get(d["id"]))
	_params.setup(def, _values, false, false, false)


func _on_params_changed() -> void:
	for d: Dictionary in PARAMS:
		var id: String = d["id"]
		if not _values.has(id):
			continue
		var target := _owner_of(d)
		var v: float = _values[id]
		target.set(id, int(v) if typeof(target.get(id)) == TYPE_INT else v)
	changed.emit()
