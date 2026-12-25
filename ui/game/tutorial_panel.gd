class_name TutorialPanel
extends VBoxContainer
## Roteiro do tutorial ao lado do Laboratório: um passo por vez, depois o quiz.
## Quem o usa chama `observe` a cada quadro com o estado do Laboratório.

## Parâmetros que o passo libera (vazio = todos travados).
signal unlocked(params: PackedStringArray)
## O passo pede uma previsão que ainda não foi feita.
signal predicting(on: bool)
signal finished
signal next_requested
signal menu_requested

const WIDTH := 350.0
const RIGHT := Color("#99e550")
const WRONG := Color("#d95763")

var tutorial: Tutorial
## Passo atual; a partir de `steps.size()`, perguntas do quiz; depois delas, o fim.
var index: int = 0
var has_next: bool = false

var _done: bool = false
var _prediction: String = ""
var _tried: Array = []
var _next: Button
var _feedback: Label
var _options: Array[Button] = []


func start(t: Tutorial, another_after: bool) -> void:
	tutorial = t
	has_next = another_after
	_prediction = ""
	_go(0)


func observe(values: Dictionary, day: float) -> void:
	if tutorial == null or _done or index >= tutorial.steps.size() or tutorial.steps[index]["type"] != "do":
		return
	if tutorial.is_done(index, values, day):
		_complete()
		_feedback.text = "✔ " + tr(tutorial.key("S%d_DONE" % (index + 1)))


func can_advance() -> bool:
	return _done


func advance() -> void:
	if _done and index < tutorial.steps.size() + tutorial.quiz.size():
		_go(index + 1)


## Escolhe a alternativa `choice` da previsão ou da pergunta atual.
func choose(choice: int) -> void:
	if index < tutorial.steps.size():
		_prediction = _options[choice].text
		for k in _options.size():
			_options[k].disabled = k != choice
		_complete()
		_feedback.text = tr("TUT_PREDICTED")
		predicting.emit(false)
		return
	var question := tutorial.quiz[index - tutorial.steps.size()]
	if not _tried.has(choice):
		_tried.append(choice)
	var right := choice == int(question["answer"])
	# Depois da certa, mostra por que cada alternativa está certa ou errada.
	var shown := range(_options.size()) if right else _tried
	for k: int in shown:
		_explain(k, k == int(question["answer"]))
	if right:
		_complete()


func _explain(k: int, right: bool) -> void:
	var color := RIGHT if right else WRONG
	_options[k].disabled = true
	_options[k].add_theme_color_override("font_disabled_color", color)
	var why := _options[k].get_meta("why") as Label
	why.text = ("✔ " if right else "✘ ") + tr(_question_key("O%d_WHY" % (k + 1)))
	why.visible = true


func _question_key(suffix: String) -> String:
	return tutorial.key("Q%d_%s" % [index - tutorial.steps.size() + 1, suffix])


func _complete() -> void:
	_done = true
	_next.disabled = false
	GameUi.focus(_next)


func _go(to: int) -> void:
	index = to
	_done = false
	_tried.clear()
	_options.clear()
	for child in get_children():
		remove_child(child)
		child.queue_free()
	var steps := tutorial.steps.size()
	add_child(_text(tr(tutorial.key("TITLE")), 17, GameUi.GREEN))
	add_child(_text(tr("TUT_OBJECTIVE") % tr(tutorial.key("OBJECTIVE")), 12, GameUi.MUTED))
	add_child(HSeparator.new())
	if index >= steps + tutorial.quiz.size():
		_show_end()
		return
	_next = Button.new()
	_next.text = tr("TUT_NEXT")
	_next.pressed.connect(advance)
	_next.disabled = true
	_feedback = _text("", 14, RIGHT)
	var free := PackedStringArray()
	if index < steps:
		var step := tutorial.steps[index]
		add_child(_text(tr("TUT_STEP") % [index + 1, steps], 12, GameUi.MUTED))
		add_child(_text(tr(tutorial.key("S%d" % (index + 1))), 14, Color.WHITE))
		free = PackedStringArray(step.get("unlock", []))
		match step["type"]:
			"predict":
				_add_options(tutorial.key("S%d_" % (index + 1)), int(step["options"]))
			"text":
				if step.get("recall", false) and _prediction != "":
					add_child(_text(tr("TUT_RECALL") % _prediction, 13, GameUi.MUTED))
				_complete()
	else:
		var question := tutorial.quiz[index - steps]
		add_child(_text(tr("TUT_QUESTION") % [index - steps + 1, tutorial.quiz.size()], 12, GameUi.MUTED))
		add_child(_text(tr(tutorial.key("Q%d" % (index - steps + 1))), 14, Color.WHITE))
		_add_options(_question_key(""), int(question["options"]))
	add_child(_feedback)
	add_child(_next)
	add_child(HSeparator.new())
	if _done or not _options.is_empty():
		GameUi.focus(_next if _done else _options[0])
	unlocked.emit(free)
	predicting.emit(index < steps and tutorial.steps[index]["type"] == "predict")


func _show_end() -> void:
	_done = true
	add_child(_text(tr("TUT_END"), 15, RIGHT))
	add_child(_text(tr(tutorial.key("END")), 14, Color.WHITE))
	if has_next:
		var following := Button.new()
		following.text = tr("TUT_NEXT_TUTORIAL")
		following.pressed.connect(func() -> void: next_requested.emit())
		add_child(following)
		GameUi.focus(following)
	add_child(GameUi.menu_button(func() -> void: menu_requested.emit()))
	add_child(HSeparator.new())
	unlocked.emit(PackedStringArray())
	finished.emit()


func _add_options(prefix: String, count: int) -> void:
	for k in count:
		var button := Button.new()
		button.text = tr("%sO%d" % [prefix, k + 1])
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.custom_minimum_size.x = WIDTH
		button.pressed.connect(choose.bind(k))
		add_child(button)
		_options.append(button)
		var why := _text("", 12, GameUi.MUTED)
		why.visible = false
		add_child(why)
		button.set_meta("why", why)


static func _text(content: String, size: int, color: Color) -> Label:
	var label := GameUi.text(content, size)
	label.add_theme_color_override("font_color", color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = WIDTH
	return label
