class_name AbmCalibration
extends RefCounted
## Calibração ABM ↔ EDO (docs/EQUACOES.md, "Calibração"): uma rodada de aquecimento
## sem transmissão mede c̄ = E[Σⱼ w(dᵢⱼ)], o número médio de contatos ponderados
## por agente com a mobilidade atual. No modo calibrado, b = r·C/c̄.

## Deslocamento da seed para que a calibração use um fluxo aleatório próprio.
const SEED_OFFSET := 7919


static func measure(rules: AbmRules, config: AbmConfig, dt: float, seed: int) -> float:
	if rules.error != "" or rules.n_agents < 2:
		return 0.0
	var steps := maxi(1, config.warmup_steps)
	var sim := AbmSim.new(rules, config, dt, (steps + 1) * dt, seed + SEED_OFFSET, 1.0)
	var pick := Rng.new(seed + 2 * SEED_OFFSET)
	var focal := mini(config.warmup_focal, sim.n)
	var total := 0.0
	for s in steps:
		sim.move_agents()
		sim.rebuild_hash()
		for f in focal:
			total += sim.contact_sum(pick.randi_range(0, sim.n - 1))
	return total / (steps * focal)
