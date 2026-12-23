class_name ConfinedWalk
extends PlaceBehavior
## Confinamento: passeio aleatório restrito à baia de cada animal.

var _targets := PackedInt32Array()


func _residence_kind() -> WorldMap.Kind:
	return WorldMap.Kind.PEN


func prepare(sim: AbmSim, g: int) -> void:
	super(sim, g)
	for i in sim.members[g]:
		_targets.append(home[i])


func move(sim: AbmSim, members: PackedInt32Array, dt: float) -> void:
	_walk(sim, members, _targets, dt)
