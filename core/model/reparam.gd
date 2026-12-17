class_name Reparam
extends RefCounted
## Parametrização alternativa (β, γ) ↔ (R₀, D = 1/γ).
## Como toda taxa de contato é proporcional a β, R₀ é linear em β:
## β = R₀_alvo / R₀(β = 1), com R₀(β = 1) calculado pela NGM. Vale para
## qualquer modelo definido por dados cujo parâmetro de transmissão seja "beta".


static func beta_for_r0(def: ModelDefinition, params: Dictionary, density: bool, r0_target: float) -> float:
	var p := params.duplicate()
	p["beta"] = 1.0
	var unit := R0Ngm.r0(CompiledModel.new(def, p, density))
	if unit <= 0.0 or is_inf(unit) or is_nan(unit):
		return float(params.get("beta", 0.0))
	return r0_target / unit
