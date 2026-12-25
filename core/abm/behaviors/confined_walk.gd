class_name ConfinedWalk
extends PlaceBehavior
## Confinamento: passeio aleatório restrito à baia de cada animal. Com trânsito, dois
## animais sorteados trocam de baia, o que mantém a ocupação de cada uma.

var _targets := PackedInt32Array()


func _residence_kind() -> WorldMap.Kind:
	return WorldMap.Kind.PEN


func prepare(sim: AbmSim, g: int) -> void:
	super(sim, g)
	for i in sim.members[g]:
		_targets.append(home[i])


func move(sim: AbmSim, members: PackedInt32Array, dt: float) -> void:
	var moving := transit * (1.0 - barrier)
	if moving > 0.0:
		# Cada troca muda dois animais: metade das mudanças é iniciada por cada um.
		var p := 1.0 - exp(-moving / 2.0 * dt)
		var rng := sim.rng.native
		for k in members.size():
			if rng.randf() < p:
				var other := rng.randi_range(0, members.size() - 1)
				var pen := _targets[k]
				_targets[k] = _targets[other]
				_targets[other] = pen
				home[members[k]] = _targets[k]
				home[members[other]] = pen
	_walk(sim, members, _targets, dt)
