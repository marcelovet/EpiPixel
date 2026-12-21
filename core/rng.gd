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



## Normal padrão (média 0, desvio 1).
func randfn() -> float:
	return _gen.randfn(0.0, 1.0)


## Inteiro uniforme em [lo, hi].
func randi_range(lo: int, hi: int) -> int:
	return _gen.randi_range(lo, hi)


## Tempo exponencial com taxa `rate` (INF se a taxa é nula).
func exponential(rate: float) -> float:
	if rate <= 0.0:
		return INF
	return -log(1.0 - _gen.randf()) / rate


## Tempo Erlang(k) com média 1/rate: soma de k exponenciais de taxa k·rate
## (equivalente à cadeia linear de k subestágios da EDO).
func erlang(rate: float, k: int) -> float:
	if rate <= 0.0:
		return INF
	var total := 0.0
	for i in maxi(1, k):
		total += exponential(rate * k)
	return total
