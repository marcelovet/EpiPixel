class_name AbmCalibration
extends RefCounted
## Calibração ABM ↔ EDO (docs/EQUACOES.md §6.2 e §7): uma rodada de aquecimento
## sem transmissão mede c̄_gh = E[Σ_{j∈h} w(dᵢⱼ)] para agentes i da espécie g, o
## número médio de contatos ponderados com a mobilidade atual. No modo calibrado,
## b = r_gh·C_h/c̄_gh. Resultado: matriz G×G por linhas (G = 1: [c̄]).

## Deslocamento da seed para que a calibração use um fluxo aleatório próprio.
const SEED_OFFSET := 7919


static func measure(rules: AbmRules, config: AbmConfig, dt: float, seed: int) -> PackedFloat64Array:
	var g_count := maxi(1, rules.species)
	var out := PackedFloat64Array()
	out.resize(g_count * g_count)
	if rules.error != "" or rules.n_agents < 2:
		return out
	var steps := maxi(1, config.warmup_steps)
	var ones := PackedFloat64Array()
	ones.resize(g_count * g_count)
	ones.fill(1.0)
	var sim := AbmSim.new(rules, config, dt, (steps + 1) * dt, seed + SEED_OFFSET, ones)
	var pick := Rng.new(seed + 2 * SEED_OFFSET)
	for s in steps:
		sim.move_agents(dt)
		sim.rebuild_hash()
		for g in g_count:
			var group := sim.members[g]
			for f in mini(config.warmup_focal, group.size()):
				var sums := sim.contact_sums(group[pick.randi_range(0, group.size() - 1)])
				for h in g_count:
					out[g * g_count + h] += sums[h]
	for g in g_count:
		var focal := mini(config.warmup_focal, sim.members[g].size())
		for h in g_count:
			out[g * g_count + h] = out[g * g_count + h] / (steps * focal) if focal > 0 else 0.0
	return out
