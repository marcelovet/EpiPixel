class_name ActionsPanel
extends VBoxContainer
## Linha do tempo de medidas, comportamentos e eventos: acrescentar, ajustar e retirar. Edita `actions` diretamente.

signal changed

const SCENARIO_DIR := "res://data/cenarios"
const KIND_KEYS := ["ACTION_VACCINATION", "ACTION_MASK", "ACTION_ISOLATION", "ACTION_CLOSURE", "ACTION_CULLING",
	"ACTION_SELF_ISOLATION", "ACTION_FEAR", "ACTION_BARRIER", "ACTION_TRAVELLERS", "ACTION_GATHERING", "ACTION_TRANSIT"]
## Ordem no menu, em grupos: [título, medidas].
const GROUPS := [["ACTION_GROUP_CONTROL", [0, 1, 2, 3, 4, 7]], ["ACTION_GROUP_BEHAVIOR", [5, 6]], ["ACTION_GROUP_EVENTS", [8, 9, 10]]]
## Campos por medida: [propriedade, rótulo, mínimo, máximo, passo].
const FIELDS := {
	"start": ["ACTION_START", 0.0, 1000.0, 1.0],
	"delay": ["ACTION_DELAY", 0.0, 100.0, 1.0],
	"duration": ["ACTION_DURATION", 1.0, 1000.0, 1.0],
	"coverage": ["ACTION_COVERAGE", 0.0, 1.0, 0.05],
	"efficacy": ["ACTION_EFFICACY", 0.0, 1.0, 0.05],
	"rate": ["ACTION_DETECTION", 0.0, 2.0, 0.05],
	"doses": ["ACTION_DOSES", 0.0, 500.0, 5.0],
	"stock": ["ACTION_STOCK", 0.0, 5000.0, 50.0],
	"fatigue": ["ACTION_FATIGUE", 0.0, 500.0, 5.0],
	"withdrawal": ["ACTION_WITHDRAWAL", 0.0, 5.0, 0.1],
	"reduction": ["ACTION_REDUCTION", 0.0, 1.0, 0.05],
	"threshold": ["ACTION_THRESHOLD", 0.001, 0.5, 0.001],
	"lag": ["ACTION_LAG", 0.0, 60.0, 1.0],
	"arrivals": ["ACTION_ARRIVALS", 0.0, 50.0, 0.1],
	"share": ["ACTION_SHARE", 0.05, 1.0, 0.05],
	"intensity": ["ACTION_INTENSITY", 1.0, 20.0, 0.5],
	"swaps": ["ACTION_SWAPS", 0.0, 1.0, 0.01],
}
## Propriedade de `Intervention` por trás dos campos com outro nome.
const PROPERTY := {"doses": "rate", "withdrawal": "rate", "reduction": "efficacy", "arrivals": "rate",
	"share": "coverage", "intensity": "rate", "swaps": "rate"}
const BY_KIND := [["start", "delay", "doses", "stock"], ["start", "delay", "duration", "coverage", "efficacy", "fatigue"],
	["start", "delay", "duration", "rate", "efficacy"], ["start", "delay", "duration"], ["start", "delay", "duration", "rate"],
	["start", "duration", "coverage", "withdrawal", "efficacy"], ["start", "duration", "reduction", "threshold", "lag"],
	["start", "delay", "duration", "efficacy"], ["start", "duration", "arrivals"],
	["start", "duration", "share", "intensity"], ["start", "duration", "swaps"]]

var actions: Array[Intervention] = []
var _add: OptionButton
var _list: VBoxContainer
var _species := PackedStringArray()
var _available := []
## Por espécie: 1 = pode ser abatida.
var _cullable := PackedByteArray([1])
## Por espécie: 1 = pessoas.
var _people := PackedByteArray([1])
var _scenarios: Array[Dictionary] = []
## Campo do dia da decisão de cada ação.
var _start_spins := {}


