class_name Game
extends Control
## Cena de abertura: mostra o menu e troca de modo. O Laboratório e o Comparador são criados
## na primeira visita e ficam em pausa, não descartados, quando se sai deles.

const LAB := preload("res://scenes/main.tscn")

var menu: GameMenu
var lab: Control
var comparator: Comparator
## Laboratório do tutorial aberto (outra instância; null fora dos tutoriais).
var guided: Control
var panel: TutorialPanel
var tutorials: Array[Tutorial] = []
var tutorial_index: int = -1
var missions: Array[Mission] = []
var mission_index: int = -1
## Missão aberta (null fora das missões).
var mission_play: MissionPlay

## Cenário do Laboratório já entregue ao Comparador.
var _compared: String = ""


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tutorials = Tutorial.load_all()
	menu = GameMenu.new()
	add_child(menu)
	missions = Mission.load_all()
	menu.setup(tutorials, missions)
	menu.lab_requested.connect(open_lab)
	menu.comparator_requested.connect(open_comparator)
	menu.tutorial_requested.connect(open_tutorial)
	menu.mission_requested.connect(open_mission)


func open_menu() -> void:
	_close_activity()
	menu.refresh()
	_show_only(menu)


func open_lab() -> void:
	_close_activity()
	if lab == null:
		lab = LAB.instantiate()
		add_child(lab)
		lab.add_menu_button(open_menu)
	_show_only(lab)


## O cenário A é o do Laboratório (o SIR padrão, se ele ainda não foi aberto).
func open_comparator() -> void:
	_close_activity()
	if comparator == null:
		comparator = Comparator.new()
		add_child(comparator)
		comparator.menu_requested.connect(open_menu)
		comparator.lab_requested.connect(open_lab)
	var base: Scenario = lab.scenario() if lab != null else Scenario.new("sir")
	var text := base.to_json()
	if text != _compared:
		_compared = text
		comparator.set_base(base)
	_show_only(comparator)


func open_tutorial(index: int) -> void:
	_close_activity()
	tutorial_index = index
	guided = LAB.instantiate()
	add_child(guided)
	guided.add_menu_button(open_menu)
	panel = TutorialPanel.new()
	guided.start_guide(panel)
	guided.load_scenario(tutorials[index].scenario)
	panel.unlocked.connect(guided.unlock_params)
	panel.predicting.connect(guided.set_predicting)
	panel.finished.connect(func() -> void: Progress.mark(tutorials[tutorial_index].id))
	panel.menu_requested.connect(open_menu, CONNECT_DEFERRED)
	panel.next_requested.connect(func() -> void: open_tutorial(tutorial_index + 1), CONNECT_DEFERRED)
	panel.start(tutorials[index], index + 1 < tutorials.size())
	_show_only(guided)


func open_mission(index: int) -> void:
	_close_activity()
	mission_index = index
	mission_play = MissionPlay.new()
	add_child(mission_play)
	mission_play.menu_requested.connect(open_menu, CONNECT_DEFERRED)
	mission_play.next_requested.connect(func() -> void: open_mission(mission_index + 1), CONNECT_DEFERRED)
	mission_play.graded.connect(func(stars: int) -> void: Progress.mark_stars(missions[mission_index].id, stars))
	mission_play.start(missions[index], index + 1 < missions.size())
	_show_only(mission_play)


func _process(_delta: float) -> void:
	if guided != null:
		panel.observe(guided.values, guided.cursor_t)


## Descarta o tutorial ou a missão em aberto.
func _close_activity() -> void:
	if mission_play != null:
		remove_child(mission_play)
		mission_play.queue_free()
		mission_play = null
	if guided != null:
		remove_child(guided)
		guided.queue_free()
		guided = null
		panel = null


func _show_only(mode: Control) -> void:
	for other: Control in [menu, lab, comparator, guided, mission_play]:
		if other != null:
			other.visible = other == mode
			other.process_mode = Node.PROCESS_MODE_INHERIT if other == mode else Node.PROCESS_MODE_DISABLED
