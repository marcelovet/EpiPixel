class_name ContactModifier
extends RefCounted
## Modifica a infecciosidade individual ν de quem transmite (sorteada ao nascer).
## Sem heterogeneidade, ν = 1 para todos.


static func for_profile(p: AbmProfile) -> ContactModifier:
	if p.dispersion_k > 0.0:
		return GammaInfectiousness.new(p.dispersion_k)
	return ContactModifier.new()


func sample(_rng: Rng) -> float:
	return 1.0
