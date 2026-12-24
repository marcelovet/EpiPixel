class_name CaseHistory
extends RefCounted
## História de um indivíduo numa rodada do ABM, lida dos eventos de infecção: quando, onde e
## por quem se infectou, quem infectou e a cadeia a que pertence. Só leitura.


class Infection:
	var time: float
	## Id de quem transmitiu; −1 = caso trazido de fora.
	var infector: int
	var place: Vector2


var id: int = -1
var index_case: bool = false
## Em ordem de tempo; mais de uma quando o modelo permite reinfecção.
var infections: Array[Infection] = []
## Quem ele infectou diretamente.
var infected := PackedInt32Array()
## De quem pegou (na última infecção), e assim por diante até o início da cadeia.
var ancestors := PackedInt32Array()
## Os indivíduos da cadeia que saiu dele, cada um uma vez, em ordem de tempo.
var descendants := PackedInt32Array()
## Infecções nessa cadeia. Com reinfecção, um indivíduo conta mais de uma vez.
var chain_cases: int = 0


static func of(sim: AbmSim, agent: int) -> CaseHistory:
	var h := CaseHistory.new()
	h.id = agent
	h.index_case = agent in sim.index_ids
	# Evento que infectou o transmissor de cada evento (−1 = caso inicial ou de fora).
	var parent := PackedInt32Array()
	var last := {}
	var from_agent := PackedByteArray()
	var known := {}
	var own_last := -1
	for e in sim.ev_t.size():
		var infectee := sim.ev_infectee[e]
		var infector := sim.ev_infector[e]
		var source: int = last.get(infector, -1)
		parent.append(source)
		var descends := infector == agent or source >= 0 and from_agent[source] == 1
		from_agent.append(1 if descends else 0)
		if descends:
			h.chain_cases += 1
		if descends and infectee != agent and not known.has(infectee):
			known[infectee] = true
			h.descendants.append(infectee)
		if infector == agent:
			h.infected.append(infectee)
		if infectee == agent:
			var infection := Infection.new()
			infection.time = sim.ev_t[e]
			infection.infector = infector
			infection.place = Vector2(sim.ev_x[e], sim.ev_y[e])
			h.infections.append(infection)
			own_last = e
		last[infectee] = e
	var event := own_last
	while event >= 0 and sim.ev_infector[event] >= 0:
		h.ancestors.append(sim.ev_infector[event])
		event = parent[event]
	return h


## Índice do indivíduo no AbmSim; −1 se ele já morreu e foi reposto por outro.
static func agent_of(sim: AbmSim, agent: int) -> int:
	return sim.agent_id.find(agent)
