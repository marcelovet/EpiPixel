class_name MovementBehavior
extends RefCounted
## Estratégia de movimento de um grupo de agentes (perfil de uma espécie). Atua sobre
## os arrays do `AbmSim` para os índices em `members`, a cada passo de duração dt.

var profile: AbmProfile
## Tipos de lugar fechados (1 = fechado, por WorldMap.Kind) e quantos ficaram em casa por isso.
var closed := PackedByteArray()
var kept_home: int = 0
## Fração das saídas incomuns (desvios, território, trânsito) que a barreira impede.
var barrier: float = 0.0
## Por agente (índice do AbmSim): 1 = fica em casa (autoisolamento); vazio = ninguém.
var held := PackedByteArray()
## Trocas de baia por animal, por dia.
var transit: float = 0.0


func _init(p: AbmProfile) -> void:
	profile = p


## Comportamento do perfil. Os que dependem de lugares viram passeio aleatório sem mapa
## (`problem` diz por quê, antes de a simulação começar).
static func for_profile(p: AbmProfile, map: WorldMap = null) -> MovementBehavior:
	if map != null:
		match p.movement:
			AbmConfig.Movement.CONFINED:
				return ConfinedWalk.new(p)
			AbmConfig.Movement.ROUTINE:
				return DailyRoutine.new(p)
			AbmConfig.Movement.HERD:
				return Herd.new(p)
			AbmConfig.Movement.NOCTURNAL:
				return Nocturnal.new(p)
	match p.movement:
		AbmConfig.Movement.TERRITORY:
			return Territory.new(p)
		AbmConfig.Movement.WELL_MIXED:
			return WellMixed.new(p)
		AbmConfig.Movement.LEVY:
			return LevyFlight.new(p)
	return RandomWalk.new(p)


## Tipo de lugar em que os agentes desse comportamento moram; −1 se ele dispensa mapa.
static func residence(movement: AbmConfig.Movement) -> int:
	match movement:
		AbmConfig.Movement.CONFINED:
			return WorldMap.Kind.PEN
		AbmConfig.Movement.ROUTINE:
			return WorldMap.Kind.HOME
		AbmConfig.Movement.HERD:
			return WorldMap.Kind.PASTURE
		AbmConfig.Movement.NOCTURNAL:
			return WorldMap.Kind.REFUGE
	return -1


## Mensagem se alguma espécie não tem no mapa os lugares de que o seu comportamento
## precisa; "" se está tudo certo.
static func problem(config: AbmConfig, rules: AbmRules) -> String:
	for g in rules.species:
		var needed := residence(config.profile(g).movement)
		if needed < 0:
			continue
		if config.map == null:
			return TranslationServer.translate("ABM_ERROR_NEEDS_MAP")
		if config.map.zones_for(needed, rules.species_id(g)).is_empty():
			return TranslationServer.translate("ABM_ERROR_NEEDS_PLACE") % [
				TranslationServer.translate(config.map.name_key), TranslationServer.translate(WorldMap.KIND_NAMES[needed])]
	return ""


## Chamado uma vez, antes de posicionar os agentes da espécie g.
func prepare(_sim: AbmSim, _g: int) -> void:
	pass


## Prepara o estado de um agente novo (início ou renascimento).
func reset_agent(_sim: AbmSim, _i: int) -> void:
	pass


func move(_sim: AbmSim, _members: PackedInt32Array, _dt: float) -> void:
	pass


## Maior passo (dias) com que o comportamento ainda faz sentido.
func max_step() -> float:
	return INF


## Zona de residência de cada agente (vazio se o comportamento não tem residência).
func residences() -> PackedInt32Array:
	return PackedInt32Array()


## Tipo de lugar (WorldMap.Kind) em que cada agente estuda ou trabalha, por índice do AbmSim;
## vazio se o comportamento não tem isso.
func site_kinds(_sim: AbmSim) -> PackedInt32Array:
	return PackedInt32Array()


## Dias inteiros de movimento antes de t = 0, até o regime.
func settle_days() -> int:
	return 0


## Se `held` prende a pessoa em casa (rotina).
func can_stay_home() -> bool:
	return false


## Se o desenho deve interpolar entre as posições de dois passos.
func interpolates() -> bool:
	return true


## Avança cada agente members[k] uma distância `dist` na direção angles[k], refletindo
## nas bordas. Um laço só, com arrays locais: acessar `sim.px[i]` ou chamar uma função
## por agente faz as threads das réplicas disputarem recursos do interpretador e deixa
## o movimento ~10× mais lento em paralelo (test_movement_scales_with_threads).
func _advance_all(sim: AbmSim, members: PackedInt32Array, angles: PackedFloat64Array, dist: float) -> void:
	var w := sim.config.world_w
	var h := sim.config.world_h
	var xs := sim.px
	var ys := sim.py
	var headings := sim.heading
	for k in members.size():
		var i := members[k]
		var a := angles[k]
		var x := xs[i] + cos(a) * dist
		var y := ys[i] + sin(a) * dist
		if x < 0.0:
			x = -x
			a = PI - a
		elif x > w:
			x = 2.0 * w - x
			a = PI - a
		if y < 0.0:
			y = -y
			a = -a
		elif y > h:
			y = 2.0 * h - y
			a = -a
		xs[i] = clampf(x, 0.0, w)
		ys[i] = clampf(y, 0.0, h)
		headings[i] = fposmod(a, TAU)
	sim.px = xs
	sim.py = ys
	sim.heading = headings
