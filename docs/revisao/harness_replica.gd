extends SceneTree
## Harness da réplica (docs/revisao/04-replica.md): valores do jogo para comparar com
## oraculo_replica.py. Uso: GODOT --headless --path . -s res://docs/revisao/harness_replica.gd

const DOGS := "res://data/populacoes/caes_humanos.json"
const CATTLE := "res://data/populacoes/bovinos_humanos.json"
const YEAR := 365.0


func _initialize() -> void:
	print("== 1. Equilíbrio endêmico (somas das espécies)")
	_eq("SEIR k=3/3, 10 anos, uma espécie", "seir", "", {"mu": 1 / (10 * YEAR), "k_E": 3, "k_I": 3})
	_eq("SEIR k=3/3, 20 anos, uma espécie", "seir", "", {"mu": 1 / (20 * YEAR), "k_E": 3, "k_I": 3})
	_eq("Cães e humanos, SIR, 5 anos", "sir", DOGS, {"mu": 1 / (5 * YEAR)})
	_eq("Bovinos e humanos, SEIR, 10 anos", "seir", CATTLE, {"mu": 1 / (10 * YEAR)})
	_eq("Cães e humanos, SEIR k=3/3, 10 anos", "seir", DOGS, {"mu": 1 / (10 * YEAR), "k_E": 3, "k_I": 3})
	_eq("Bovinos e humanos, SIR k_I=3, 20 anos", "sir", CATTLE, {"mu": 1 / (20 * YEAR), "k_I": 3})
	print("== 2. Casos secundários esperados por caso inicial (EDO), até t = 200")
	_idx("SIR padrão", "sir", "", {})
	_idx("SEIR padrão", "seir", "", {})
	_idx("SIR k_I=3", "sir", "", {"k_I": 3})
	_idx("SEIR k=3/3, μ=1/730", "seir", "", {"mu": 1 / 730.0, "k_E": 3, "k_I": 3})
	_idx("Cães e humanos, SIR", "sir", DOGS, {})
	_idx("Cães e humanos, SIR, μ=1/1000", "sir", DOGS, {"mu": 1 / 1000.0})
	_idx("Bovinos e humanos, SEIR", "seir", CATTLE, {})
	quit()


func _model(id: String, pop: String, over: Dictionary) -> CompiledModel:
	var def := ModelLoader.load_model("res://models/%s.json" % id)
	var p := def.param_defaults()
	p.merge(over, true)
	return CompiledModel.new(def, p, false, Population.load_file(pop) if pop != "" else null)


func _eq(label: String, id: String, pop: String, over: Dictionary) -> void:
	var m := _model(id, pop, over)
	var s := Summary.compute(m, OdeRK4.integrate(m, 200.0, 0.1))
	var e: Dictionary = s["endemic"]
	print("  %-40s [%s] S=%.4f E=%.4f I=%.5f R=%.4f" % [label, s["endemic_source"], e.get("S", NAN),
		e.get("E", 0.0), e.get("I", NAN), e.get("R", NAN)])


func _idx(label: String, id: String, pop: String, over: Dictionary) -> void:
	var m := _model(id, pop, over)
	var s := Summary.compute(m, OdeRK4.integrate(m, 200.0, 0.1))
	print("  %-40s E=%.4f" % [label, s["index_cases_expected"]])
