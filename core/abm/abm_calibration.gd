class_name AbmCalibration
extends RefCounted
## Calibração ABM ↔ EDO (docs/EQUACOES.md §6.2 e §7): uma rodada de aquecimento
## sem transmissão mede c̄_gh = E[Σ_{j∈h} w(dᵢⱼ)] para agentes i da espécie g, o
## número médio de contatos ponderados com a mobilidade atual. No modo calibrado,
## b = r_gh·C_h/c̄_gh. Resultado: matriz G×G por linhas (G = 1: [c̄]).

## Deslocamento da seed para que a calibração use um fluxo aleatório próprio.
const SEED_OFFSET := 7919
## Com mapa: dois blocos de dias inteiros, com todos os agentes, no máximo a cada MIN_STEP.
const BLOCK_DAYS := 4
const MIN_STEP := 0.05
## Rodadas independentes, em paralelo: rebanho e pares raros variam muito entre rodadas.
const RUNS := 8


static func measure(rules: AbmRules, config: AbmConfig, dt: float, seed: int) -> PackedFloat64Array:
	var g_count := maxi(1, rules.species)
	var out := PackedFloat64Array()
	out.resize(g_count * g_count)
	if rules.error != "" or rules.n_agents < 2:
		return out
	if config.map != null:
		return measure_places(rules, config, dt, seed)["contacts"]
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


## Num mapa com lugares, os contatos variam com a hora e entre pessoas. Devolve:
##   contacts: matriz c̄_gh, média de dias inteiros;
##   cv2: por espécie g, variância/média² dos contatos de cada um com a própria espécie. É
##   a covariância entre dois blocos de dias, que ignora o ruído de amostragem;
##   relative_error: erro-padrão relativo de cada c̄_gh.
## Média de RUNS rodadas em paralelo; chame da thread principal.
static func measure_places(rules: AbmRules, config: AbmConfig, dt: float, seed: int) -> Dictionary:
	var runs: Array[Dictionary] = []
	runs.resize(RUNS)
	var mutex := Mutex.new()
	var task := WorkerThreadPool.add_group_task(func(k: int) -> void:
		var one := _measure_run(rules, config, dt, hash([seed, "lugares", k]))
		mutex.lock()
		runs[k] = one
		mutex.unlock(), RUNS)
	WorkerThreadPool.wait_for_group_task_completion(task)
	var out := {}
	for key: String in ["contacts", "cv2"]:
		var mean := PackedFloat64Array()
		mean.resize(runs[0][key].size())
		for one in runs:
			for i in mean.size():
				mean[i] += one[key][i] / RUNS
		out[key] = mean
	# Erro-padrão relativo de cada c̄_gh, pela variação entre as rodadas.
	var errors := PackedFloat64Array()
	for i in out["contacts"].size():
		var mean: float = out["contacts"][i]
		var squares := 0.0
		for one in runs:
			squares += (one["contacts"][i] - mean) ** 2
		errors.append(sqrt(squares / (RUNS * (RUNS - 1))) / mean if mean > 0.0 else 0.0)
	out["relative_error"] = errors
	return out


static func _measure_run(rules: AbmRules, config: AbmConfig, dt: float, seed: int) -> Dictionary:
	var g_count := rules.species
	var ones := PackedFloat64Array()
	ones.resize(g_count * g_count)
	ones.fill(1.0)
	var sim := AbmSim.new(rules, config, dt, dt, seed + SEED_OFFSET, ones)
	var steps := maxi(1, roundi(BLOCK_DAYS / maxf(sim.sub_dt, MIN_STEP)))
	var step := float(BLOCK_DAYS) / steps
	var blocks: Array[PackedFloat64Array] = []
	for b in 2:
		var sums := PackedFloat64Array()
		sums.resize(sim.n * g_count)
		for s in steps:
			sim.move_agents(step)
			sim.rebuild_hash()
			sim.add_contacts(sums)
		blocks.append(sums)
	var contacts := PackedFloat64Array()
	contacts.resize(g_count * g_count)
	var cv2 := PackedFloat64Array()
	for g in g_count:
		var size := sim.members[g].size()
		var cross := 0.0
		var mean_a := 0.0
		var mean_c := 0.0
		for i in sim.members[g]:
			for h in g_count:
				contacts[g * g_count + h] += (blocks[0][i * g_count + h] + blocks[1][i * g_count + h]) / (2.0 * steps * size)
			var a := blocks[0][i * g_count + g] / steps
			var c := blocks[1][i * g_count + g] / steps
			mean_a += a / size
			mean_c += c / size
			cross += a * c / size
		var product := mean_a * mean_c
		cv2.append(maxf(0.0, cross / product - 1.0) if product > 0.0 else 0.0)
	return {"contacts": contacts, "cv2": cv2}


## Contatos (com a própria espécie) de quem fica em casa, divididos pelos dos demais: a parte da
## transmissão que o autoisolamento não evita num mapa com rotina.
static func stay_home_ratio(rules: AbmRules, config: AbmConfig, dt: float, seed: int, g: int) -> float:
	var ones := PackedFloat64Array()
	ones.resize(rules.species * rules.species)
	ones.fill(1.0)
	var totals: Array[Vector2] = []
	totals.resize(RUNS)
	var mutex := Mutex.new()
	var task := WorkerThreadPool.add_group_task(func(k: int) -> void:
		var sim := AbmSim.new(rules, config, dt, dt, hash([seed, "em casa", k]), ones)
		var held := PackedByteArray()
		held.resize(sim.n)
		for pos in range(0, sim.members[g].size(), 20):
			held[sim.members[g][pos]] = 1
		sim.movers[g].held = held
		var step := maxf(sim.sub_dt, MIN_STEP)
		var sums := PackedFloat64Array()
		sums.resize(sim.n * rules.species)
		for s in roundi(BLOCK_DAYS / step):
			sim.move_agents(step)
			sim.rebuild_hash()
			sim.add_contacts(sums)
		var home := 0.0
		var others := 0.0
		var count := 0
		for i in sim.members[g]:
			if held[i] == 1:
				home += sums[i * rules.species + g]
				count += 1
			else:
				others += sums[i * rules.species + g]
		mutex.lock()
		totals[k] = Vector2(home / maxi(1, count), others / maxi(1, sim.members[g].size() - count))
		mutex.unlock(), RUNS)
	WorkerThreadPool.wait_for_group_task_completion(task)
	var sum := Vector2.ZERO
	for v in totals:
		sum += v
	return sum.x / sum.y if sum.y > 0.0 else 0.0
