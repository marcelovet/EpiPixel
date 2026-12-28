class_name TestCase
extends RefCounted
## Classe base dos testes. Cada método `test_*` de uma subclasse é executado
## pelo `tests/run_tests.gd`. Falhas são acumuladas em `failures`.

var failures: PackedStringArray = PackedStringArray()
var assertions: int = 0


func assert_true(condition: bool, msg: String = "") -> void:
	assertions += 1
	if not condition:
		failures.append("esperado verdadeiro: %s" % msg)


func assert_eq(actual: Variant, expected: Variant, msg: String = "") -> void:
	assertions += 1
	if actual != expected:
		failures.append("%s: obtido %s, esperado %s" % [msg, str(actual), str(expected)])


## Compara `actual` com `expected` com tolerância absoluta `tol`.
func assert_near(actual: float, expected: float, tol: float, msg: String = "") -> void:
	assertions += 1
	if is_nan(actual) or absf(actual - expected) > tol:
		failures.append("%s: obtido %s, esperado %s (tol %s)" % [msg, actual, expected, tol])


## Compara com tolerância relativa `rel_tol` (|a − e| ≤ rel_tol·|e|).
func assert_rel(actual: float, expected: float, rel_tol: float, msg: String = "") -> void:
	assert_near(actual, expected, rel_tol * absf(expected), msg)


## Leva o cursor de uma cena até `time`. Cada `set_cursor` avança por um tempo limitado de
## relógio; repetir faz o resultado não depender da carga da máquina.
func seek(scene: Node, time: float) -> void:
	scene.set_cursor(time)
	while scene.cursor_t < time - 1e-9 and not scene.abm.sim.done():
		scene.set_cursor(time)
