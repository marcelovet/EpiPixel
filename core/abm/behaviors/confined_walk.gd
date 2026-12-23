class_name ConfinedWalk
extends PlaceBehavior
## Confinamento: passeio aleatório restrito à baia de cada animal. Com trânsito, animais
## sorteados mudam para outra baia, sorteada.

var _targets := PackedInt32Array()
var _pens := PackedInt32Array()


func _residence_kind() -> WorldMap.Kind:
	return WorldMap.Kind.PEN


func prepare(sim: AbmSim, g: int) -> void:
	super(sim, g)
	_pens = sim.config.map.zones_for(_residence_kind(), sim.rules.species_id(g))
	for i in sim.members[g]:
		_targets.append(home[i])


func move(sim: AbmSim, members: PackedInt32Array, dt: float) -> void:
	var moving := transit * (1.0 - barrier)
	if moving > 0.0:
		var p := 1.0 - exp(-moving * dt)
		for k in members.size():
			if sim.rng.randf() < p:
				_targets[k] = _pens[sim.rng.randi_range(0, _pens.size() - 1)]
				home[members[k]] = _targets[k]
	_walk(sim, members, _targets, dt)
