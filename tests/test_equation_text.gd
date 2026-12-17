extends TestCase
## Equações e rótulos de fluxo gerados a partir da definição; reparametrização por R₀.


func _def(id: String) -> ModelDefinition:
	return ModelLoader.load_model("res://models/%s.json" % id)


func _params(def: ModelDefinition, overrides: Dictionary = {}) -> Dictionary:
	var p := def.param_defaults()
	p.merge(overrides, true)
	return p


func test_sir_equations_frequency() -> void:
	var def := _def("sir")
	var eq := EquationText.equations(def, _params(def), false)
	assert_eq(eq, PackedStringArray([
		"dS/dt = −β·S·I/N",
		"dI/dt = β·S·I/N − γ·I",
		"dR/dt = γ·I",
	]), "SIR por frequência, μ = 0")


func test_sir_equations_vital_density() -> void:
	var def := _def("sir")
	var eq := EquationText.equations(def, _params(def, {"mu": 0.01}), true)
	assert_eq(eq, PackedStringArray([
		"dS/dt = μ·N − β·S·I − μ·S",
		"dI/dt = β·S·I − γ·I − μ·I",
		"dR/dt = γ·I − μ·R",
	]), "SIR por densidade, com dinâmica vital")


func test_sirv_leaky_equations() -> void:
	var def := _def("sirv_leaky")
	var eq := EquationText.equations(def, _params(def, {"omega_v": 0.01}), false)
	assert_eq(eq, PackedStringArray([
		"dS/dt = ω_v·V − β·S·I/N − ν·S",
		"dI/dt = β·S·I/N + (1−ε)·β·V·I/N − γ·I",
		"dR/dt = γ·I",
		"dV/dt = ν·S − (1−ε)·β·V·I/N − ω_v·V",
	]), "SIRV leaky")


func test_flux_labels() -> void:
	var def := _def("sirv_aon")
	var p := _params(def)
	assert_eq(EquationText.flux_label(def, def.transitions[0], false), "β·S·I/N", "contato")
	assert_eq(EquationText.flux_label(def, def.transitions[1], false), "ε·ν·S", "vacinação")
	assert_true(EquationText.is_active(def, def.transitions[1], p), "vacinação ativa com ν > 0")
	assert_true(not EquationText.is_active(def, def.transitions[3], p), "ω_v = 0 inativo")


func test_beta_for_r0() -> void:
	var sir := _def("sir")
	assert_near(Reparam.beta_for_r0(sir, _params(sir), false, 2.5), 0.25, 1e-12, "SIR: β = R₀·γ")
	var seir := _def("seir")
	var p := _params(seir, {"mu": 0.01, "sigma": 0.3})
	p["beta"] = Reparam.beta_for_r0(seir, p, false, 3.0)
	assert_near(R0Ngm.r0(CompiledModel.new(seir, p, false)), 3.0, 1e-9, "SEIR: R₀ alvo atingido")
	var dens := _params(sir)
	dens["beta"] = Reparam.beta_for_r0(sir, dens, true, 2.0)
	assert_near(dens["beta"], 2.0 * 0.1 / 1000.0, 1e-15, "densidade: β = R₀·γ/N")
