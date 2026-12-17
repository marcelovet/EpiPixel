class_name Rng
extends RefCounted
## Gerador aleatório com seed central. Toda simulação estocástica deve receber
## um `Rng` (nunca usar randf() global): mesma seed + mesmos parâmetros =
## mesma simulação.

var seed: int
var _gen := RandomNumberGenerator.new()


func _init(initial_seed: int) -> void:
	seed = initial_seed
	_gen.seed = initial_seed


func randf() -> float:
	return _gen.randf()