func _ready() -> void:
	var header := Label.new()
	header.text = tr("PANEL_ACTIONS")
	header.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	header.tooltip_text = tr("PANEL_ACTIONS_TIP")
	header.mouse_filter = Control.MOUSE_FILTER_PASS
	header.add_theme_font_size_override("font_size", Settings.font(15))
	header.add_theme_color_override("font_color", Color(0.39, 0.61, 1.0))
	add_child(header)
	_add = OptionButton.new()
	_add.accessibility_name = tr("ACTION_ADD")
	_add.tooltip_text = tr("PANEL_ACTIONS_TIP")
	_add.fit_to_longest_item = false
	_add.clip_text = true
	_add.item_selected.connect(_on_add)
	add_child(_add)
	_list = VBoxContainer.new()
	add_child(_list)
	for f in DirAccess.get_files_at(SCENARIO_DIR):
		if f.ends_with(".json"):
			var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(SCENARIO_DIR.path_join(f)))
			if typeof(data) == TYPE_DICTIONARY:
				_scenarios.append(data)


func needs_setup(species: PackedStringArray, available: Array, cullable: PackedByteArray, people: PackedByteArray) -> bool:
	return _add.item_count == 0 or species != _species or available != _available or cullable != _cullable or people != _people


## `species`: nomes (vazio com uma). `available[kind]`: medidas que têm efeito no modelo e
## no mapa atuais; as outras ficam guardadas, sem efeito.
func setup(species: PackedStringArray, available: Array, cullable: PackedByteArray, people: PackedByteArray) -> void:
	_cullable = cullable
	_people = people
	_species = species
	_available = available
	for a in actions:
		_fit_target(a)
	_add.clear()
	_add.add_item(tr("ACTION_ADD"))
	for group: Array in GROUPS:
		_add.add_separator(tr(group[0]))
		for kind: int in group[1]:
			_add.add_item(tr(KIND_KEYS[kind]), 1 + kind)
			_add.set_item_disabled(_add.item_count - 1, not available[kind])
	_add.add_separator(tr("ACTION_EXAMPLES"))
	for k in _scenarios.size():
		_add.add_item(tr(_scenarios[k]["name"]), 100 + k)
		for a: Dictionary in _scenarios[k]["actions"]:
			if not available[Intervention.KIND_IDS.find(a["kind"])]:
				_add.set_item_disabled(_add.item_count - 1, true)
	_add.select(0)
	_rebuild()


## Alvos possíveis de uma medida: −1 (todas as possíveis) e cada espécie.
func targets_for(a: Intervention) -> Array:
	return Intervention.possible_targets(a.kind, maxi(1, _species.size()), _cullable, _people)


## Troca um alvo impossível nesta população pelo primeiro possível.
func _fit_target(a: Intervention) -> void:
	var targets := targets_for(a)
	if not targets.has(a.species) and not targets.is_empty():
		a.species = targets[0]


## Medidas com efeito agora.
func effective() -> Array[Intervention]:
	var out: Array[Intervention] = []
	for a in actions:
		if _available[a.kind] and targets_for(a).has(a.species):
			out.append(a)
	return out


func add_action(kind: Intervention.Kind) -> Intervention:
	var a := Intervention.new(kind)
	_fit_target(a)
	actions.append(a)
	_rebuild()
	changed.emit()
	return a


## Muda o dia da decisão (marca arrastada no gráfico), no painel também.
func set_start(a: Intervention, start: float) -> void:
	if a.start == start or not actions.has(a):
		return
	a.start = start
	(_start_spins[a] as SpinBox).set_value_no_signal(start)
	changed.emit()


## Troca a lista toda, sem avisar `changed`.
func set_actions(list: Array[Intervention]) -> void:
	actions.assign(list)
	_rebuild()


func clear_actions() -> void:
	actions.clear()
	_rebuild()
	changed.emit()


func load_scenario(id: String) -> void:
	for d in _scenarios:
		if d["id"] == id:
			actions.clear()
			for a: Dictionary in d["actions"]:
				actions.append(Intervention.from_dict(a))
				_fit_target(actions[-1])
			_rebuild()
			changed.emit()


func _on_add(index: int) -> void:
	var id := _add.get_item_id(index)
	_add.select(0)
	if id >= 100:
		load_scenario(_scenarios[id - 100]["id"])
	elif id >= 1:
		add_action((id - 1) as Intervention.Kind)


func _rebuild() -> void:
	_start_spins.clear()
	for child in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	for a in actions:
		_list.add_child(_block(a))


