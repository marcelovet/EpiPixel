class_name DailyRoutine
extends PlaceBehavior
## Rotina diária: casa → trabalho ou escola → (mercado) → casa. Cada pessoa sorteia o plano
## do dia (horários com ruído, desvio, mercado); a posição em t é a do plano naquela hora.
## O ruído faz a fração média de tempo em cada lugar ficar certa mesmo com passos de 2,4 h.

## Por membro: destino habitual e plano do dia (horas de saída, de volta e de fim do mercado).
var _workplace := PackedInt32Array()
var _destination := PackedInt32Array()
var _leave := PackedFloat64Array()
var _back := PackedFloat64Array()
var _market_end := PackedFloat64Array()
var _market := PackedInt32Array()
var _homes := PackedInt32Array()
var _targets := PackedInt32Array()
var _markets := PackedInt32Array()
var _anywhere := PackedInt32Array()
var _day: int = -1
var _species: int = 0


func prepare(sim: AbmSim, g: int) -> void:
	super(sim, g)
	_species = g
	var map := sim.config.map
	var id := sim.rules.species_id(g)
	var count := sim.members[g].size()
	var work := map.assign(WorldMap.Kind.WORK, id, count, sim.rng)
	var school := map.assign(WorldMap.Kind.SCHOOL, id, count, sim.rng)
	if not sim.config.closed_kinds.is_empty():
		closed.resize(WorldMap.KIND_IDS.size())
		for kind: int in sim.config.closed_kinds:
			closed[kind] = 1
	_markets = map.zones_for(WorldMap.Kind.MARKET, id)
	for kind in WorldMap.KIND_IDS.size():
		_anywhere.append_array(map.zones_for(kind, id))
	# Número exato de estudantes, escolhidos ao acaso.
	var order := PackedInt32Array(range(count))
	for i in range(count - 1, 0, -1):
		var j := sim.rng.randi_range(0, i)
		var swapped := order[i]
		order[i] = order[j]
		order[j] = swapped
	var students := roundi(count * profile.school_share)
	for k in count:
		_homes.append(home[sim.members[g][k]])
		var studies := school[k] >= 0 and order[k] < students
		var place := school[k] if studies else work[k]
		_workplace.append(place if place >= 0 else _homes[k])
	for arr in [_destination, _market, _targets]:
		arr.resize(count)
	for arr in [_leave, _back, _market_end]:
		arr.resize(count)


func move(sim: AbmSim, members: PackedInt32Array, dt: float) -> void:
	# 1e-9: t é múltiplo de Δt em ponto flutuante; sem a folga, 8 h poderia virar 7,99 h.
	var time := sim.move_clock + dt + 1e-9
	var day := int(floor(time))
	if day != _day:
		_day = day
		_plan_day(sim.rng.native)
	var hour := (time - day) * 24.0
	var homes := _homes
	var targets := _targets
	var leave := _leave
	var back := _back
	var market_end := _market_end
	var kinds := sim.config.map.kind
	var shut := closed
	var sick := held
	var destination := _destination
	var market := _market
	var alive := sim.rules.alive
	var comps := sim.comp
	var kept := 0
	for k in members.size():
		var z := homes[k]
		if hour >= leave[k]:
			if hour < back[k]:
				z = destination[k]
			elif hour < market_end[k]:
				z = market[k]
			if not shut.is_empty() and z != homes[k] and shut[kinds[z]] == 1:
				z = homes[k]
				kept += alive[comps[members[k]]]
			if not sick.is_empty() and sick[members[k]] == 1:
				z = homes[k]
		targets[k] = z
	kept_home = kept
	_targets = targets
	_walk(sim, members, targets, dt)


## Horários de um dia precisam de ao menos 10 instantes por dia.
func max_step() -> float:
	return 0.1


func can_stay_home() -> bool:
	return true


func site_kinds(sim: AbmSim) -> PackedInt32Array:
	var out := PackedInt32Array()
	out.resize(sim.n)
	out.fill(-1)
	var members := sim.members[_species]
	for k in members.size():
		out[members[k]] = sim.config.map.kind[_workplace[k]]
	return out


func _plan_day(rng: RandomNumberGenerator) -> void:
	var sd := profile.schedule_sd
	for k in _homes.size():
		_destination[k] = _workplace[k]
		if rng.randf() < profile.deviation * (1.0 - barrier):
			_destination[k] = _anywhere[rng.randi_range(0, _anywhere.size() - 1)]
		_leave[k] = clampf(profile.work_start + sd * rng.randfn(), 0.0, 24.0)
		_back[k] = clampf(profile.work_end + sd * rng.randfn(), _leave[k], 24.0)
		_market_end[k] = _back[k]
		if not _markets.is_empty() and rng.randf() < profile.market_share:
			_market[k] = _markets[rng.randi_range(0, _markets.size() - 1)]
			_market_end[k] = minf(24.0, _back[k] + profile.market_hours)
