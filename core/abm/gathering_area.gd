class_name GatheringArea
extends RefCounted
## Quadrado em que os participantes de uma aglomeração se misturam, do tamanho que dá a cada
## um M vezes os contatos normais (EQUACOES.md §10.6).


## E[w(d)] entre dois pontos ao acaso num quadrado de lado s, com a densidade exata da
## distância num quadrado de lado 1 ("square line picking").
static func mean_weight(config: AbmConfig, side: float) -> float:
	var top := minf(sqrt(2.0), config.radius / side)
	var steps := 400
	var h := top / steps
	var out := 0.0
	for k in steps:
		var l := (k + 0.5) * h
		var density := 2.0 * l * (PI - 4.0 * l + l * l)
		if l > 1.0:
			var q := sqrt(l * l - 1.0)
			density = 2.0 * l * (4.0 * q - (l * l + 2.0 - PI) - 4.0 * atan(q))
		out += density * config.weight(l * side) * h
	return out


## Lado que dá E[w] = target, no máximo a menor dimensão do mundo.
static func side_for(config: AbmConfig, target: float) -> float:
	var lo := 0.01
	var hi := minf(config.world_w, config.world_h)
	for k in 40:
		var mid := 0.5 * (lo + hi)
		if mean_weight(config, mid) > target:
			lo = mid
		else:
			hi = mid
	return 0.5 * (lo + hi)


## Centro da aglomeração: o primeiro lugar do tipo pedido; sem ele, o meio do mundo.
static func center(config: AbmConfig, place: WorldMap.Kind, side: float) -> Vector2:
	var c := Vector2(config.world_w, config.world_h) / 2.0
	if config.map != null:
		for z in config.map.zone_count():
			if config.map.kind[z] == place:
				c = config.map.rect(z).get_center()
				break
	return Vector2(clampf(c.x, side / 2.0, config.world_w - side / 2.0), clampf(c.y, side / 2.0, config.world_h - side / 2.0))
