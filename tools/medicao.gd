extends Node
## Mede o jogo por dentro, no programa exportado. `tools/pc_fraco.py` a põe como cena principal de
## uma cópia do projeto; ela não vai nos programas distribuídos. Cada linha "MEDIDA {...}" é um resultado.

const WARMUP_FRAMES := 40
const SECONDS := 8.0
const REPLICAS_LIMIT := 300.0

var _last := 0
var _lab: Node
var _began := 0
## Milissegundos até as réplicas terminarem; −1 = ainda rodando.
var _replicas_ms := -1
var _frames := PackedFloat64Array()


func _ready() -> void:
	await get_tree().process_frame
	_say({"o_que": "abertura", "segundos": Time.get_ticks_msec() / 1000.0, "threads": ProjectSettings.get_setting("threading/worker_pool/max_threads"),
		"video": RenderingServer.get_video_adapter_name()})
	var menu: Node = (load("res://scenes/game.tscn") as PackedScene).instantiate()
	add_child(menu)
	await _measure("menu", 3.0)
	menu.queue_free()
	await get_tree().process_frame
	await _laboratory("laboratorio_1000", {"model": "sir"}, 1000)
	await _laboratory("vila_2000", {"model": "sir", "map": "village"}, 2000)
	await _slowest_mission()
	print("MEDIDA FIM")
	if not OS.has_feature("web"):
		get_tree().quit()


func _process(_delta: float) -> void:
	var now := Time.get_ticks_usec()
	_frames.append((now - _last) / 1000.0)
	_last = now
	if _lab != null and _replicas_ms < 0 and not _lab.abm.ensemble_result.is_empty():
		_replicas_ms = Time.get_ticks_msec() - _began


func _say(d: Dictionary) -> void:
	print("MEDIDA ", JSON.stringify(d))


func _measure(what: String, seconds: float, more: Dictionary = {}) -> void:
	await get_tree().process_frame
	_frames.clear()
	await get_tree().create_timer(seconds, true, false, true).timeout
	_say(_smoothness(what).merged(more))


func _smoothness(what: String) -> Dictionary:
	var sorted := _frames.duplicate()
	sorted.sort()
	var total := 0.0
	for ms in sorted:
		total += ms
	return {"o_que": what, "fps": 1000.0 * sorted.size() / total, "p99_ms": sorted[int(sorted.size() * 0.99)], "pior_ms": sorted[-1]}


func _laboratory(what: String, data: Dictionary, n: int) -> void:
	var lab: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child(lab)
	var s := Scenario.from_dict(data)
	assert(s.error == "", s.error)
	s.values["N"] = float(n)
	var t0 := Time.get_ticks_msec()
	lab.load_scenario(s)
	_say({"o_que": what + "_mudar_parametro", "segundos": (Time.get_ticks_msec() - t0) / 1000.0})
	_replicas_ms = -1
	_began = Time.get_ticks_msec()
	_lab = lab
	for i in WARMUP_FRAMES:
		await get_tree().process_frame
	await _play(lab, what + "_com_replicas")
	while _replicas_ms < 0 and Time.get_ticks_msec() - _began < REPLICAS_LIMIT * 1000.0:
		await get_tree().process_frame
	_say({"o_que": what + "_replicas", "segundos": _replicas_ms / 1000.0, "terminou": _replicas_ms >= 0})
	_lab = null
	lab.set_cursor(0.0)
	await _play(lab, what + "_sem_replicas")
	lab.queue_free()
	await get_tree().process_frame


## `ritmo`: dias simulados por segundo, em relação ao que a velocidade 1× promete.
func _play(lab: Node, what: String) -> void:
	var from: float = lab.abm.sim.t
	var t0 := Time.get_ticks_usec()
	lab.playing = true
	await get_tree().process_frame
	_frames.clear()
	await get_tree().create_timer(SECONDS, true, false, true).timeout
	var days: float = lab.abm.sim.t - from
	lab.playing = false
	_say(_smoothness(what).merged({"dias_por_segundo": days / ((Time.get_ticks_usec() - t0) / 1e6)}))


func _slowest_mission() -> void:
	for m in Mission.load_all():
		if m.id != "fatigue":
			continue
		var s := m.scenario
		var dt := float(s.values["dt"])
		var abm := AbmController.new()
		var model := abm.prepare(CompiledModel.new(s.definition, s.model_values(), s.density, s.population), s.config, dt)
		var config := s.config.copy()
		config.actions = s.effective_actions()
		for d: Dictionary in m.reference:
			config.actions.append(Intervention.from_dict(d))
		var evaluation := MissionEvaluation.new(m, AbmRules.new(model), config, dt, float(s.values["t_max"]), abm.c_bar)
		var t0 := Time.get_ticks_msec()
		await get_tree().process_frame
		_frames.clear()
		evaluation.start()
		while not evaluation.is_done():
			await get_tree().process_frame
		evaluation.wait()
		_say(_smoothness("missao_todos_cansados").merged({"segundos": (Time.get_ticks_msec() - t0) / 1000.0,
			"sucessos": evaluation.result["successes"]}))
		abm.free()
