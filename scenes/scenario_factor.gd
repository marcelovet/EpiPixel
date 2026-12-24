class_name ScenarioFactor
extends RefCounted
## Um fator que o Comparador pode variar: um parâmetro, uma entrada da WAIFW, o mapa, um
## comportamento ou uma ação. `applied` devolve uma cópia do cenário com só esse fator mudado.

## Tipos, na ordem do menu (chaves de tradução dos grupos).
const GROUPS := ["FACTOR_GROUP_PARAMS", "FACTOR_GROUP_WORLD", "FACTOR_GROUP_ACTIONS"]

var id: String
var group: int
var label: String
## Vazio = número; senão, os valores possíveis e os nomes deles.
var choices: Array = []
var choice_names := PackedStringArray()
var min_value: float
var max_value: float
var step: float
var integer: bool = false
var unit: String = ""
var _read: Callable
var _write: Callable


static func list_for(s: Scenario) -> Array[ScenarioFactor]:
	var out: Array[ScenarioFactor] = []
	if s.population == null:
		for p in s.definition.parameters:
			if _varies(s, p):
				out.append(_parameter(s, p, -1))
	else:
		for g in s.species_count():
			for h in s.species_count():
				out.append(_waifw(s, g, h))
		for g in s.species_count():
			for p in Population.species_parameters(s.definition):
				if _varies(s, p):
					out.append(_parameter(s, p, g))
	out.append(_map(s))
	for g in s.species_count():
		out.append(_movement(s, g))
		out.append(_number("dispersion:%d" % g, 1, _translate("FACTOR_DISPERSION") + _of(s, g), 0.0, 5.0, 0.05,
			func(x: Scenario) -> float: return x.config.profile(g).dispersion_k,
			func(x: Scenario, v: float) -> void: x.config.profile(g).dispersion_k = v))
	out.append(_add_action(s))
	var effective := s.effective_actions()
	for i in s.actions.size():
		if effective.has(s.actions[i]):
			out.append_array(_action(s, i))
	return out


func value(s: Scenario) -> Variant:
	return _read.call(s)


func applied(s: Scenario, v: Variant) -> Scenario:
	var out := s.copy()
	_write.call(out, v)
	return out


func value_text(s: Scenario) -> String:
	var v: Variant = value(s)
	if choices.is_empty():
		return Fmt.smart(v) if not integer else str(int(v))
	return choice_names[maxi(0, choices.find(v))]


## O horizonte e o Δt não são fatores: mudariam a régua, não a epidemia.
static func _varies(s: Scenario, p: ParameterDef) -> bool:
	return p.group != Population.GLOBAL_GROUP and (p.group != "vital" or s.vital)


static func _translate(key: String) -> String:
	return TranslationServer.translate(key)


static func _of(s: Scenario, g: int) -> String:
	return "" if s.species_count() == 1 else " (%s)" % _translate(s.population.species_names[g])


static func _number(factor_id: String, factor_group: int, text: String, lo: float, hi: float, increment: float, read: Callable,
		write: Callable) -> ScenarioFactor:
	var f := ScenarioFactor.new()
	f.id = factor_id
	f.group = factor_group
	f.label = text
	f.min_value = lo
	f.max_value = hi
	f.step = increment
	f._read = read
	f._write = write
	return f


static func _parameter(s: Scenario, p: ParameterDef, g: int) -> ScenarioFactor:
	var scale := 1.0 / maxf(1.0, float(s.values["N"])) if s.density and p.transmission else 1.0
	var text := "%s  %s%s" % [p.symbol, _translate(p.name_key), _of(s, g) if g >= 0 else ""]
	var f := _number(p.id if g < 0 else "%s:%d" % [p.id, g], 0, text, p.min_value * scale, p.max_value * scale,
		1.0 if p.integer else p.step * scale,
		func(x: Scenario) -> float:
			return float(x.values[p.id] if g < 0 else x.population.values_for(x.definition, g, x.values)[p.id]),
		func(x: Scenario, v: float) -> void:
			if g < 0:
				x.values[p.id] = v
			elif v != float(x.population.values_for(x.definition, g, x.values)[p.id]):
				# Um valor igual ao global continua herdado.
				x.population.species_params[g][p.id] = v)
	f.integer = p.integer
	f.unit = _translate("UNIT_PER_IND_DAY" if scale != 1.0 else p.unit_key)
	return f


