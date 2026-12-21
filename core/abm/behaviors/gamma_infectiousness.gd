class_name GammaInfectiousness
extends ContactModifier
## Superespalhadores: ν ~ Gama(k, 1/k), média 1 e variância 1/k (k pequeno = poucos
## indivíduos causam a maior parte das transmissões). Sem equivalente na EDO.

var k: float


func _init(dispersion: float) -> void:
	k = dispersion


func sample(rng: Rng) -> float:
	return rng.gamma(k) / k
