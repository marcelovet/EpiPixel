class_name AbmPanel
extends VBoxContainer
## Controles do ABM: ligar/desligar, espécie cujo perfil se edita, movimento,
## superespalhadores, núcleo de distância, modo de calibração, parâmetros numéricos
## (via ParameterPanel), réplicas e seed.

signal changed
signal enabled_changed(on: bool)

## Parâmetros numéricos; o padrão vem de AbmConfig ou, com "profile", do perfil da
## espécie selecionada. "free_only": só no modo livre; "levy_only": só com voos de
## Lévy; "k_only": só com superespalhadores; "only": só com esse comportamento.
const PARAMS := [
	{"id": "speed", "name": "ABM_SPEED", "symbol": "v", "unit": "UNIT_TILES_PER_DAY", "min": 0.0, "max": 20.0,
		"step": 0.5, "description": "ABM_SPEED_DESC", "profile": true},
	{"id": "levy_alpha", "name": "ABM_LEVY_ALPHA", "symbol": "α", "unit": "UNIT_NONE", "min": 1.1, "max": 3.0,
		"step": 0.05, "description": "ABM_LEVY_ALPHA_DESC", "profile": true, "levy_only": true},
	{"id": "dispersion_k", "name": "ABM_DISPERSION_K", "symbol": "k", "unit": "UNIT_NONE", "min": 0.05, "max": 5.0,
		"step": 0.05, "description": "ABM_DISPERSION_K_DESC", "profile": true, "k_only": true},
	{"id": "work_start", "name": "ABM_WORK_START", "symbol": "h₁", "unit": "UNIT_HOUR", "min": 0.0, "max": 12.0,
		"step": 0.5, "description": "ABM_WORK_START_DESC", "profile": true,
		"only": AbmConfig.Movement.ROUTINE},
	{"id": "work_end", "name": "ABM_WORK_END", "symbol": "h₂", "unit": "UNIT_HOUR", "min": 12.0, "max": 24.0,
		"step": 0.5, "description": "ABM_WORK_END_DESC", "profile": true,
		"only": AbmConfig.Movement.ROUTINE},
	{"id": "schedule_sd", "name": "ABM_SCHEDULE_SD", "symbol": "s", "unit": "UNIT_HOUR", "min": 0.0, "max": 4.0,
		"step": 0.25, "description": "ABM_SCHEDULE_SD_DESC", "profile": true,
		"only": AbmConfig.Movement.ROUTINE},
	{"id": "deviation", "name": "ABM_DEVIATION", "symbol": "d", "unit": "UNIT_PROPORTION", "min": 0.0, "max": 1.0,
		"step": 0.05, "description": "ABM_DEVIATION_DESC", "profile": true,
		"only": AbmConfig.Movement.ROUTINE},
	{"id": "school_share", "name": "ABM_SCHOOL_SHARE", "symbol": "e", "unit": "UNIT_PROPORTION", "min": 0.0, "max": 1.0,
		"step": 0.05, "description": "ABM_SCHOOL_SHARE_DESC", "profile": true,
		"only": AbmConfig.Movement.ROUTINE},
	{"id": "market_share", "name": "ABM_MARKET_SHARE", "symbol": "m", "unit": "UNIT_PROPORTION", "min": 0.0, "max": 1.0,
		"step": 0.05, "description": "ABM_MARKET_SHARE_DESC", "profile": true,
		"only": AbmConfig.Movement.ROUTINE},
	{"id": "cohesion", "name": "ABM_COHESION", "symbol": "c", "unit": "UNIT_NONE", "min": 0.0, "max": 10.0,
		"step": 0.5, "description": "ABM_COHESION_DESC", "profile": true, "only": AbmConfig.Movement.HERD},
	{"id": "alignment", "name": "ABM_ALIGNMENT", "symbol": "a", "unit": "UNIT_NONE", "min": 0.0, "max": 3.0,
		"step": 0.1, "description": "ABM_ALIGNMENT_DESC", "profile": true, "only": AbmConfig.Movement.HERD},
	{"id": "separation", "name": "ABM_SEPARATION", "symbol": "s", "unit": "UNIT_NONE", "min": 0.0, "max": 5.0,
		"step": 0.25, "description": "ABM_SEPARATION_DESC", "profile": true, "only": AbmConfig.Movement.HERD},
	{"id": "home_range", "name": "ABM_HOME_RANGE", "symbol": "σ", "unit": "UNIT_TILES", "min": 0.5, "max": 15.0,
		"step": 0.5, "description": "ABM_HOME_RANGE_DESC", "profile": true, "only": AbmConfig.Movement.TERRITORY},
	{"id": "trip_rate", "name": "ABM_TRIP_RATE", "symbol": "u", "unit": "UNIT_PER_DAY", "min": 0.0, "max": 1.0,
		"step": 0.05, "description": "ABM_TRIP_RATE_DESC", "profile": true, "only": AbmConfig.Movement.TERRITORY},
	{"id": "trip_days", "name": "ABM_TRIP_DAYS", "symbol": "τ", "unit": "UNIT_DAYS", "min": 0.1, "max": 5.0,
		"step": 0.1, "description": "ABM_TRIP_DAYS_DESC", "profile": true, "only": AbmConfig.Movement.TERRITORY},
	{"id": "night_range", "name": "ABM_NIGHT_RANGE", "symbol": "σ", "unit": "UNIT_TILES", "min": 1.0, "max": 30.0,
		"step": 1.0, "description": "ABM_NIGHT_RANGE_DESC", "profile": true, "only": AbmConfig.Movement.NOCTURNAL},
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
## Id do item "livre" no seletor de calibração (os outros são AbmConfig.ContactRule).
const FREE_ID := 9
## Na ordem de AbmConfig.Movement.
const MOVEMENT_KEYS := ["ABM_RANDOM_WALK", "ABM_WELL_MIXED", "ABM_LEVY", "ABM_CONFINED", "ABM_ROUTINE", "ABM_HERD",
	"ABM_TERRITORY", "ABM_NOCTURNAL"]
const RULE_KEYS := ["ABM_RULE_SAME_CONTACTS", "ABM_RULE_MIXED", "ABM_RULE_SAME_PER_CONTACT"]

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
	header.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	header.add_theme_font_size_override("font_size", Settings.font(15))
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
	_movement = _option("ABM_MOVEMENT", "ABM_MOVEMENT_TIP", MOVEMENT_KEYS)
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
	_mode = _option("ABM_MODE", "ABM_MODE_TIP", [])
	_mode.item_selected.connect(func(i: int) -> void:
		var id := _mode.get_item_id(i)
		if id != FREE_ID:
			config.contact_rule = id as AbmConfig.ContactRule
		set_calibrated(id != FREE_ID, p_provider.call() if p_provider.is_valid() else NAN))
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
	_seed.get_line_edit().accessibility_name = seed_label.text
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
	_status.add_theme_font_size_override("font_size", Settings.font(12))
	_status.add_theme_color_override("font_color", Color(0.7, 0.73, 0.8))
	_body.add_child(_status)
	refresh_map()


## Ajusta as opções ao mapa de `config`: comportamentos com lugares e modos de calibração
## só existem com um mapa.
func refresh_map() -> void:
	var with_map := config.map != null
	for i in _movement.item_count:
		_movement.set_item_disabled(i, not with_map and MovementBehavior.residence(i as AbmConfig.Movement) >= 0)
	_mode.clear()
	if with_map:
		for rule in RULE_KEYS.size():
			_mode.add_item(tr(RULE_KEYS[rule]), rule)
	else:
		_mode.add_item(tr("ABM_CALIBRATED"), AbmConfig.ContactRule.SAME_CONTACTS)
	_mode.add_item(tr("ABM_FREE"), FREE_ID)
	_mode.tooltip_text = tr("ABM_RULE_TIP") if with_map else tr("ABM_MODE_TIP")
	_select_mode()
	_sync_profile_controls()


func _select_mode() -> void:
	var id: int = FREE_ID if not config.calibrated else (config.contact_rule if config.map != null else 0)
	_mode.select(_mode.get_item_index(id))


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
	option.accessibility_name = label.text
	option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# Nomes longos são cortados; senão, alargariam o painel além da janela.
	option.fit_to_longest_item = false
	option.clip_text = true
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
	_select_mode()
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


## Mostra outra configuração inteira, sem avisar `changed`.
func load_config(other: AbmConfig, names: PackedStringArray) -> void:
	config = other
	set_species(names, config.profiles)
	_kernel.select(config.kernel)
	_seed.set_value_no_signal(config.seed)
	refresh_map()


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
		if d.has("only") and prof.movement != d["only"]:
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