static func _waifw(s: Scenario, g: int, h: int) -> ScenarioFactor:
	var n_h := maxf(1.0, float(s.population.values_for(s.definition, h, s.values)["N"])) if s.density else 1.0
	var f := _number("waifw:%d:%d" % [g, h], 0, "β  %s → %s" % [_translate(s.population.species_names[h]),
		_translate(s.population.species_names[g])], 0.0, 2.0 / n_h, 0.005 / n_h,
		func(x: Scenario) -> float: return x.population.beta(g, h),
		func(x: Scenario, v: float) -> void: x.population.set_beta(g, h, v))
	f.unit = _translate("UNIT_PER_IND_DAY" if s.density else "UNIT_PER_DAY")
	return f


static func _choice(factor_id: String, factor_group: int, text: String, options: Array, names: PackedStringArray, read: Callable,
		write: Callable) -> ScenarioFactor:
	var f := _number(factor_id, factor_group, text, 0.0, 0.0, 0.0, read, write)
	f.choices = options
	f.choice_names = names
	return f


## O mapa traz o raio de contato e o comportamento que serve nele.
static func _map(_s: Scenario) -> ScenarioFactor:
	var ids := [""]
	var names := PackedStringArray([_translate("UI_OPEN_FIELD")])
	for path in WorldMap.list_files():
		var map := WorldMap.load_file(path)
		if map.error == "":
			ids.append(map.id)
			names.append(_translate(map.name_key))
	return _choice("map", 1, _translate("UI_MAP"), ids, names,
		func(x: Scenario) -> String: return x.config.map.id if x.config.map != null else "",
		func(x: Scenario, v: String) -> void:
			if v != (x.config.map.id if x.config.map != null else ""):
				x.set_map(WorldMap.find(v))
				x.suit_movements())


static func _movement(s: Scenario, g: int) -> ScenarioFactor:
	var options := []
	var names := PackedStringArray()
	for movement: AbmConfig.Movement in AbmConfig.Movement.values():
		var place := MovementBehavior.residence(movement)
		if place < 0 or s.config.map != null and not s.config.map.zones_for(place, s.species_id(g)).is_empty():
			options.append(movement)
			names.append(_translate(AbmPanel.MOVEMENT_KEYS[movement]))
	return _choice("movement:%d" % g, 1, _translate("ABM_MOVEMENT") + _of(s, g), options, names,
		func(x: Scenario) -> int: return x.config.profile(g).movement,
		func(x: Scenario, v: int) -> void: x.config.profile(g).movement = v as AbmConfig.Movement)


static func _add_action(s: Scenario) -> ScenarioFactor:
	var options := [-1]
	var names := PackedStringArray([_translate("FACTOR_NO_ACTION")])
	var available := s.available_actions()
	for kind in Intervention.KIND_IDS.size():
		if available[kind]:
			options.append(kind)
			names.append(_translate(ActionsPanel.KIND_KEYS[kind]))
	return _choice("action_add", 2, _translate("FACTOR_ADD_ACTION"), options, names,
		func(_x: Scenario) -> int: return -1,
		func(x: Scenario, v: int) -> void:
			if v >= 0:
				var a := Intervention.new(v as Intervention.Kind)
				a.species = x.targets_for(a.kind)[0]
				x.actions.append(a))


## Retirar a ação i, ou mudar um dos números dela.
static func _action(s: Scenario, i: int) -> Array[ScenarioFactor]:
	var a := s.actions[i]
	var name := "%d. %s" % [i + 1, _translate(ActionsPanel.KIND_KEYS[a.kind])]
	var out: Array[ScenarioFactor] = []
	out.append(_choice("action_keep:%d" % i, 2, name, [true, false],
		PackedStringArray([_translate("FACTOR_WITH"), _translate("FACTOR_WITHOUT")]),
		func(_x: Scenario) -> bool: return true,
		func(x: Scenario, v: bool) -> void:
			if not v:
				x.actions.remove_at(i)))
	for field: String in ActionsPanel.BY_KIND[a.kind]:
		var info: Array = ActionsPanel.FIELDS[field]
		var property: String = ActionsPanel.PROPERTY.get(field, field)
		var f := _number("action:%d:%s" % [i, field], 2, "%s: %s" % [name, _translate(info[0])], info[1], info[2], info[3],
			func(x: Scenario) -> float: return float(x.actions[i].get(property)),
			func(x: Scenario, v: float) -> void: x.actions[i].set(property, int(v) if property == "stock" else v))
		out.append(f)
	return out
