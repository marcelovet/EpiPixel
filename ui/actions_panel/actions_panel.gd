class_name ActionsPanel
extends VBoxContainer
## Linha do tempo de medidas: acrescentar, ajustar e retirar. Edita `actions` diretamente.

signal changed

const SCENARIO_DIR := "res://data/cenarios"
const KIND_KEYS := ["ACTION_VACCINATION", "ACTION_MASK", "ACTION_ISOLATION", "ACTION_CLOSURE", "ACTION_CULLING"]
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
}
const BY_KIND := [["start", "delay", "doses", "stock"], ["start", "delay", "duration", "coverage", "efficacy"],
	["start", "delay", "duration", "rate", "efficacy"], ["start", "delay", "duration"], ["start", "delay", "duration", "rate"]]

var actions: Array[Intervention] = []
var _add: OptionButton
var _list: VBoxContainer
var _species := PackedStringArray()
var _available := [true, true, true, true, true]
## Por espécie: 1 = pode ser abatida.
var _cullable := PackedByteArray([1])
var _scenarios: Array[Dictionary] = []


func _ready() -> void:
	var header := Label.new()
	header.text = tr("PANEL_ACTIONS")
	header.tooltip_text = tr("PANEL_ACTIONS_TIP")
	header.mouse_filter = Control.MOUSE_FILTER_PASS
	header.add_theme_font_size_override("font_size", 15)
	header.add_theme_color_override("font_color", Color(0.39, 0.61, 1.0))
	add_child(header)
	_add = OptionButton.new()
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


func needs_setup(species: PackedStringArray, available: Array, cullable: PackedByteArray) -> bool:
	return _add.item_count == 0 or species != _species or available != _available or cullable != _cullable


## `species`: nomes (vazio com uma). `available[kind]`: medidas que têm efeito no modelo e
## no mapa atuais; as outras ficam guardadas, sem efeito.
func setup(species: PackedStringArray, available: Array, cullable: PackedByteArray) -> void:
	_cullable = cullable
	_species = species
	_available = available
	_add.clear()
	_add.add_item(tr("ACTION_ADD"))
	for kind in KIND_KEYS.size():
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
	var out := [-1]
	for g in maxi(1, _species.size()):
		if a.kind != Intervention.Kind.CULLING or _cullable[g] == 1:
			out.append(g)
	return out


## Medidas com efeito agora.
func effective() -> Array[Intervention]:
	var out: Array[Intervention] = []
	for a in actions:
		if _available[a.kind] and targets_for(a).has(a.species):
			out.append(a)
	return out


func add_action(kind: Intervention.Kind) -> Intervention:
	var a := Intervention.new(kind)
	actions.append(a)
	_rebuild()
	changed.emit()
	return a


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
	remove.pressed.connect(func() -> void:
		actions.erase(a)
		_rebuild.call_deferred()
		changed.emit())
	title.add_child(remove)
	box.add_child(title)
	if a.kind == Intervention.Kind.CLOSURE:
		var kinds := [WorldMap.Kind.SCHOOL, WorldMap.Kind.WORK, WorldMap.Kind.MARKET]
		var names := kinds.map(func(k: int) -> String: return tr(WorldMap.KIND_NAMES[k]))
		box.add_child(_choice("ACTION_PLACE", names, kinds.find(a.place), func(i: int) -> void: a.place = kinds[i]))
	elif _species.size() > 1:
		var targets := targets_for(a)
		var names := targets.map(func(g: int) -> String:
			if g >= 0:
				return tr(_species[g])
			return tr("ACTION_ALL_CULLABLE" if a.kind == Intervention.Kind.CULLING else "ACTION_ALL_SPECIES"))
		box.add_child(_choice("ABM_SPECIES", names, targets.find(a.species), func(i: int) -> void: a.species = targets[i]))
	var grid := GridContainer.new()
	grid.columns = 2
	for field: String in BY_KIND[a.kind]:
		var info: Array = FIELDS[field]
		var property := "rate" if field == "doses" else field
		var name := Label.new()
		name.text = tr(info[0])
		name.add_theme_font_size_override("font_size", 12)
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
		grid.add_child(spin)
	box.add_child(grid)
	box.add_child(HSeparator.new())
	return box


func _choice(label_key: String, names: Array, selected: int, on_pick: Callable) -> Control:
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = tr(label_key)
	label.add_theme_font_size_override("font_size", 12)
	row.add_child(label)
	var option := OptionButton.new()
	option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for n: String in names:
		option.add_item(n)
	option.select(maxi(0, selected))
	option.item_selected.connect(func(i: int) -> void:
		on_pick.call(i)
		changed.emit())
	row.add_child(option)
	return row