func _block(a: Intervention) -> Control:
	var box := VBoxContainer.new()
	var title := HBoxContainer.new()
	var label := Label.new()
	label.text = tr(KIND_KEYS[a.kind]) + ("" if _available[a.kind] else " " + tr("ACTION_NO_EFFECT"))
	label.tooltip_text = tr(KIND_KEYS[a.kind] + "_TIP")
	label.mouse_filter = Control.MOUSE_FILTER_PASS
	label.clip_text = true
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.add_theme_color_override("font_color", Color(0.98, 0.84, 0.45) if _available[a.kind] else Color(0.6, 0.6, 0.6))
	title.add_child(label)
	var remove := Button.new()
	remove.text = "×"
	remove.tooltip_text = tr("ACTION_REMOVE")
	remove.accessibility_name = remove.tooltip_text
	remove.pressed.connect(func() -> void:
		actions.erase(a)
		_rebuild.call_deferred()
		changed.emit())
	title.add_child(remove)
	box.add_child(title)
	if a.kind == Intervention.Kind.CLOSURE or (a.kind == Intervention.Kind.GATHERING and _available[Intervention.Kind.CLOSURE]):
		var kinds := [WorldMap.Kind.SCHOOL, WorldMap.Kind.WORK, WorldMap.Kind.MARKET]
		var names := kinds.map(func(k: int) -> String: return tr(WorldMap.KIND_NAMES[k]))
		box.add_child(_choice("ACTION_PLACE", names, kinds.find(a.place), func(i: int) -> void: a.place = kinds[i]))
	# Vacinar por lugar só faz sentido onde alguém tem rotina.
	if a.kind == Intervention.Kind.VACCINATION and _available[Intervention.Kind.CLOSURE]:
		var sites := [-1, WorldMap.Kind.SCHOOL, WorldMap.Kind.WORK]
		var names := sites.map(func(k: int) -> String:
			return tr("MISSION_SITE_ALL") if k < 0 else tr("MISSION_SITE") % tr(WorldMap.KIND_NAMES[k]))
		box.add_child(_choice("ACTION_SITE", names, sites.find(a.site), func(i: int) -> void: a.site = sites[i]))
	if _species.size() > 1 and a.kind != Intervention.Kind.CLOSURE:
		var targets := targets_for(a)
		var names := targets.map(func(g: int) -> String:
			if g >= 0:
				return tr(_species[g])
			if a.kind == Intervention.Kind.CULLING:
				return tr("ACTION_ALL_CULLABLE")
			return tr("ACTION_ALL_PEOPLE" if Intervention.PEOPLE_ONLY.has(a.kind) else "ACTION_ALL_SPECIES"))
		box.add_child(_choice("ABM_SPECIES", names, targets.find(a.species), func(i: int) -> void: a.species = targets[i]))
	var grid := GridContainer.new()
	grid.columns = 2
	for field: String in BY_KIND[a.kind]:
		var info: Array = FIELDS[field]
		var property: String = PROPERTY.get(field, field)
		var name := Label.new()
		name.text = tr(info[0])
		name.add_theme_font_size_override("font_size", Settings.font(12))
		name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(name)
		var spin := SpinBox.new()
		spin.min_value = info[1]
		spin.max_value = info[2]
		spin.step = info[3]
		spin.set_value_no_signal(a.get(property))
		spin.value_changed.connect(func(v: float) -> void:
			a.set(property, int(v) if property == "stock" else v)
			changed.emit())
		spin.get_line_edit().accessibility_name = name.text
		grid.add_child(spin)
		if field == "start":
			_start_spins[a] = spin
	box.add_child(grid)
	box.add_child(HSeparator.new())
	return box


func _choice(label_key: String, names: Array, selected: int, on_pick: Callable) -> Control:
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = tr(label_key)
	label.add_theme_font_size_override("font_size", Settings.font(12))
	row.add_child(label)
	var option := OptionButton.new()
	option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	option.accessibility_name = label.text
	for n: String in names:
		option.add_item(n)
	option.select(maxi(0, selected))
	option.item_selected.connect(func(i: int) -> void:
		on_pick.call(i)
		changed.emit())
	row.add_child(option)
	return row
